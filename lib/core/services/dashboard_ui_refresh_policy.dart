/// Pure rules for how often the dashboard home may visibly re-read / rebuild
/// from background sync noise (Drift watches, DashboardRefreshService after
/// remote imports). Pull-to-refresh, tab enter, filter changes and Retry stay
/// immediate via [force].
///
/// Kept free of Flutter/Firebase so regression tests can lock the behaviour.
class DashboardUiRefreshPolicy {
  DashboardUiRefreshPolicy._();

  /// Minimum gap between automatic (non-forced) dashboard UI refreshes.
  /// Shorter gaps felt like polling while the shell sat on home.
  static const Duration autoUiMinGap = Duration(seconds: 45);

  /// Whether an automatic UI refresh should run now.
  ///
  /// [force] is true for pull-to-refresh, tab enter, Retry, and filter changes.
  static bool shouldApplyAutoUiRefresh({
    required DateTime now,
    required DateTime? lastAppliedAt,
    required bool force,
  }) {
    if (force) return true;
    if (lastAppliedAt == null) return true;
    return now.difference(lastAppliedAt) >= autoUiMinGap;
  }
}
