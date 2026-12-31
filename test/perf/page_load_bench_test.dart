// How long the reads behind each page take on a busy shop's database file.
// Not a regression test: it prints timings and the dashboard figures, so a
// change can be compared with the code before it.
//
//   flutter test test/perf/page_load_bench_test.dart
import 'dart:io';
import 'dart:math';

import 'package:c_billing/core/database/local_store.dart';
import 'package:c_billing/core/services/local_database.dart';
import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/offline/controllers/bill_offline_controller.dart';
import 'package:c_billing/features/billing/offline/entities/bill_entity.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_offline_controller.dart';
import 'package:c_billing/features/customer/offline/entities/customer_entity.dart';
import 'package:c_billing/features/customer/offline/entities/customer_transaction_entity.dart';
import 'package:c_billing/features/dashboard/data/datasources/dashboard_local_datasource.dart';
import 'package:c_billing/features/dashboard/domain/repositories/dashboard_repository_interface.dart';
import 'package:c_billing/features/event_order/offline/controllers/event_order_offline_controller.dart';
import 'package:c_billing/features/event_order/offline/entities/event_order_entity.dart';
import 'package:c_billing/features/inventory_management/offline/controllers/purchase_batch_offline_controller.dart';
import 'package:c_billing/features/inventory_management/offline/entities/purchase_batch_entity.dart';
import 'package:c_billing/features/inventory_management/offline/entities/purchase_entity.dart';
import 'package:c_billing/features/product/offline/controllers/product_offline_controller.dart';
import 'package:c_billing/features/product/offline/entities/product_entity.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _OwnFolder extends PathProviderPlatform {
  _OwnFolder(this.path);
  final String path;
  @override
  Future<String?> getApplicationDocumentsPath() async => path;
  @override
  Future<String?> getTemporaryPath() async => path;
}

Future<void> _seed() async {
  final db = LocalDatabase.instance.db;
  final random = Random(7);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day, 0, 1);
  DateTime day(int i, int perDay) => today.subtract(Duration(days: i ~/ perDay));
  await db.transaction(() async {
    for (var i = 1; i <= 2000; i++) {
      await db.saveProduct(
        ProductEntity(
          serverId: 'product-server-$i',
          indexNo: i,
          name: 'Product $i',
          companyName: 'Company ${i % 40}',
          category: 'Category ${i % 15}',
          purchasePrice: 80,
          salesPrice: 120,
          currentStock: 20,
          unit: 'pcs',
          createdAt: day(i, 20),
          updatedAt: day(i, 20),
        ),
      );
    }
    for (var i = 1; i <= 1500; i++) {
      await db.saveCustomer(
        CustomerEntity(
          serverId: 'customer-server-$i',
          name: 'Customer $i',
          mobile: '${9000000000 + i}',
          currentPendingAmount: i % 3 == 0 ? i * 1.25 : 0,
          createdAt: day(i, 5),
          updatedAt: day(i, 5),
        ),
      );
    }
    for (var i = 1; i <= 4000; i++) {
      final productId = 'product-server-${1 + i % 2000}';
      final qty = 5.0 + random.nextInt(40);
      final left = i.isEven ? 0.0 : (qty / 2).floorToDouble();
      await db.savePurchase(
        PurchaseEntity(
          serverId: 'purchase-server-$i',
          productId: productId,
          productName: 'Product ${1 + i % 2000}',
          quantity: qty,
          unit: 'pcs',
          purchasePrice: 80,
          salesPrice: 120,
          totalAmount: qty * 80 * 1.18,
          createdAt: day(i, 12),
          updatedAt: day(i, 12),
        ),
      );
      await db.saveBatch(
        PurchaseBatchEntity(
          serverId: 'batch-server-$i',
          productId: productId,
          productName: 'Product ${1 + i % 2000}',
          companyName: 'Company ${i % 40}',
          productUniqueKey: 'product ${1 + i % 2000}',
          purchasePrice: 80,
          sellingPrice: 120,
          quantityPurchased: qty,
          quantityRemaining: left,
          isConsumed: left == 0,
          purchaseDate: day(i, 12),
          createdAt: day(i, 12),
          updatedAt: day(i, 12),
        ),
      );
    }
    for (var i = 1; i <= 4000; i++) {
      final items = [
        for (var k = 0; k < 5; k++)
          BillItemEmbedded(
            itemId: 'item-$i-$k',
            productId: 'product-server-${1 + (i * 7 + k) % 2000}',
            productName: 'Product ${1 + (i * 7 + k) % 2000}',
            sellingPrice: 120,
            purchasePrice: 80,
            quantity: 2,
            returnedQuantity: i % 25 == 0 && k == 0 ? 1 : 0,
            subtotal: 240,
            unit: 'pcs',
          ),
      ];
      await db.saveBill(
        BillEntity(
          serverId: 'bill-server-$i',
          customerId: 'customer-server-${1 + i % 1500}',
          customerName: 'Customer ${1 + i % 1500}',
          items: items,
          totalQuantity: 10,
          totalAmount: 1200,
          discountAmount: 50,
          finalAmount: 1150,
          pendingAmount: i % 4 == 0 ? 150 : 0,
          paidAmount: i % 4 == 0 ? 1000 : 1150,
          billDate: day(i, 15),
          syncStatus: BillSyncStatus.synced,
          createdAt: day(i, 15).add(Duration(seconds: i % 15)),
          updatedAt: day(i, 15),
        ),
      );
    }
    for (var i = 1; i <= 6000; i++) {
      await db.saveTransaction(
        CustomerTransactionEntity(
          customerId: 'customer-server-${1 + i % 1500}',
          customerName: 'Customer ${1 + i % 1500}',
          transactionType: i.isEven
              ? TransactionType.payment
              : TransactionType.billCreated,
          amount: 100.0 + i % 9,
          balanceAfter: 0,
          transactionDate: day(i, 20),
          createdAt: day(i, 20),
          updatedAt: day(i, 20),
        ),
      );
    }
    for (var i = 1; i <= 400; i++) {
      await db.saveEventOrder(
        EventOrderEntity(
          serverId: 'order-server-$i',
          customerId: 'customer-server-$i',
          customerName: 'Customer $i',
          eventDate: today.add(Duration(days: i - 200)),
          subEvents: [],
          items: [
            OrderItemEmbedded(
              id: 'o$i',
              productId: 'product-server-$i',
              productName: 'Product $i',
              quantity: 2,
              rate: 120,
              subtotal: 240,
              total: 240,
            ),
          ],
          totalAmount: 240,
          advanceAmount: 40,
          remainingAmount: 200,
          status: i % 5,
          createdAt: day(i, 4),
          updatedAt: day(i, 4),
        ),
      );
    }
  });
}

