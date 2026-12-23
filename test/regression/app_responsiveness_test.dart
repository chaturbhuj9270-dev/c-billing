import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  test('always-on chrome does not blur every frame', () {
    expect(_read('lib/common_widgets/app_top_bar.dart').contains('BackdropFilter'), isFalse);
    expect(
      _read('lib/common_widgets/glassy_bottom_nav_bar.dart').contains('BackdropFilter'),
      isFalse,
    );
    expect(
      _read('lib/common_widgets/glass_summary_card.dart').contains('BackdropFilter'),
      isFalse,
    );
    expect(
      _read('lib/common_widgets/collapsible_overview_card.dart').contains('BackdropFilter'),
      isFalse,
    );
    expect(
      _read(
        'lib/features/inventory_management/presentation/pages/purchase_cart_session_page.dart',
      ).contains('BackdropFilter'),
      isTrue,
    );
  });

  test('home totals start when Home is shown, not at shell create', () {
    final page = _read(
      'lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart',
    );
    expect(page.contains('return OptimizedDashboardCubit()'), isTrue);
    expect(page.contains('_ensureDashboardReady'), isTrue);
    expect(page.contains('WebShell.dashboard'), isTrue);
  });

  test('bill date-range reads stay inclusive and SQL-filtered', () {
    final store = _read('lib/core/database/local_store.dart');
    expect(store.contains('loadBillsInDateRange'), isTrue);
    expect(store.contains('isBiggerOrEqualValue(start)'), isTrue);
    expect(store.contains('isSmallerOrEqualValue(end)'), isTrue);
    expect(store.contains('loadBillById'), isTrue);

    final bills = _read(
      'lib/features/billing/offline/controllers/bill_offline_controller.dart',
    );
    expect(bills.contains('loadBillsInDateRange'), isTrue);
    expect(bills.contains('loadBillsForGstPeriod'), isTrue);
    expect(bills.contains('loadUnsyncedBills'), isTrue);
    expect(
      bills.contains('_db.loadBillById(id)'),
      isTrue,
    );
  });

  test('stock reload and bills stream avoid full-page churn', () {
    final stock = _read(
      'lib/features/availability/presentation/pages/availability_page.dart',
    );
    expect(stock.contains('showSpinner'), isTrue);
    expect(stock.contains('_loadInFlight'), isTrue);
    expect(stock.contains("_onStockFilterChanged('low_stock')"), isTrue);

    final list = _read(
      'lib/features/billing/presentation/pages/bills_list_page.dart',
    );
    expect(list.contains('Bills stream fired'), isFalse);
    expect(list.contains('Bill.fromBillEntity'), isTrue);
  });
}
