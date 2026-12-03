// Regression guard: app-wide pull-to-refresh (no short-interval auto poll).
// Feature: app-pull-to-refresh.
import 'package:c_billing/common_widgets/pull_to_refresh.dart';
import 'package:c_billing/core/services/live_sync_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('screenRefreshEvery is a budget constant, not a short blind poll', () {
    // Kept for registry/cost budgets; must never drive Timer.periodic.
    expect(LiveSyncPolicy.screenRefreshEvery.inSeconds, greaterThanOrEqualTo(30));
    expect(LiveSyncPolicy.screenRefreshEvery.inSeconds, lessThanOrEqualTo(60));
    // Open-gap may stay ~30s; that only rate-limits revisit pulls, not background.
    expect(LiveSyncPolicy.screenOpenMinGap.inSeconds, greaterThanOrEqualTo(20));
    expect(LiveSyncPolicy.screenOpenMinGap.inSeconds, lessThanOrEqualTo(45));
  });

  test('shellWatchEntities stays the home/report pull set', () {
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
  });

  test('PullToRefresh.syncAndReload always runs local reload', () async {
    var reloads = 0;
    // Empty entity set skips LiveSync work (no Firebase) but must still reload UI.
    await PullToRefresh.syncAndReload(
      entities: const <String>{},
      reload: () async {
        reloads++;
      },
    );
    expect(reloads, 1);
  });
}
