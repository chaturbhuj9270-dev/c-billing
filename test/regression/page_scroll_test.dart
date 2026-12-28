import 'dart:io';

import 'package:c_billing/features/inventory_management/offline/entities/purchase_batch_entity.dart';
import 'package:c_billing/features/inventory_management/presentation/widgets/purchase_card_widget.dart';
import 'package:c_billing/features/inventory_management/presentation/widgets/purchase_list_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

PurchaseBatchEntity _batch(int id, DateTime day) => PurchaseBatchEntity(
  productId: 'p$id',
  productName: 'Product $id',
  companyName: 'Company',
  modelName: '',
  category: 'Tools',
  productUniqueKey: 'product $id',
  purchasePrice: 10,
  sellingPrice: 12,
  quantityPurchased: 2,
  quantityRemaining: 2,
  purchaseDate: day,
  createdAt: day,
  updatedAt: day,
)..id = id;

void main() {
  Future<List<int>> pumpPurchases(
    WidgetTester tester,
    List<PurchaseBatchEntity> purchases,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final tapped = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PurchaseListWidget(
            purchases: purchases,
            onPurchaseTap: (p) => tapped.add(p.id),
          ),
        ),
      ),
    );
    return tapped;
  }

  testWidgets('a busy day does not build every purchase card at once', (
    tester,
  ) async {
    final day = DateTime(2026, 12, 20, 10);
    await pumpPurchases(tester, [
      for (var i = 1; i <= 200; i++) _batch(i, day),
    ]);

    expect(find.byType(PurchaseCardWidget).evaluate().length, lessThan(20));
    // The day total still counts all 200 purchases, not only the built ones.
    expect(find.text('200 purchases · ₹4,000'), findsOneWidget);
  });

  testWidgets('purchases stay grouped by day, newest day first', (
    tester,
  ) async {
    final tapped = await pumpPurchases(tester, [
      _batch(1, DateTime(2026, 12, 18, 9)),
      _batch(2, DateTime(2026, 12, 20, 9)),
      _batch(3, DateTime(2026, 12, 18, 11)),
    ]);

    double top(Finder f) => tester.getTopLeft(f).dy;
    final order = [
      top(find.text('20 Dec 2026').first),
      top(find.byKey(const ValueKey(2))),
      top(find.text('18 Dec 2026').first),
      top(find.byKey(const ValueKey(3))),
      top(find.byKey(const ValueKey(1))),
    ];
    expect(order, [...order]..sort());
    expect(find.text('2 purchases · ₹40'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey(3)));
    expect(tapped, [3]);
  });

  test('scrolled page content sits in its own layer', () {
    const pages = [
      'billing/presentation/pages/billing_page.dart',
      'billing/presentation/pages/bill_settings_page.dart',
      'customer/presentation/pages/customer_details_page.dart',
      'dashboard/presentation/pages/profile_page.dart',
      'event_order/presentation/pages/event_order_list_page.dart',
      'event_order/presentation/pages/event_order_screen.dart',
      'inventory_management/presentation/pages/purchase_page.dart',
      'reports/presentation/pages/unified_reports_page.dart',
      'shop/presentation/pages/shop_details_page.dart',
      'supplier/presentation/pages/supplier_transactions_page.dart',
    ];
    for (final page in pages) {
      expect(
        File('lib/features/$page').readAsStringSync(),
        contains('RepaintBoundary(child:'),
        reason: page,
      );
    }
  });
}
