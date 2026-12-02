import 'package:flutter/widgets.dart';

/// Pure timing / lifecycle rules for [LiveSyncService].
///
/// Kept free of Firebase so regression tests can lock cross-device pull
/// behaviour without a device or network.
class LiveSyncPolicy {
  LiveSyncPolicy._();

  /// How often open screens pull deltas while the app is interactive.
  static const Duration screenRefreshEvery = Duration(seconds: 30);

  /// Min gap before a newly opened screen triggers another pull.
  static const Duration screenOpenMinGap = Duration(seconds: 3);

  /// Min gap per collection when switching dashboard / web-shell tabs.
  static const Duration tabSwitchMinGap = Duration(seconds: 3);

  /// Debounce before pushing a local Drift write to Firestore.
  static const Duration localPushDebounce = Duration(milliseconds: 500);

  /// Ignore rapid resume events (e.g. desktop focus flicker).
  static const Duration resumeDebounce = Duration(seconds: 10);

  /// Collections the main shell must keep fresh so the home dashboard and
  /// unfocused-but-open desktop windows still see other devices' edits.
  static const Set<String> shellWatchEntities = {
    'customers',
    'customer_transactions',
    'suppliers',
    'companies',
    'products',
    'purchases',
    'purchaseBatches',
    'bills',
    'eventOrders',
    'expenses',
  };

  /// Pulls stay on while the UI is visible — including desktop `inactive`
  /// (window open but not focused). Only pause when the app is truly
  /// backgrounded / detached (no collection listeners; cost stays bounded).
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
