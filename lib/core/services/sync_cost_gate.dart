/// Tiny flag shared by [LiveSyncService] and per-collection *SyncService
/// connectivity handlers — avoids circular imports between those layers.
class SyncCostGate {
  SyncCostGate._();

  /// Set true while LiveSyncService is running and owns resume/reconnect pulls.
  static bool liveSyncOwnsReconnect = false;
}
