import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../access/tenant_context.dart';
import 'sync_cost_policy.dart';
import 'sync_signal_policy.dart';

/// Cheap shop-wide sync clock: one tiny doc under the owner, bumped after a
/// successful push so other devices pull collections only when remote data
/// actually changed.
///
/// Path: `users/{TenantContext.dataOwnerId}/syncMeta/clock`
///
/// Cost: one merge write per debounced push burst on the writer; one
/// `.snapshots()` listener on that single doc on each device (never on bills /
/// customers / products / …). Idle shops with no edits incur near-zero
/// collection reads.
class SyncSignalService {
  SyncSignalService._({
    FirebaseFirestore? firestore,
    Random? random,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _random = random ?? Random();

  static final SyncSignalService instance = SyncSignalService._();

  final FirebaseFirestore _firestore;
  final Random _random;

  String? _writerToken;
  Timer? _bumpTimer;
  final Set<String> _pendingDirty = {};

  /// Being written now. Kept on the device until the server has them.
  final Set<String> _sending = {};
  bool _bumpScheduled = false;

  /// The planned bump is the slow repeat of a failed one; a new one is not
  /// held back by it.
  bool _retrying = false;
  static const Duration _retryDelay = Duration(minutes: 2);

  /// Stable per app session; written on each bump so the writer device can
  /// ignore its own clock snapshot.
  String get writerToken {
    _writerToken ??=
        'w_${DateTime.now().microsecondsSinceEpoch}_${_random.nextInt(1 << 30)}';
    return _writerToken!;
  }

  /// Reset session token (logout / user switch).
  void resetSession() {
    _bumpTimer?.cancel();
    _bumpTimer = null;
    _bumpScheduled = false;
    _retrying = false;
    _pendingDirty.clear();
    _sending.clear();
    _writerToken = null;
  }

  DocumentReference<Map<String, dynamic>>? _clockRef() {
    final ownerId = TenantContext.dataOwnerIdOrNull;
    if (ownerId == null || ownerId.isEmpty) return null;
    return _firestore
        .collection('users')
        .doc(ownerId)
        .collection(SyncSignalPolicy.metaCollection)
        .doc(SyncSignalPolicy.clockDocId);
  }

  /// Stream of the single sync clock document (1-doc listener only).
  Stream<DocumentSnapshot<Map<String, dynamic>>>? clockSnapshots() {
    final ref = _clockRef();
    if (ref == null) return null;
    // Metadata tells a server answer from a stored copy (see SyncPullGate).
    return ref.snapshots(includeMetadataChanges: true);
  }

  /// After a successful create/update/delete push, schedule a debounced bump.
  void bump({required Set<String> dirtyEntities}) {
    if (dirtyEntities.isEmpty) return;
    _pendingDirty.addAll(dirtyEntities);
    unawaited(_remember(TenantContext.dataOwnerIdOrNull));
    if (_bumpScheduled && !_retrying) return;
    _retrying = false;
    _bumpScheduled = true;
    _bumpTimer?.cancel();
    _bumpTimer = Timer(SyncSignalPolicy.bumpDebounce, () {
      unawaited(flush());
    });
  }

  /// Writes a planned bump now (logout must not lose it).
  Future<void> flush() {
    _bumpTimer?.cancel();
    _bumpScheduled = false;
    _retrying = false;
    final dirty = Set<String>.from(_pendingDirty);
    _pendingDirty.clear();
    return _writeBump(dirty);
  }

  /// Sends the bump of a session that ended before it was written. Other
  /// devices rely on it to know that there is something to download.
  Future<void> resumePending() async {
    final ownerId = TenantContext.dataOwnerIdOrNull;
    if (ownerId == null || ownerId.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final names = prefs.getStringList('$_pendingKey$ownerId');
      if (names == null || ownerId != TenantContext.dataOwnerIdOrNull) return;
      bump(dirtyEntities: names.toSet());
    } catch (e) {
      debugPrint('[SyncSignal] resume failed: $e');
    }
  }

  static const String _pendingKey = 'sync_bump_pending_';

  Future<void> _remember(String? ownerId) async {
    if (ownerId == null || ownerId.isEmpty) return;
    final names = {..._pendingDirty, ..._sending}.toList();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (names.isEmpty) {
        await prefs.remove('$_pendingKey$ownerId');
      } else {
        await prefs.setStringList('$_pendingKey$ownerId', names);
      }
    } catch (e) {
      debugPrint('[SyncSignal] remember failed: $e');
    }
  }

  Future<void> _writeBump(Set<String> dirtyEntities) async {
    final ref = _clockRef();
    if (ref == null || dirtyEntities.isEmpty) return;
    final ownerId = TenantContext.dataOwnerIdOrNull;
    final session = writerToken;
    _sending.addAll(dirtyEntities);
    try {
      final dirtyList =
          SyncCostPolicy.dirtyEntitiesForWrite(dirtyEntities);
      final dirtyMap = <String, dynamic>{
        for (final name in dirtyList) name: true,
      };
      // Prefer update so the `dirty` field is replaced (set+merge nested maps
      // accumulate keys forever → other devices pull every past collection).
      // Also write dirtyEntities (list) which merge-set replaces outright.
      final payload = <String, dynamic>{
        'revision': FieldValue.increment(1),
        'updatedAt': FieldValue.serverTimestamp(),
        'writerToken': writerToken,
        'dirtyEntities': dirtyList,
        'dirty': dirtyMap,
      };
      final counters = SyncSignalPolicy.countersForWrite(
        dirtyList,
        FieldValue.increment(1),
      );
      try {
        await ref.update({
          ...payload,
          'counted': counters['counted'],
          // Dotted names: the counters of other collections stay.
          for (final name in dirtyList)
            '${SyncSignalPolicy.entityRevisions}.$name':
                FieldValue.increment(1),
        });
      } on FirebaseException catch (e) {
        if (e.code == 'not-found') {
          await ref.set({...payload, ...counters}, SetOptions(merge: true));
        } else {
          rethrow;
        }
      }
      if (_writerToken != session) return;
      _sending.removeAll(dirtyEntities);
      await _remember(ownerId);
      if (kDebugMode) {
        debugPrint(
          '[SyncSignal] Bumped clock dirty=$dirtyList '
          'token=${writerToken.substring(0, 8)}…',
        );
      }
    } catch (e) {
      debugPrint('[SyncSignal] bump failed: $e');
      if (_writerToken != session) return;
      // Goes out with the next bump, or by itself after a while.
      _sending.removeAll(dirtyEntities);
      _pendingDirty.addAll(dirtyEntities);
      if (!_bumpScheduled) {
        _bumpScheduled = true;
        _retrying = true;
        _bumpTimer = Timer(_retryDelay, () => unawaited(flush()));
      }
    }
  }
}
