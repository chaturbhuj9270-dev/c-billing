/// Pure rules for the shop-wide sync clock (`users/{ownerId}/syncMeta/clock`).
///
/// Kept free of Firebase so regression tests can lock "pull only when another
/// device changed data" without a device or network.
class SyncSignalPolicy {
  SyncSignalPolicy._();

  /// Firestore collection under the owner doc that holds the clock.
  static const String metaCollection = 'syncMeta';

  /// Single document id for the revision clock (never a data collection).
  static const String clockDocId = 'clock';

  /// Collapse burst pushes (one bill + ledger + stock) into one meta write.
  static const Duration bumpDebounce = Duration(milliseconds: 400);

  /// Parse a Firestore `revision` field (int / num) into a non-negative int.
  static int parseRevision(Object? raw) {
    if (raw is int) return raw < 0 ? 0 : raw;
    if (raw is num) {
      final v = raw.toInt();
      return v < 0 ? 0 : v;
    }
    return 0;
  }

  /// Dirty entity names from a clock payload.
  ///
  /// Prefer `dirtyEntities` (list) when present — ignore legacy nested `dirty`
  /// maps that may still hold accumulated keys from older merge-writes. Those
  /// extras would force every watched collection to pull and recreate the
  /// ₹/hour cost storm. Fall back to `dirty` / `entities` maps only when the
  /// list field is absent (older writers).
  static Set<String> parseDirtyEntities(Map<String, dynamic>? data) {
    if (data == null) return const {};
    final fromList = <String>{};
    final list = data['dirtyEntities'];
    if (list is List) {
      for (final e in list) {
        final s = e.toString().trim();
        if (s.isNotEmpty) fromList.add(s);
      }
      // List field present (even empty) wins — do not union legacy map keys.
      return fromList;
    }
    final fromMap = <String>{};
    final dirty = data['dirty'];
    if (dirty is Map) {
      for (final k in dirty.keys) {
        final s = k.toString().trim();
        if (s.isNotEmpty) fromMap.add(s);
      }
    }
    final entities = data['entities'];
    if (entities is Map) {
      for (final k in entities.keys) {
        final s = k.toString().trim();
        if (s.isNotEmpty) fromMap.add(s);
      }
    }
    return fromMap;
  }

  /// The fields one bump writes. Each collection has its own counter, so a
  /// device that missed several bumps still knows which collections changed.
  /// [add] stands for "one more" (Firestore increment).
  static Map<String, dynamic> countersForWrite(List<String> dirty, Object add) =>
      {
        'counted': add,
        entityRevisions: {for (final name in dirty) name: add},
      };

  static const String entityRevisions = 'entityRevisions';

  /// Changes per collection since the clock exists.
  static Map<String, int> parseEntityRevisions(Map<String, dynamic>? data) {
    final raw = data?[entityRevisions];
    if (raw is! Map) return const {};
    return {for (final e in raw.entries) '${e.key}': parseRevision(e.value)};
  }

  /// Bumps of app versions that do not count per collection. When this moves,
  /// any collection may have changed.
  static int uncountedRevisions(Map<String, dynamic>? data) =>
      parseRevision(data?['revision']) - parseRevision(data?['counted']);

  /// Whether a clock snapshot should trigger collection pulls.
  ///
  /// - Skip when revision did not advance.
  /// - Skip when this device wrote the bump ([writerToken] matches).
  /// - Otherwise another device (or an older client without a token) changed
  ///   data → pull.
  static bool shouldPullCollections({
    required int incomingRevision,
    required int lastSeenRevision,
    required String? writerToken,
    required String localWriterToken,
  }) {
    if (incomingRevision <= lastSeenRevision) return false;
    if (writerToken != null &&
        writerToken.isNotEmpty &&
        writerToken == localWriterToken) {
      return false;
    }
    return true;
  }

  /// Entities to refresh: intersection of currently watched names and dirty
  /// keys from the clock. When the clock has no dirty map, refresh all
  /// watched (safe default for older bumps).
  static Set<String> entitiesToRefresh({
    required Set<String> watched,
    required Set<String> dirtyFromClock,
  }) {
    if (watched.isEmpty) return const {};
    if (dirtyFromClock.isEmpty) return Set<String>.from(watched);
    return watched.intersection(dirtyFromClock);
  }
}
