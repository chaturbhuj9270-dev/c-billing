// Billing search shows best sellers on top. Display order only: stock, bills
// and the ledger are never written. Feature: billing-checkout.
import 'dart:io';

import 'package:c_billing/core/database/local_store.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/local_database.dart';
import 'package:c_billing/features/billing/domain/utils/billing_product_ranking.dart';
import 'package:c_billing/features/billing/offline/controllers/bill_offline_controller.dart';
import 'package:c_billing/features/billing/offline/entities/bill_entity.dart';
import 'package:c_billing/features/billing/presentation/widgets/billing_add_items_widgets.dart';
import 'package:c_billing/features/inventory_management/domain/entities/product.dart';
import 'package:c_billing/features/inventory_management/offline/entities/purchase_batch_entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Product _product(String name, int code, {String category = 'General'}) =>
    Product(
      id: 'p$code',
      name: name,
      companyName: '',
      category: category,
      indexNo: code,
      currentStock: 20,
      salesPrice: 10,
      purchasePrice: 5,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('order', () {
    const counts = {'dolo 650': 9, 'crocin': 4, 'paracip 500': 30};
    const codes = {'Crocin': 1, 'Dolo 650': 2, 'Paracip 500': 3, 'Azee 500': 5};
    List<String> search(String query, List<String> matches) =>
        BillingProductRanking.searchResults(
          matches,
          query: query,
          nameOf: (n) => n,
          codeOf: (n) => codes[n]!,
          billCounts: counts,
        );

    test('most billed first, then A-Z', () {
      expect(
        BillingProductRanking.bestSellersFirst(
          ['Zinc', 'Crocin', 'Azee', 'Dolo 650'],
          nameOf: (n) => n,
          billCounts: counts,
        ),
        ['Dolo 650', 'Crocin', 'Azee', 'Zinc'],
      );
    });

    test('no sales yet keeps A-Z', () {
      expect(
        BillingProductRanking.bestSellersFirst(
          ['Zinc', 'azee', 'Crocin'],
          nameOf: (n) => n,
          billCounts: const {},
        ),
        ['azee', 'Crocin', 'Zinc'],
      );
    });

    test('the exact code or name typed stays above better sellers', () {
      expect(search('5', ['Dolo 650', 'Paracip 500', 'Azee 500']), [
        'Azee 500',
        'Paracip 500',
        'Dolo 650',
      ]);
      expect(search(' crocin ', ['Paracip 500', 'Crocin']).first, 'Crocin');
    });

    test('a name match leads a match on company or category', () {
      expect(search('dolo', ['Paracip 500', 'Dolo 650']), [
        'Dolo 650',
        'Paracip 500',
      ]);
    });

    test('a new bill adds one per product, however many lines', () {
      expect(
        BillingProductRanking.withNewBill(
          const {'dolo 650': 2},
          ['Dolo 650', ' dolo 650', 'Zinc'],
        ),
        {'dolo 650': 3, 'zinc': 1},
      );
    });

    test('only sold products get the label, at most ten', () {
      final many = {for (var i = 0; i < 15; i++) 'item $i': i};
      final top = BillingProductRanking.topNames(many.keys, many);
      expect(top, hasLength(10));
      expect(top, isNot(contains('item 4')));
      expect(BillingProductRanking.topNames(['A'], const {}), isEmpty);
    });
  });

  group('bill counts', () {
    late Directory dir;
    setUpAll(() async {
      dir = await Directory.systemTemp.createTemp('top_products');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => dir.path,
          );
      await LocalDatabase.instance.initialize();
    });
    tearDownAll(() async {
      await LocalDatabase.instance.close();
      await dir.delete(recursive: true);
    });

    BillItemEmbedded line(String name, double qty, {double returned = 0}) =>
        BillItemEmbedded(
          productId: 'x',
          productName: name,
          quantity: qty,
          sellingPrice: 10,
          subtotal: qty * 10,
          returnedQuantity: returned,
        );

    test('counts bills, not pieces; skips old, deleted and returned', () async {
      final now = DateTime.now();
      final bills = BillOfflineController.instance;
      Future<BillEntity> add(List<BillItemEmbedded> items, {int daysAgo = 1}) =>
          bills.addBill(
            items: items,
            totalQuantity: 1,
            totalAmount: 10,
            finalAmount: 10,
            billDate: now.subtract(Duration(days: daysAgo)),
          );
      await add([line(' Dolo 650 ', 1), line('dolo 650', 2)]);
      await add([line('DOLO 650', 1), line('Strip', 500)]);
      await add([line('Returned', 2, returned: 2)]);
      await add([line('Partly', 2, returned: 1)]);
      await add([line('Old', 1)], daysAgo: 200);
      final deleted = await add([line('Deleted', 1)]);
      deleted.syncStatus = BillSyncStatus.deleted;
      await LocalDatabase.instance.db.saveBill(deleted);

      expect(
        await bills.getBillCountsByProductName(
          now.subtract(BillingProductRanking.window),
        ),
        {'dolo 650': 2, 'strip': 1, 'partly': 1},
      );
    });
  });

  Future<void> open(
    WidgetTester tester,
    Map<String, int> counts, {
    List<PurchaseBatchEntity> batches = const [],
  }) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final products = [
      _product('Azee 500', 1),
      _product('Dolo 650', 2).copyWith(composition: 'Acetaminophen'),
      _product('Paracetamol 650 Extended Release Tablets Mint', 3),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AddItemsBottomSheet(
            products: products,
            allProducts: products,
            billItems: const [],
            availableBatches: batches,
            onBatchItemAdded: (_, _, _, _, _, _, _, _, _, _, _, _, _, _) {},
            onItemRemoved: (_) {},
            showSnackbar: (_, {isError = false, kind}) {},
            localizations: AppLocalizations('English'),
            billCounts: counts,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  double y(WidgetTester tester, String text) =>
      tester.getTopLeft(find.textContaining(text)).dy;

  testWidgets('sheet: best sellers on top with a label, also when searching', (
    tester,
  ) async {
    await open(tester, {
      'dolo 650': 3,
      'paracetamol 650 extended release tablets mint': 8,
    });
    expect(tester.takeException(), isNull);
    expect(y(tester, 'Paracetamol'), lessThan(y(tester, 'Dolo')));
    expect(y(tester, 'Dolo'), lessThan(y(tester, 'Azee')));
    expect(find.text('Top'), findsNWidgets(2));

    await tester.enterText(find.byType(TextField), '650');
    await tester.pump();
    expect(find.textContaining('Azee'), findsNothing);
    expect(y(tester, 'Paracetamol'), lessThan(y(tester, 'Dolo')));
  });

  testWidgets('composition search finds purchased stock', (tester) async {
    await open(
      tester,
      const {},
      batches: [
        PurchaseBatchEntity(
          productId: 'p2',
          productName: 'Dolo 650',
          companyName: 'Micro',
          productUniqueKey: 'dolo',
          purchasePrice: 5,
          sellingPrice: 10,
          quantityPurchased: 10,
          quantityRemaining: 10,
          purchaseDate: DateTime(2026),
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        )..id = 1,
      ],
    );
    await tester.enterText(find.byType(TextField), 'acetamin');
    await tester.pump();
    expect(find.text('Dolo 650'), findsOneWidget);
    expect(find.textContaining('Azee'), findsNothing);
  });

  testWidgets('sheet without sales keeps A-Z and no label', (tester) async {
    await open(tester, const {});
    expect(y(tester, 'Azee'), lessThan(y(tester, 'Dolo')));
    expect(y(tester, 'Dolo'), lessThan(y(tester, 'Paracetamol')));
    expect(find.text('Top'), findsNothing);
  });
}