Future<void> _time(String name, Future<Object?> Function() work) async {
  await work(); // warm up
  final runs = <int>[];
  for (var i = 0; i < 7; i++) {
    final clock = Stopwatch()..start();
    await work();
    runs.add(clock.elapsedMicroseconds);
  }
  runs.sort();
  // ignore: avoid_print
  print('[BENCH] ${name.padRight(34)} ${(runs[3] / 1000).toStringAsFixed(1)} ms');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('page reads', () async {
    debugPrint = (String? message, {int? wrapWidth}) {};
    final folder = await Directory.systemTemp.createTemp('page_load_bench');
    PathProviderPlatform.instance = _OwnFolder(folder.path);
    await LocalDatabase.instance.initialize();
    await _seed();

    final dashboard = DashboardLocalDataSource.instance;
    for (final filter in [
      DashboardFilter.today,
      DashboardFilter.thisMonth,
      DashboardFilter.all,
    ]) {
      final params = DashboardParams(filter: filter);
      await _time(
        'dashboard ${filter.name}',
        () => dashboard.fetchDashboardSummary(params: params),
      );
      final summary = await dashboard.fetchDashboardSummary(params: params);
      // ignore: avoid_print
      print('[FIGURES] ${filter.name} ${summary.toJson()..remove('lastUpdated')}');
    }
    final bills = BillOfflineController.instance;
    await _time('bills: all rows', () => bills.getAllBills());
    await _time('bills: rows to page model', () async {
      return (await bills.watchAllBills().first).map(Bill.fromBillEntity).toList();
    });
    await _time('bills: page opened on today', () async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      return [
        for (final bill in await bills.watchAllBills().first)
          if (!bill.billDate.isBefore(today)) Bill.fromBillEntity(bill),
      ];
    });
    await _time(
      'products',
      () => ProductOfflineController.instance.getAllProducts(),
    );
    await _time(
      'open batches',
      () => PurchaseBatchOfflineController.instance.getAllBatches(),
    );
    await _time(
      'all batches',
      () => PurchaseBatchOfflineController.instance.getAllBatches(
        includeConsumed: true,
      ),
    );
    await _time(
      'customers',
      () => CustomerOfflineController.instance.getAllCustomers(),
    );
    await _time(
      'orders',
      () => EventOrderOfflineController.instance.watchAllEventOrders().first,
    );

    await LocalDatabase.instance.close();
    await folder.delete(recursive: true);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
