/// Pure cost / rate-limit rules for sync reconnect and reconcile storms.
///
/// Kept free of Firebase so regression tests can lock "do not multi-pull on
/// every connectivity blip" without a device or network.
class SyncCostPolicy {
  SyncCostPolicy._();

  /// When [LiveSyncService] is running it owns resume + reconnect pulls.
  /// Per-collection *SyncService connectivity handlers must stay quiet so a
  /// single network blip does not fire ~10 parallel full `syncNow()` waves.
  static bool allowPerServiceConnectivitySync({
    required bool liveSyncOwnsReconnect,
  }) {
    return !liveSyncOwnsReconnect;
  }

  /// Prefer a list payload for clock dirty entities (Firestore merge replaces
  /// arrays). Nested `dirty` maps under `set(..., merge: true)` accumulate
  /// keys forever and force other devices to pull every previously touched
  /// collection on each bump.
  static List<String> dirtyEntitiesForWrite(Set<String> dirty) {
    final list = dirty.map((e) => e.trim()).where((e) => e.isNotEmpty).toList()
      ..sort();
    return list;
  }

  /// Soft resume/reconnect: skip another wave if the previous one was recent.
  /// Lifecycle resume and connectivity restore share one [lastWaveAt] so a
  /// flapping radio + focus flicker cannot stack two multi-pull waves.
  static bool allowResumeOrReconnectWave({
    required DateTime? lastWaveAt,
    required DateTime now,
    required Duration minGap,
  }) {
    if (lastWaveAt == null) return true;
    return now.difference(lastWaveAt) >= minGap;
  }

  /// Whether reconcile may invalidate the incremental cursor for a
  /// serverCount > localCount gap. Fresh cursors should heal via incremental
  /// pull; full-collection invalidation is rate-limited to stop storms.
  static bool shouldInvalidateCursorForCountGap({
    required DateTime? lastCursorInvalidateAt,
    required DateTime now,
    required Duration minGap,
  }) {
    if (lastCursorInvalidateAt == null) return true;
    return now.difference(lastCursorInvalidateAt) >= minGap;
  }
}
