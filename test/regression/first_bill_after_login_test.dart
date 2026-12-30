import 'dart:io';

import 'package:c_billing/core/database/local_import.dart';
import 'package:c_billing/core/services/inventory_integration_service.dart';
import 'package:c_billing/core/services/local_database.dart';
import 'package:c_billing/features/billing/domain/entities/bill_item.dart';
import 'package:c_billing/features/billing/offline/controllers/bill_offline_controller.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_offline_controller.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_transaction_offline_controller.dart';
import 'package:c_billing/features/inventory_management/offline/controllers/purchase_batch_offline_controller.dart';
import 'package:c_billing/features/product/offline/controllers/product_offline_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The first bill after a new sign-in is made while the whole shop is still
/// being downloaded. It must come out at once, reduce the stock and stay on
/// the customer ledger.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late final products = ProductOfflineController.instance;
  late final batches = PurchaseBatchOfflineController.instance;
  late final customers = CustomerOfflineController.instance;
  late final ledger = CustomerTransactionOfflineController.instance;
  late final bills = BillOfflineController.instance;
  final print = debugPrint;
  const at = '2026-01-01T10:00:00.000';
  const later = '2026-02-01T10:00:00.000';

  setUpAll(() async {
    debugPrint = (String? _, {int? wrapWidth}) {};
    dir = await Directory.systemTemp.createTemp('first_bill');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => dir.path,
        );
    await LocalDatabase.instance.initialize();
  });
  tearDownAll(() async {
    debugPrint = print;
    await LocalDatabase.instance.close();
    await dir.delete(recursive: true);
  });
  setUp(() => LocalDatabase.instance.clearAllData());

  Map<String, dynamic> product(int i, {String updated = at}) => {
    'id': 'product-id-$i',
    'name': 'Product $i',
    'companyName': 'Co',
    'purchasePrice': 10,
    'salesPrice': 20,
    'currentStock': 50,
    'createdAt': at,
    'updatedAt': updated,
  };
  Map<String, dynamic> batch(int i, {String updated = at}) => {
    'id': 'b$i',
    'productId': 'product-id-$i',
    'productName': 'Product $i',
    'companyName': 'Co',
    'purchasePrice': 10,
    'sellingPrice': 20,
    'quantityPurchased': 50,
    'quantityRemaining': 50,
    'purchaseDate': at,
    'createdAt': at,
    'updatedAt': updated,
  };
  Map<String, dynamic> customer(int i) => {
    'id': 'c$i',
    'firstName': 'Customer $i',
    'contact': '${9000000000 + i}',
    'createdAt': at,
    'updatedAt': at,
  };
  Map<String, dynamic> transaction(int i, {required int customer}) => {
    'id': 't$i',
    'customerId': 'c$customer',
    'customerName': 'Customer $customer',
    'transactionType': 'BILL_GENERATED',
    'amount': 100,
    'billId': 'old$i',
    'createdAt': at,
    'updatedAt': at,
  };
  Map<String, dynamic> bill(int i) => {
    'id': 'old$i',
    'customerId': 'c${i % 50}',
    'totalAmount': 100,
    'totalQuantity': 1,
    'finalAmount': 100,
    'paidAmount': 0,
    'pendingAmount': 100,
    'paymentStatus': 'pending',
    'billDate': at,
    'createdAt': at,
    'updatedAt': at,
    'items': [
      {'productId': 'product-id-1', 'productName': 'Product 1', 'quantity': 1},
    ],
  };
  final line = BillItem(
    id: 'line',
    billId: '',
    productId: 'product-id-3',
    productName: 'Product 3',
    purchasePrice: 10,
    sellingPrice: 20,
    quantity: 2,
    subtotal: 40,
  );
  Future<IntegratedBillResult> sell() =>
      InventoryIntegrationService.instance.processBill(
        customerId: 'c1',
        customerName: 'Customer 1',
        items: [line],
        totalQuantity: 2,
        totalAmount: 40,
        finalAmount: 40,
      );

  test('a bill made during the first download is saved at once', () async {
    await batches.importFromServer([for (var i = 0; i < 20; i++) batch(i)]);
    await products.importFromServer([for (var i = 0; i < 20; i++) product(i)]);
    await customers.importFromServer([
      for (var i = 0; i < 50; i++) customer(i),
    ]);

    var finished = false;
    final download = Future.wait([
      bills.importFromServer([for (var i = 0; i < 4000; i++) bill(i)]),
      ledger.importFromServer([
        for (var i = 0; i < 4000; i++) transaction(i, customer: i % 50),
      ]),
    ]).then((_) => finished = true);

    // The screen gets its turn while rows are being saved.
    var turns = 0;
    var longest = Duration.zero;
    final gap = Stopwatch()..start();
    while (turns < 20) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
      if (gap.elapsed > longest) longest = gap.elapsed;
      gap.reset();
      turns++;
    }
    expect(finished, isFalse, reason: 'the download blocked the app');
    expect(longest, lessThan(const Duration(milliseconds: 250)));

    final resume = await LocalImport.pause();
    final sold = await sell();
    await ledger.addBillTransaction(
      customerId: 'c1',
      customerName: 'Customer 1',
      amount: 40,
      billId: 'local_${sold.billEntity!.id}',
    );
    resume();
    expect(finished, isFalse, reason: 'the bill waited for the download');
    expect(sold.success, isTrue);
    expect(sold.consumedBatches.single.quantityConsumed, 2);

    await download;
    expect(
      (await batches.getBatchesByProductId(
        'product-id-3',
      )).single.quantityRemaining,
      48,
    );
    expect(
      (await products.getProductByServerId('product-id-3'))!.currentStock,
      48,
    );
    // 80 old bills of 100, and the new one.
    expect(
      (await customers.getCustomerByServerId('c1'))!.currentPendingAmount,
      8040,
    );
    expect(await bills.getBillById(sold.billEntity!.id), isNotNull);
  });

  test('a later import step keeps the stock a bill has just taken', () async {
    await batches.importFromServer([batch(3)]);
    await products.importFromServer([product(3)]);
    // p3 comes last, so the sale happens after the table was read.
    final stock = batches.importFromServer([
      for (var i = 100; i < 6000; i++) batch(i),
      batch(3, updated: later),
    ]);
    await Future<void>.delayed(const Duration(milliseconds: 1));
    await LocalImport.first(sell);
    await stock;
    expect(
      (await batches.getBatchesByProductId(
        'product-id-3',
      )).single.quantityRemaining,
      48,
    );
  });

  test(
    'a new payment is never taken for an old one of the same amount',
    () async {
      await customers.importFromServer([customer(1)]);
      final before = await ledger.newestLocalId();
      await ledger.addPaymentTransaction(
        customerId: 'c1',
        customerName: 'Customer 1',
        amount: 100,
      );
      await ledger.importFromServer([
        transaction(1, customer: 1)..['amount'] = 500,
        transaction(2, customer: 1)
          ..['transactionType'] = 'RECEIVED'
          ..['billId'] = null,
      ], newestLocalId: before);
      expect(
        (await customers.getCustomerByServerId('c1'))!.currentPendingAmount,
        300,
      );
    },
  );

  test('signing in to another shop stops the old download', () async {
    final old = expectLater(
      products.importFromServer([for (var i = 0; i < 6000; i++) product(i)]),
      throwsStateError,
    );
    await Future<void>.delayed(const Duration(milliseconds: 1));
    await LocalDatabase.instance.clearAllData();
    await old;
    expect(await products.getTotalCount(), 0);
    // The next shop imports normally.
    await products.importFromServer([product(1)]);
    expect(await products.getTotalCount(), 1);
  });

  test('imports go on after a bill failed', () async {
    await expectLater(
      LocalImport.first<void>(() async => throw StateError('no')),
      throwsStateError,
    );
    final resume = await LocalImport.pause();
    resume();
    resume();
    await products.importFromServer([product(1)]);
    expect(await products.getTotalCount(), 1);
  });

  group('order of the steps', () {
    String read(String path) => File(path).readAsStringSync();

    test('stock is downloaded before the products that need it', () {
      final sync = read('lib/core/services/sync_bootstrap.dart');
      expect(sync, contains("'products': loadStockAndProducts,"));
      final load = sync.substring(sync.indexOf('loadStockAndProducts() async'));
      expect(
        load.indexOf('PurchaseBatchSyncService.instance.forceFullSync()'),
        lessThan(load.indexOf('ProductSyncService.instance.forceFullRefresh')),
      );
    });

    test('the bill pauses the download, never while the user is asked', () {
      final page = read(
        'lib/features/billing/presentation/pages/billing_page.dart',
      );
      final save = page.substring(
        page.indexOf('void Function()? resumeImports;'),
      );
      int at(String text) {
        final i = save.indexOf(text);
        expect(i, isNonNegative, reason: text);
        return i;
      }

      final pause = at('resumeImports = await LocalImport.pause();');
      expect(
        pause,
        greaterThan(at('if (payment == null || !mounted) return;')),
      );
      expect(pause, lessThan(at('.processBill(')));
      expect(
        at('resumeImports.call();\n      '),
        lessThan(at('await _showBillPdfPreview(createdBill);')),
      );
      expect(save, contains('resumeImports?.call();'));
    });
  });
}
