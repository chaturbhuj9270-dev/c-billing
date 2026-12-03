// Regression guard: dashboard home UI refresh cadence. Feature: dashboard-refresh-control.
import 'package:c_billing/core/services/dashboard_ui_refresh_policy.dart';
import 'package:c_billing/core/services/live_sync_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DashboardUiRefreshPolicy', () {
    final now = DateTime(2026, 3, 15, 12, 0, 0);

    test('autoUiMinGap is at least 30s (no few-second polling feel)', () {
      expect(
        DashboardUiRefreshPolicy.autoUiMinGap.inSeconds,
        greaterThanOrEqualTo(30),
      );
      expect(
        DashboardUiRefreshPolicy.autoUiMinGap.inSeconds,
        lessThanOrEqualTo(120),
      );
    });

    test('force always applies', () {
      expect(
        DashboardUiRefreshPolicy.shouldApplyAutoUiRefresh(
          now: now,
          lastAppliedAt: now,
          force: true,
        ),
        isTrue,
      );
    });

    test('first auto refresh applies when never refreshed', () {
      expect(
        DashboardUiRefreshPolicy.shouldApplyAutoUiRefresh(
          now: now,
          lastAppliedAt: null,
          force: false,
        ),
        isTrue,
      );
    });

    test('auto refresh blocked inside min gap', () {
      expect(
        DashboardUiRefreshPolicy.shouldApplyAutoUiRefresh(
          now: now,
          lastAppliedAt: now.subtract(const Duration(seconds: 10)),
          force: false,
        ),
        isFalse,
      );
    });

    test('auto refresh allowed after min gap', () {
      expect(
        DashboardUiRefreshPolicy.shouldApplyAutoUiRefresh(
          now: now,
          lastAppliedAt: now.subtract(
            DashboardUiRefreshPolicy.autoUiMinGap + const Duration(seconds: 1),
          ),
          force: false,
        ),
        isTrue,
      );
    });
  });

  test('shellWatchEntities remains the home pull set (not continuous watch)', () {
    // Used by pull-to-refresh / tab enter — must stay home-relevant & small.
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
    expect(LiveSyncPolicy.shellWatchEntities.length, lessThanOrEqualTo(6));
  });
}
