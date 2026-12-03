/// Pure rules for post-login sync mode (unit-tested; no Firebase).
///
/// Full collection downloads on every splash/login made ₹50–100/month
/// impossible. Same-shop reopen with local data must stay incremental.
enum PostLoginSyncMode {
  /// Local DB was wiped or empty — download everything once.
  fullRefresh,

  /// Same shop, local rows present — push pending + pull since cursor.
  incremental,
}

abstract final class SyncBootstrapPolicy {
  static PostLoginSyncMode decide({
    required bool localDataWiped,
    required bool localLooksEmpty,
  }) {
    if (localDataWiped || localLooksEmpty) {
      return PostLoginSyncMode.fullRefresh;
    }
    return PostLoginSyncMode.incremental;
  }
}
