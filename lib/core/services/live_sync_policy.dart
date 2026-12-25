import 'package:flutter/widgets.dart';

/// Pure timing / lifecycle rules for [LiveSyncService].
///
/// Kept free of Firebase so regression tests can lock cross-device pull
/// behaviour without a device or network.
///
/// Cross-device pulls are **signal-driven**: open screens register entities via
/// [shellWatchEntities] / LiveRefreshMixin, but collection deltas run when the
/// shop `syncMeta/clock` revision advances (another device pushed), not on a
/// blind multi-collection timer. Tab switch / resume / screen-open may still
/// force a light refresh for UX.
class LiveSyncPolicy {
  LiveSyncPolicy._();

  /// Legacy budget constant retained for registry/tests. **Not** a
  /// `Timer.periodic` interval — there is no blind multi-collection poll.
  /// Signal-driven pulls use [SyncSignalPolicy]; UX force-refreshes use
  /// [screenOpenMinGap] / [tabSwitchMinGap] / pull-to-refresh (`Duration.zero`).
  static const Duration screenRefreshEvery = Duration(seconds: 45);

  /// Min gap before a newly opened screen triggers another pull.
  /// Revisit-within-gap is intentional; there is no background ~30s timer.
  static const Duration screenOpenMinGap = Duration(seconds: 30);

  /// Min gap per collection when switching dashboard / web-shell tabs.
  static const Duration tabSwitchMinGap = Duration(seconds: 25);

  /// Debounce before pushing a local Drift write to Firestore.
  static const Duration localPushDebounce = Duration(milliseconds: 500);

  /// Wait before the one repeat that follows a sync (edit or signal during it).
  static const Duration repeatDelay = Duration(milliseconds: 300);

  /// Wait before attempt [retries] + 1 to push rows that could not be sent.
  /// It grows to five minutes: each attempt costs reads, and a row the server
  /// refuses would otherwise be retried every 30 seconds for ever. A new edit,
  /// a network return and an app resume start again at the first step.
  static Duration pushRetryDelay(int retries) {
    const steps = [2, 5, 15, 30, 60, 120, 300];
    return Duration(seconds: steps[retries.clamp(0, steps.length - 1)]);
  }

  /// Ignore rapid resume / reconnect soft-refresh waves (focus flicker,
  /// connectivity flapping). Shared gate for lifecycle + network restore.
  static const Duration resumeDebounce = Duration(seconds: 120);

  /// Per-entity min gap used on resume / reconnect pulls (soft refresh).
  static const Duration resumePullMinGap = Duration(seconds: 90);

  /// Min gap between `count()` reconcile checks per collection.
  static const Duration reconcileMinGap = Duration(minutes: 15);

  /// Min gap before reconcile may wipe an incremental cursor (full pull).
  static const Duration cursorInvalidateMinGap = Duration(minutes: 30);

  /// Delay after LiveSync start before the first watched-only count reconcile.
  /// Lets initial syncs finish; avoids a 10-collection count storm at login.
  static const Duration sessionReconcileDelay = Duration(minutes: 2);

  /// Home-relevant collections pulled when the user opens/returns to the
  /// dashboard tab or uses pull-to-refresh on home. The shell does **not**
  /// keep these registered for continuous clock-driven pulls (that caused
  /// visible multi-second UI refresh churn). Masters (suppliers / companies /
  /// purchases / purchaseBatches) still pull only on their tab enter via
  /// OptimizedDashboard `_refreshTabData`.
  static const Set<String> shellWatchEntities = {
    'customers',
    'customer_transactions',
    'products',
    'bills',
    'eventOrders',
    'expenses',
  };

  /// Pulls stay on while the UI is visible — including desktop `inactive`
  /// (window open but not focused). Only pause when the app is truly
  /// backgrounded / detached (no data-collection listeners; cost stays
  /// bounded to the single syncMeta clock doc).
  static bool allowsPulls(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
      case AppLifecycleState.inactive:
        return true;
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        return false;
    }
  }
}
