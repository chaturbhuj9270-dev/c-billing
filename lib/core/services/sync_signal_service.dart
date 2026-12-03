import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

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
  bool _bumpScheduled = false;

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
    _pendingDirty.clear();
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
    return ref.snapshots();
  }

  /// After a successful create/update/delete push, schedule a debounced bump.
  void bump({required Set<String> dirtyEntities}) {
    if (dirtyEntities.isEmpty) return;
    _pendingDirty.addAll(dirtyEntities);
    if (_bumpScheduled) return;
    _bumpScheduled = true;
    _bumpTimer?.cancel();
    _bumpTimer = Timer(SyncSignalPolicy.bumpDebounce, () {
      _bumpScheduled = false;
      final dirty = Set<String>.from(_pendingDirty);
      _pendingDirty.clear();
      unawaited(_writeBump(dirty));
    });
  }

  Future<void> _writeBump(Set<String> dirtyEntities) async {
    final ref = _clockRef();
    if (ref == null || dirtyEntities.isEmpty) return;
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
      try {
        await ref.update(payload);
      } on FirebaseException catch (e) {
        if (e.code == 'not-found') {
          await ref.set(payload, SetOptions(merge: true));
        } else {
          rethrow;
        }
      }
      if (kDebugMode) {
        debugPrint(
          '[SyncSignal] Bumped clock dirty=$dirtyList '
          'token=${writerToken.substring(0, 8)}…',
        );
      }
    } catch (e) {
      debugPrint('[SyncSignal] bump failed: $e');
    }
  }
}
