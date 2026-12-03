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

  test('shell watches home-relevant collections only (not all masters)', () {
    expect(
      LiveSyncPolicy.shellWatchEntities,
      containsAll([
        'customers',
        'customer_transactions',
        'bills',
        'products',
        'eventOrders',
        'expenses',
      ]),
    );
    // Masters pull on tab enter — keeping them in the shell forced multi-pull
    // on every remote clock bump while idling on home.
    expect(LiveSyncPolicy.shellWatchEntities.contains('suppliers'), isFalse);
    expect(LiveSyncPolicy.shellWatchEntities.contains('companies'), isFalse);
    expect(LiveSyncPolicy.shellWatchEntities.contains('purchases'), isFalse);
    expect(
      LiveSyncPolicy.shellWatchEntities.contains('purchaseBatches'),
      isFalse,
    );
    expect(LiveSyncPolicy.shellWatchEntities.length, lessThanOrEqualTo(6));
  });

  test('UX force-refresh gaps stay within aggressive monthly cost budget', () {
    // screenRefreshEvery is retained as a named budget constant; collection
    // pulls are signal-driven via syncMeta/clock, not a blind Timer.periodic.
    expect(
      LiveSyncPolicy.screenRefreshEvery.inSeconds,
      greaterThanOrEqualTo(30),
    );
    expect(LiveSyncPolicy.screenRefreshEvery.inSeconds, lessThanOrEqualTo(60));
    expect(LiveSyncPolicy.screenOpenMinGap.inSeconds, greaterThanOrEqualTo(20));
    expect(LiveSyncPolicy.screenOpenMinGap.inSeconds, lessThanOrEqualTo(45));
    expect(LiveSyncPolicy.tabSwitchMinGap.inSeconds, greaterThanOrEqualTo(15));
    expect(LiveSyncPolicy.tabSwitchMinGap.inSeconds, lessThanOrEqualTo(40));
    expect(LiveSyncPolicy.resumeDebounce.inSeconds, greaterThanOrEqualTo(90));
    expect(LiveSyncPolicy.resumePullMinGap.inSeconds, greaterThanOrEqualTo(60));
    expect(LiveSyncPolicy.reconcileMinGap.inMinutes, greaterThanOrEqualTo(10));
    expect(
      LiveSyncPolicy.cursorInvalidateMinGap.inMinutes,
      greaterThanOrEqualTo(15),
    );
    expect(
      LiveSyncPolicy.sessionReconcileDelay.inSeconds,
      greaterThanOrEqualTo(60),
    );
    expect(LiveSyncPolicy.localPushDebounce.inMilliseconds, equals(500));
  });

  test('shell watch includes bills so home dashboard can pull sales', () {
    expect(LiveSyncPolicy.shellWatchEntities.contains('bills'), isTrue);
  });
}
