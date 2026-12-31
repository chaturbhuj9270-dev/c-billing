import 'dart:async';
import 'dart:io';

import 'package:c_billing/core/database/app_database.dart';
import 'package:c_billing/core/database/local_store.dart';
import 'package:c_billing/core/services/local_database.dart';
import 'package:c_billing/core/services/local_user_data_guard.dart';
import 'package:c_billing/core/ui/pane_visibility.dart';
import 'package:c_billing/features/billing/offline/controllers/bill_offline_controller.dart';
import 'package:c_billing/features/billing/offline/entities/bill_entity.dart';
import 'package:c_billing/features/customer/offline/entities/customer_entity.dart';
import 'package:c_billing/features/customer/offline/entities/customer_transaction_entity.dart';
import 'package:c_billing/features/dashboard/data/datasources/dashboard_local_datasource.dart';
import 'package:c_billing/features/dashboard/data/repositories/dashboard_offline_repository.dart';
import 'package:c_billing/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:c_billing/features/dashboard/domain/repositories/dashboard_repository_interface.dart';
import 'package:c_billing/features/event_order/offline/entities/event_order_entity.dart';
import 'package:c_billing/features/inventory_management/offline/controllers/purchase_batch_offline_controller.dart';
import 'package:c_billing/features/inventory_management/offline/entities/purchase_batch_entity.dart';
import 'package:c_billing/features/inventory_management/offline/entities/purchase_entity.dart';
import 'package:c_billing/features/product/offline/controllers/product_offline_controller.dart';
import 'package:c_billing/features/product/offline/entities/product_entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _OwnFolder extends PathProviderPlatform {
  _OwnFolder(this.path);
  final String path;
  @override
  Future<String?> getApplicationDocumentsPath() async => path;
  @override
  Future<String?> getTemporaryPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day, 0, 1);
  final lastYear = DateTime(now.year - 1, 6, 1);

  BillItemEmbedded line(
    String id, {
    String? productId = 'p1',
    double quantity = 2,
    double returned = 0,
  }) => BillItemEmbedded(
    itemId: id,
    productId: productId,
    productName: 'Product $productId',
    purchasePrice: 80,
    sellingPrice: 100,
    quantity: quantity,
    returnedQuantity: returned,
    subtotal: 100 * quantity,
  );

  BillEntity bill(
    List<BillItemEmbedded> items, {
    double amount = 200,
    double pending = 0,
    DateTime? date,
    BillSyncStatus status = BillSyncStatus.synced,
  }) => BillEntity(
    customerId: 'c1',
    customerName: 'Asha',
    items: items,
    totalAmount: amount,
    finalAmount: amount,
    pendingAmount: pending,
    paidAmount: amount - pending,
    billDate: date ?? today,
    syncStatus: status,
    createdAt: date ?? today,
    updatedAt: date ?? today,
  );

  PurchaseBatchEntity batch(
    String productId, {
    required double bought,
    required double left,
    bool consumed = false,
    BatchSyncStatus status = BatchSyncStatus.synced,
  }) => PurchaseBatchEntity(
    productId: productId,
    productName: 'Product $productId',
    companyName: '',
    productUniqueKey: productId,
    purchasePrice: 80,
    sellingPrice: 100,
    quantityPurchased: bought,
    quantityRemaining: left,
    isConsumed: consumed,
    purchaseDate: today,
    syncStatus: status,
    createdAt: today,
    updatedAt: today,
  );

  group('with a shop database', () {
    late Directory folder;
    late AppDatabase db;

    setUpAll(() async {
      folder = await Directory.systemTemp.createTemp('page_speed');
      PathProviderPlatform.instance = _OwnFolder(folder.path);
      await LocalDatabase.instance.initialize();
      db = LocalDatabase.instance.db;
    });
    setUp(() => db.clearAll());
    tearDownAll(() async {
      await LocalDatabase.instance.close();
      await folder.delete(recursive: true);
    });

    test('bill lines read on first use keep every change', () async {
      final id = await db.saveBill(bill([line('a'), line('b')]));

      final read = (await db.loadBillById(id))!;
      expect(read.items.map((i) => i.itemId), ['a', 'b']);
      read.items[1].returnedQuantity = 1;
      await db.saveBill(read);
      expect((await db.loadBillById(id))!.items[1].returnedQuantity, 1);

      // Saved without anybody looking at the lines.
      final untouched = (await db.loadBillById(id))!..notes = 'x';
      await db.saveBill(untouched);
      expect((await db.loadBillById(id))!.items, hasLength(2));

      // Replaced before they were read.
      final replaced = (await db.loadBillById(id))!..items = [line('c')];
      expect(replaced.items.single.itemId, 'c');
      expect((await db.loadBillById(id))!.copyWith().items, hasLength(2));
    });

    test('dashboard figures are the same as worked out by hand', () async {
      await db.saveProduct(
        ProductEntity(
          serverId: 'p1',
          name: 'Product p1',
          purchasePrice: 80,
          salesPrice: 100,
          createdAt: today,
          updatedAt: today,
        ),
      );
      await db.saveCustomer(
        CustomerEntity(
          serverId: 'c1',
          name: 'Asha',
          mobile: '9',
          currentPendingAmount: 50,
          createdAt: today,
          updatedAt: today,
        ),
      );
      // 200 sold; 300 sold with one of three pieces returned; an old bill.
      await db.saveBill(bill([line('a')], pending: 50));
      await db.saveBill(
        bill([line('b', quantity: 3, returned: 1)], amount: 300),
      );
      await db.saveBill(bill([line('old')], date: lastYear));
      await db.saveBill(bill([line('x')], status: BillSyncStatus.deleted));
      // Stock: 4 left of 10, one used up, one deleted.
      await db.saveBatch(batch('p1', bought: 10, left: 4));
      await db.saveBatch(batch('p1', bought: 5, left: 0, consumed: true));
      await db.saveBatch(
        batch('p1', bought: 7, left: 7, status: BatchSyncStatus.deleted),
      );
      // The first batch has an invoice with GST.
      await db.savePurchase(
        PurchaseEntity(
          productId: 'p1',
          productName: 'Product p1',
          quantity: 10,
          unit: 'pcs',
          purchasePrice: 80,
          salesPrice: 100,
          totalAmount: 944,
          isGstApplied: true,
          taxableValue: 800,
          createdAt: today,
          updatedAt: today,
        ),
      );
      await db.saveTransaction(
        CustomerTransactionEntity(
          customerId: 'c1',
          customerName: 'Asha',
          transactionType: TransactionType.payment,
          amount: 150,
          balanceAfter: 50,
          transactionDate: today,
          createdAt: today,
          updatedAt: today,
        ),
      );
      await db.saveEventOrder(
        EventOrderEntity(
          customerId: 'c1',
          eventDate: today,
          subEvents: [],
          items: [
            OrderItemEmbedded(
              productId: 'p1',
              productName: 'Product p1',
              quantity: 2,
              rate: 100,
              subtotal: 200,
              total: 200,
            ),
          ],
          totalAmount: 200,
          advanceAmount: 80,
          remainingAmount: 120,
          createdAt: today,
          updatedAt: today,
        ),
      );

      final figures = await DashboardLocalDataSource.instance
          .fetchDashboardSummary(
            params: const DashboardParams(filter: DashboardFilter.today),
          );
      expect(figures.totalSales, 500);
      expect(figures.totalReturns, 100);
      expect(figures.netSales, 400);
      expect(figures.totalBillsCount, 2);
      expect(figures.periodPendingAmount, 50 + 120);
      expect(figures.totalPendingAmount, 50 + 120);
      expect(figures.totalCollectedAmount, 150 + 80);
      expect(figures.stockValue, 4 * 80);
      expect(figures.lowStockCount, 1);
      expect(figures.totalPurchases, 944 + 5 * 80);
      expect(figures.purchaseOrders, 2);
      expect(figures.eventOrdersProfit, 2 * (100 - 80));
      expect(figures.profit, 2 * 20 + 2 * 20 + 40);
    });

    test('lighter reads return what the full reads return', () async {
      for (final (index, serverId) in ['s1', null, 's3', 's1'].indexed) {
        await db.saveProduct(
          ProductEntity(
            serverId: serverId,
            name: 'P$index',
            purchasePrice: 10.0 + index,
            salesPrice: 20,
            syncStatus: index == 2 ? SyncStatus.deleted : SyncStatus.synced,
            createdAt: today.subtract(Duration(days: index)),
            updatedAt: today,
          ),
        );
      }
      final expected = <String, double>{};
      for (final p in await ProductOfflineController.instance.getAllProducts()) {
        if (p.serverId != null) expected[p.serverId!] = p.purchasePrice;
        expected['local_${p.id}'] = p.purchasePrice;
      }
      expect(
        await ProductOfflineController.instance.getPurchasePricesById(),
        expected,
      );

      await db.saveBatch(batch('p1', bought: 3, left: 3));
      await db.saveBatch(batch('p2', bought: 3, left: 0, consumed: true));
      await db.saveBatch(
        batch('p3', bought: 3, left: 3, status: BatchSyncStatus.deleted),
      );
      final open = await PurchaseBatchOfflineController.instance
          .getAllBatches();
      expect(open.map((b) => b.productId), ['p1']);
    });

    test('best sellers count sold minus returned pieces', () async {
      await db.saveBill(
        bill([line('a'), line('b', productId: 'p2', quantity: 5, returned: 1)]),
      );
      await db.saveBill(bill([line('c'), line('d', productId: '')]));
      await db.saveBill(bill([line('e', quantity: 1, returned: 1)]));
      await db.saveBill(bill([]));
      await db.saveBill(
        bill([line('x', quantity: 99)], status: BillSyncStatus.deleted),
      );

      final top = await DashboardOfflineRepository.instance
          .getTopSellingProducts(limit: 10);
      expect({
        for (final p in top)
          p['productId']: (p['totalQty'], p['totalAmount'], p['billCount']),
      }, {'p1': (4.0, 400.0, 2), 'p2': (4.0, 400.0, 1)});
      expect(
        await BillOfflineController.instance.getAllBillLines(),
        hasLength(4),
      );
    });

    test('dashboard is worked out again only when it would be shown', () async {
      var wanted = false;
      final shown = <DashboardSummary>[];
      final watch = DashboardLocalDataSource.instance
          .watchDashboardSummary(
            params: const DashboardParams(filter: DashboardFilter.today),
            wanted: () => wanted,
          )
          .listen(shown.add);
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(shown, isEmpty, reason: 'nothing changed yet');

      await db.saveBill(bill([line('a')]));
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(shown, isEmpty);

      wanted = true;
      await db.saveBill(bill([line('b')]));
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(shown.single.totalSales, 400);
      await watch.cancel();
    });
  });

  testWidgets('a hidden section waits and catches up when opened', (
    tester,
  ) async {
    final changes = StreamController<int>();
    final key = GlobalKey<_SectionState>();
    Widget shell({required bool visible}) => PaneVisibility(
      visible: visible,
      child: _Section(key: key, changes: changes.stream),
    );

    await tester.pumpWidget(shell(visible: true));
    changes.add(1);
    key.currentState!.change();
    await tester.pump();
    expect(key.currentState!.seen, [1]);
    expect(key.currentState!.reloads, 1);

    await tester.pumpWidget(shell(visible: false));
    changes.add(2);
    key.currentState!
      ..change()
      ..change();
    await tester.pump();
    expect(key.currentState!.seen, [1]);
    expect(key.currentState!.reloads, 1);

    await tester.pumpWidget(shell(visible: true));
    await tester.pump();
    expect(key.currentState!.seen, [1, 2]);
    expect(key.currentState!.reloads, 2, reason: 'once for all changes');

    await tester.pumpWidget(const SizedBox());
    unawaited(changes.close());
  });

  test('the bills page does not start a sync because a sync finished', () {
    // Reloading on "success" also started the next sync, without an end.
    final page = File(
      'lib/features/billing/presentation/pages/bills_list_page.dart',
    ).readAsStringSync();
    expect(page, isNot(contains('BillSyncService.instance.addListener')));
  });

  test('a refresh of the bills page keeps bills outside the chosen dates', () {
    // They are filtered on the page; loading only the range lost the others
    // (and made the totals too low) once the dates were cleared.
    final page = File(
      'lib/features/billing/presentation/pages/bills_list_page.dart',
    ).readAsStringSync();
    expect(page, isNot(contains('getBillsByDateRange')));
  });

  test('unread copies of whole lists leave the preferences', () async {
    SharedPreferences.setMockInitialValues({
      'purchase_products_cache': '[]',
      'customer_list_cache': '[]',
      'held_bill_drafts_v1': 'keep',
    });
    await LocalUserDataGuard.removeOldListCaches();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {'held_bill_drafts_v1'});
  });
}

class _Section extends StatefulWidget {
  const _Section({super.key, required this.changes});
  final Stream<int> changes;
  @override
  State<_Section> createState() => _SectionState();
}

class _SectionState extends State<_Section> with PaneRefreshMixin<_Section> {
  final seen = <int>[];
  int reloads = 0;
  late final StreamSubscription<int> _sub;

  @override
  void initState() {
    super.initState();
    _sub = pauseWhileHidden(widget.changes.listen(seen.add));
  }

  void change() => reloadWhenVisible(_reload);
  void _reload() => setState(() => reloads++);

  @override
  void dispose() {
    unawaited(_sub.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}
