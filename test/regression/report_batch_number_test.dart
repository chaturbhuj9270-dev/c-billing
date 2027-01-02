// Every report that lists goods has a 'Batch' column, and the column changes
// no figure. Feature: batch-number-in-reports.
import 'dart:convert';
import 'dart:io';

import 'package:c_billing/core/printing/pharmacy_print_columns.dart';
import 'package:c_billing/core/services/bill_report_settings_service.dart';
import 'package:c_billing/core/services/inventory_report_service.dart';
import 'package:c_billing/core/services/local_database.dart';
import 'package:c_billing/core/services/purchase_report_settings_service.dart';
import 'package:c_billing/core/services/stock_report_settings_service.dart';
import 'package:c_billing/features/billing/domain/utils/bill_report_table_columns.dart';
import 'package:c_billing/features/billing/offline/controllers/bill_offline_controller.dart';
import 'package:c_billing/features/billing/offline/entities/bill_entity.dart';
import 'package:c_billing/features/inventory_management/domain/entities/product.dart';
import 'package:c_billing/features/inventory_management/domain/utils/report_batch_numbers.dart';
import 'package:c_billing/features/inventory_management/offline/controllers/purchase_batch_offline_controller.dart';
import 'package:c_billing/features/inventory_management/offline/controllers/purchase_offline_controller.dart';
import 'package:c_billing/features/product/offline/controllers/product_offline_controller.dart';
import 'package:c_billing/features/purchase_return/domain/entities/purchase_return.dart';
import 'package:c_billing/features/reports/data/services/unified_report_data_service.dart';
import 'package:c_billing/features/reports/domain/models/unified_report_kind.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoAuth extends FirebaseAuthPlatform {
  @override
  FirebaseAuthPlatform delegateFor({required FirebaseApp app}) => this;
  @override
  FirebaseAuthPlatform setInitialValues({
    PigeonUserDetails? currentUser,
    String? languageCode,
  }) => this;
  @override
  UserPlatform? get currentUser => null;
  @override
  Stream<UserPlatform?> authStateChanges() => Stream.value(null);
  @override
  Stream<UserPlatform?> idTokenChanges() => Stream.value(null);
  @override
  Stream<UserPlatform?> userChanges() => Stream.value(null);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  late Directory dir;
  late int riceId;

  Future<void> buy(String product, int id, double qty, String? batch) async {
    await PurchaseOfflineController.instance.addPurchase(
      productId: 'local_$id',
      productName: product,
      quantity: qty,
      unit: 'pcs',
      purchasePrice: 10,
      salesPrice: 15,
    );
    await PurchaseBatchOfflineController.instance.addBatch(
      productId: 'local_$id',
      productName: product,
      companyName: 'Agro',
      purchasePrice: 10,
      sellingPrice: 15,
      quantity: qty,
      batchNumber: batch,
    );
  }

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('report_batch');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => dir.path,
        );
    FirebaseAuthPlatform.instance = _NoAuth();
    await Firebase.initializeApp();
    await LocalDatabase.instance.initialize();

    Future<int> product(String name) async =>
        (await ProductOfflineController.instance.addProduct(
          name: name,
          companyName: 'Agro',
          indexNo: 1,
          purchasePrice: 10,
          salesPrice: 15,
          unit: 'pcs',
        )).id;
    riceId = await product('Rice');
    final sugarId = await product('Sugar');
    await buy('Rice', riceId, 5, 'RC-001');
    await buy('Rice', riceId, 7, 'RC-002');
    await buy('Sugar', sugarId, 3, null);

    BillItemEmbedded line(String name, String? batch, double returned) =>
        BillItemEmbedded(
          productId: 'local_$riceId',
          productName: name,
          sellingPrice: 15,
          quantity: 2,
          returnedQuantity: returned,
          subtotal: 30,
          batchNumber: batch,
        );
    await BillOfflineController.instance.addBill(
      items: [
        line('Rice', 'RC-001', 1),
        line('Rice', 'RC-002', 0),
        line('Sugar', null, 1),
      ],
      totalQuantity: 6,
      totalAmount: 90,
      finalAmount: 90,
    );
  });
  tearDownAll(() async {
    await LocalDatabase.instance.close();
    await dir.delete(recursive: true);
  });

  Future<UnifiedReportTable> report(UnifiedReportKind kind) {
    final now = DateTime.now();
    return UnifiedReportDataService.instance.build(
      kind: kind,
      start: now.subtract(const Duration(days: 1)),
      end: now.add(const Duration(days: 1)),
    );
  }

  List<String> column(UnifiedReportTable t, String header) => [
    for (final row in t.rows) row[t.headers.indexOf(header)],
  ];

  test('batch texts: each once, a dash without any', () {
    expect(ReportBatchNumbers.text([' A1 ', 'A1', null, '', 'B2']), 'A1, B2');
    expect(ReportBatchNumbers.text([null, ' ']), '-');
  });

  test('business reports with goods have a batch column', () async {
    for (final kind in [
      UnifiedReportKind.salesBills,
      UnifiedReportKind.salesReturns,
      UnifiedReportKind.purchases,
      UnifiedReportKind.products,
      UnifiedReportKind.stock,
    ]) {
      final t = await report(kind);
      expect(t.headers.where((h) => h == 'Batch'), hasLength(1), reason: '$kind');
      expect(kind.includeLabels, contains('Batch'), reason: '$kind');
      expect(t.rows, isNotEmpty, reason: '$kind');
      for (final row in t.rows) {
        expect(row, hasLength(t.headers.length), reason: '$kind');
      }
      for (final total in t.totals.keys) {
        expect(t.headers, contains(total), reason: '$kind');
      }
    }
  });

  test('sales and returns show the batch of the sold goods', () async {
    final sales = await report(UnifiedReportKind.salesBills);
    expect(column(sales, 'Batch'), ['RC-001, RC-002']);
    expect(sales.totals['Invoice Value'], '90.00');
    final returns = await report(UnifiedReportKind.salesReturns);
    expect(column(returns, 'Batch'), ['RC-001', '-']);
    expect(returns.totals['Return Value'], '30.00');
  });

  test('each purchase shows its own batch', () async {
    final t = await report(UnifiedReportKind.purchases);
    final byQty = Map.fromIterables(column(t, 'Qty'), column(t, 'Batch'));
    expect(byQty, {'5.0': 'RC-001', '7.0': 'RC-002', '3.0': '-'});
    expect(t.totals['Total'], '150.00');
  });

  test('products and stock show the batches that are left', () async {
    for (final (kind, name) in [
      (UnifiedReportKind.products, 'Name'),
      (UnifiedReportKind.stock, 'Product'),
    ]) {
      final t = await report(kind);
      final byName = Map.fromIterables(column(t, name), column(t, 'Batch'));
      expect(byName, {'Rice': 'RC-001, RC-002', 'Sugar': '-'});
    }
  });

  test('returned goods find their batch, not one of another product', () async {
    final batches = await ReportBatchNumbers.all();
    final rows = await PurchaseBatchOfflineController.instance.getAllBatches(
      includeConsumed: true,
    );
    final lot = rows.firstWhere((b) => b.batchNumber == 'RC-002');
    PurchaseReturnItem item(String product) => PurchaseReturnItem(
      id: '1',
      productId: 'local_$riceId',
      productName: product,
      batchId: '',
      localBatchId: lot.id,
      quantity: 1,
      rate: 10,
      amount: 10,
    );
    expect(batches.ofReturn([item('Rice')]), 'RC-002');
    expect(batches.ofReturn([item('Other')]), '-');
  });

  test('stock report file has the batch until it is switched off', () async {
    Future<List<String>> csv() async {
      final now = DateTime.now();
      final bytes = await InventoryReportService().buildCsvBytesWithOrderQty(
        products: [
          Product(
            id: 'local_$riceId',
            indexNo: 1,
            name: 'Rice',
            companyName: 'Agro',
            category: 'Food',
            purchasePrice: 10,
            salesPrice: 15,
            currentStock: 12,
            createdAt: now,
            updatedAt: now,
          ),
        ],
        orderQuantities: [null],
        reportType: ReportType.allProducts,
      );
      return utf8.decode(bytes).trim().split('\n');
    }

    final settings = StockReportSettingsService.instance;
    await settings.init();
    final lines = await csv();
    expect(lines[lines.length - 2], startsWith('S.No,Product Name,Batch,'));
    expect(lines.last, startsWith('1,"Rice","RC-001, RC-002","Food"'));

    await settings.setColumnVisibility('batch_number', false);
    expect((await csv()).join(), isNot(contains('RC-001')));
    await settings.setColumnVisibility('batch_number', true);
  });

  test('a shop with saved purchase columns gets the batch too', () async {
    SharedPreferences.setMockInitialValues({
      'purchase_report_columns': jsonEncode({
        'columns': [
          {'id': 'sr_no', 'name': 'Sr No', 'isVisible': true},
          {'id': 'product_name', 'name': 'Product Name', 'isVisible': true},
          {'id': 'company', 'name': 'Company', 'isVisible': false},
        ],
      }),
    });
    final settings = PurchaseReportSettingsService.instance;
    await settings.reload();
    expect(
      settings.visibleColumns.take(3).map((c) => c.id),
      ['sr_no', 'product_name', 'batch_number'],
    );
    expect(settings.isColumnVisible('company'), isFalse);
  });

  test('sales report adds the batch, the printed bill does not', () {
    const items = [
      (id: 'product_name', name: 'Product Name'),
      (id: 'quantity', name: 'Quantity'),
    ];
    final shown = BillReportTableColumns.withBatch(items);
    expect(shown.map((c) => c.id), ['product_name', 'batch_no', 'quantity']);
    // A shop that placed the column itself keeps its place.
    expect(BillReportTableColumns.withBatch(shown), shown);
    expect(
      BillReportSettingsService.instance.isColumnVisible(
        PharmacyPrintColumns.batchNo,
      ),
      isFalse,
    );
  });
}
