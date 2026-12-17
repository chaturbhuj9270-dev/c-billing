import 'package:c_billing/common_widgets/quick_actions_order.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('kQuickActionsDisplayOrder', () {
    test('locks most-used-first retail order with all known ids', () {
      expect(kQuickActionsDisplayOrder, [
        QuickActionIds.billing,
        QuickActionIds.invoices,
        QuickActionIds.products,
        QuickActionIds.customers,
        QuickActionIds.availability,
        QuickActionIds.purchase,
        QuickActionIds.suppliers,
        QuickActionIds.companies,
        QuickActionIds.purchaseReturn,
        QuickActionIds.events,
        QuickActionIds.quotations,
        QuickActionIds.barcode,
        QuickActionIds.gst,
      ]);
    });

    test('contains each QuickActionIds value exactly once', () {
      const allIds = [
        QuickActionIds.billing,
        QuickActionIds.invoices,
        QuickActionIds.products,
        QuickActionIds.customers,
        QuickActionIds.availability,
        QuickActionIds.purchase,
        QuickActionIds.suppliers,
        QuickActionIds.companies,
        QuickActionIds.purchaseReturn,
        QuickActionIds.events,
        QuickActionIds.quotations,
        QuickActionIds.barcode,
        QuickActionIds.gst,
      ];
      expect(kQuickActionsDisplayOrder.toSet(), allIds.toSet());
      expect(kQuickActionsDisplayOrder.length, allIds.length);
      expect(
        kQuickActionsDisplayOrder.toSet().length,
        kQuickActionsDisplayOrder.length,
      );
    });
  });

  group('orderQuickActionIds', () {
    test('filters by access while preserving display order', () {
      final ordered = orderQuickActionIds([
        QuickActionIds.gst,
        QuickActionIds.customers,
        QuickActionIds.billing,
        QuickActionIds.products,
      ]);
      expect(ordered, [
        QuickActionIds.billing,
        QuickActionIds.products,
        QuickActionIds.customers,
        QuickActionIds.gst,
      ]);
    });

    test('drops unknown ids', () {
      final ordered = orderQuickActionIds([
        QuickActionIds.billing,
        'not-a-real-action',
        QuickActionIds.invoices,
      ]);
      expect(ordered, [
        QuickActionIds.billing,
        QuickActionIds.invoices,
      ]);
    });
  });
}
