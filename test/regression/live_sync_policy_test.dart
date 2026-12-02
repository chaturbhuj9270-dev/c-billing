// Regression guard: cross-device pull cadence / lifecycle. Feature: realtime-sync.
import 'package:c_billing/core/services/live_sync_policy.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LiveSyncPolicy.allowsPulls', () {
    test('resumed and inactive keep pulling (visible desktop window)', () {
      expect(LiveSyncPolicy.allowsPulls(AppLifecycleState.resumed), isTrue);
      expect(LiveSyncPolicy.allowsPulls(AppLifecycleState.inactive), isTrue);
    });

    test('paused / hidden / detached stop pulls', () {
      expect(LiveSyncPolicy.allowsPulls(AppLifecycleState.paused), isFalse);
      expect(LiveSyncPolicy.allowsPulls(AppLifecycleState.hidden), isFalse);
      expect(LiveSyncPolicy.allowsPulls(AppLifecycleState.detached), isFalse);
    });
  });

  test('shell watches every synced collection used on the home dashboard', () {
    expect(
      LiveSyncPolicy.shellWatchEntities,
      containsAll([
        'customers',
        'customer_transactions',
        'bills',
        'products',
        'purchases',
        'purchaseBatches',
        'eventOrders',
        'expenses',
        'suppliers',
        'companies',
      ]),
    );
  });

  test('UX force-refresh gaps stay within cost budget', () {
    // screenRefreshEvery is retained as a named budget constant; collection
    // pulls are signal-driven via syncMeta/clock, not a blind Timer.periodic.
    expect(
      LiveSyncPolicy.screenRefreshEvery.inSeconds,
      greaterThanOrEqualTo(15),
    );
    expect(LiveSyncPolicy.screenRefreshEvery.inSeconds, lessThanOrEqualTo(45));
    expect(LiveSyncPolicy.screenOpenMinGap.inSeconds, lessThanOrEqualTo(10));
    expect(LiveSyncPolicy.tabSwitchMinGap.inSeconds, lessThanOrEqualTo(8));
    expect(LiveSyncPolicy.localPushDebounce.inMilliseconds, equals(500));
  });

  test('shell watch includes bills so home dashboard can pull sales', () {
    expect(LiveSyncPolicy.shellWatchEntities.contains('bills'), isTrue);
  });
}
