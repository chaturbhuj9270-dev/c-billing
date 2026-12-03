import 'package:c_billing/core/services/sync_bootstrap_policy.dart';
import 'package:c_billing/core/services/sync_query_helper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SyncBootstrapPolicy.decide', () {
    test('wiped local data => full refresh', () {
      expect(
        SyncBootstrapPolicy.decide(
          localDataWiped: true,
          localLooksEmpty: false,
        ),
        PostLoginSyncMode.fullRefresh,
      );
    });

    test('empty local DB => full refresh', () {
      expect(
        SyncBootstrapPolicy.decide(
          localDataWiped: false,
          localLooksEmpty: true,
        ),
        PostLoginSyncMode.fullRefresh,
      );
    });

    test('same shop with local rows => incremental', () {
      expect(
        SyncBootstrapPolicy.decide(
          localDataWiped: false,
          localLooksEmpty: false,
        ),
        PostLoginSyncMode.incremental,
      );
    });
  });

  group('SyncQueryHelper.beginSession cold start vs account switch', () {
    setUp(SyncQueryHelper.debugResetSession);

    test('cold start keeps a day-old cursor (persisted reopen)', () {
      SyncQueryHelper.beginSession('owner-1');
      final yesterday = DateTime.now().toUtc().subtract(const Duration(days: 1));
      expect(SyncQueryHelper.effectiveSince(yesterday), yesterday);
      expect(
        SyncQueryHelper.pullSince(localCount: 10, lastSync: yesterday),
        yesterday,
      );
    });

    test('account switch invalidates prior cursors', () {
      SyncQueryHelper.beginSession('owner-1');
      SyncQueryHelper.beginSession('owner-2');
      final yesterday = DateTime.now().toUtc().subtract(const Duration(days: 1));
      expect(SyncQueryHelper.effectiveSince(yesterday), isNull);
    });

    test('same uid beginSession is a no-op', () {
      SyncQueryHelper.beginSession('owner-1');
      final cursor = DateTime.now().toUtc().add(const Duration(seconds: 2));
      expect(SyncQueryHelper.effectiveSince(cursor), cursor);
      SyncQueryHelper.beginSession('owner-1');
      expect(SyncQueryHelper.effectiveSince(cursor), cursor);
    });
  });
}
