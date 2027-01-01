import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'sync_pull_gate.dart';

/// Shared helper for incremental ("changed since") pulls from Firestore.
///
/// Why this exists: documents in the same collection store `updatedAt` as a
/// Firestore Timestamp (FieldValue.serverTimestamp) when written by the app's
/// API services, but as an ISO-8601 string when written by other code paths
/// (repositories, billing service, web). Firestore range filters only match
/// values of the SAME type, so a single `where('updatedAt', > isoString)`
/// silently misses every Timestamp document — other devices' edits were never
/// pulled after the first sync of a session. We therefore query both types and
/// merge, with an overlap window to tolerate device clock skew.
class SyncQueryHelper {
  SyncQueryHelper._();

  /// Re-read this much history on every incremental pull (clock skew safety).
  /// Importers ignore records that are not newer than the local copy.
  static const Duration overlap = Duration(minutes: 5);

  static String? _sessionUid;
  static DateTime _sessionStart = DateTime.fromMillisecondsSinceEpoch(0);

  /// Call when a user session starts (login / app start with a signed-in user).
  ///
  /// Account **switch** (previous uid → new uid) invalidates in-memory cursors
  /// so one shop never reuses another's. Cold start / same-uid resume keeps
  /// [_sessionStart] at epoch so **persisted** cursors stay valid — otherwise
  /// every app open full-downloaded all collections and blew the monthly budget.
  static void beginSession(String? uid) {
    if (uid == null) return;
    if (_sessionUid == uid) return;
    final previous = _sessionUid;
    _sessionUid = uid;
    if (previous != null && previous != uid) {
      _sessionStart = DateTime.now();
    } else {
      // Cold start or first bind this process — allow restored cursors.
      _sessionStart = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    }
  }

  /// Test-only: reset session bookkeeping between unit tests.
  @visibleForTesting
  static void debugResetSession() {
    _sessionUid = null;
    _sessionStart = DateTime.fromMillisecondsSinceEpoch(0);
  }

  /// Returns null (=> full pull) when [since] is missing or predates an
  /// account-switch session boundary.
  static DateTime? effectiveSince(DateTime? since) {
    if (since == null) return null;
    if (since.isBefore(_sessionStart)) return null;
    return since;
  }

  /// Cursor for an incremental pull.
  ///
  /// When the local DB holds **zero** rows for this collection, always return
  /// null (full pull). An empty device that already advanced `lastSyncTime`
  /// after a first empty sync would otherwise keep using an incremental
  /// `updatedAt` filter and can permanently miss documents that another
  /// device wrote (clock skew, ISO vs Timestamp mismatch, or missing field).
  static DateTime? pullSince({
    required int localCount,
    DateTime? lastSync,
  }) {
    if (localCount <= 0) return null;
    return effectiveSince(lastSync);
  }

  /// Fetch documents changed after [since]. With no cursor, fetches everything
  /// (no orderBy, so documents lacking [field] are not dropped).
  ///
  /// For a shop collection this asks [SyncPullGate] first: when the sync clock
  /// shows no change, it returns nothing without reading. The caller must call
  /// [SyncPullGate.commit] after saving the records.
  static Future<List<Map<String, dynamic>>> fetchChanged(
    Query<Map<String, dynamic>> base, {
    DateTime? since,
    String field = 'updatedAt',
  }) async {
    var cursor = effectiveSince(since);
    final ownerId = base is CollectionReference<Map<String, dynamic>>
        ? base.parent?.id
        : null;
    if (ownerId != null) {
      final gate = await SyncPullGate.instance.begin(
        ownerId,
        (base as CollectionReference).id,
        cursor,
      );
      if (gate.skip) return [];
      cursor = gate.since;
    }
    if (cursor == null) {
      final snapshot = await base.get();
      return _toMaps(snapshot.docs);
    }

    final from = cursor.subtract(overlap);
    final results = await Future.wait([
      base.where(field, isGreaterThan: Timestamp.fromDate(from)).get(),
      base
          .where(field, isGreaterThan: from.toLocal().toIso8601String())
          .get(),
    ]);

    final merged = <String, Map<String, dynamic>>{};
    for (final snapshot in results) {
      for (final doc in snapshot.docs) {
        final data = doc.data();
        data['id'] = doc.id;
        merged[doc.id] = data;
      }
    }
    if (kDebugMode && merged.isNotEmpty) {
      debugPrint(
        '[SyncQuery] ${merged.length} changed docs since $from (field=$field)',
      );
    }
    return merged.values.toList();
  }

  static List<Map<String, dynamic>> _toMaps(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    return docs.map((doc) {
      final data = doc.data();
      data['id'] = doc.id;
      return data;
    }).toList();
  }
}
