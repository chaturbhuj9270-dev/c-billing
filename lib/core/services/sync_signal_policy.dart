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

  /// Dirty entity names from a clock payload `dirty` map (or legacy `entities`).
  static Set<String> parseDirtyEntities(Map<String, dynamic>? data) {
    if (data == null) return const {};
    final dirty = data['dirty'];
    if (dirty is Map) {
      return dirty.keys.map((k) => k.toString()).toSet();
    }
    final entities = data['entities'];
    if (entities is Map) {
      return entities.keys.map((k) => k.toString()).toSet();
    }
    return const {};
  }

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
