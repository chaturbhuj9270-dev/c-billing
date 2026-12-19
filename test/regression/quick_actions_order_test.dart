import 'dart:io';

import 'package:c_billing/common_widgets/quick_actions_order.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('kQuickActionsDisplayOrder', () {
    test('locks ops modules without bottom-tab duplicates', () {
      expect(kQuickActionsDisplayOrder, [
        QuickActionIds.invoices,
        QuickActionIds.products,
        QuickActionIds.suppliers,
        QuickActionIds.companies,
        QuickActionIds.purchaseReturn,
        QuickActionIds.events,
        QuickActionIds.quotations,
        QuickActionIds.expenses,
        QuickActionIds.reports,
        QuickActionIds.barcode,
        QuickActionIds.gst,
      ]);
    });

    test('contains each QuickActionIds value exactly once', () {
      const allIds = [
        QuickActionIds.invoices,
        QuickActionIds.products,
        QuickActionIds.suppliers,
        QuickActionIds.companies,
        QuickActionIds.purchaseReturn,
        QuickActionIds.events,
        QuickActionIds.quotations,
        QuickActionIds.expenses,
        QuickActionIds.reports,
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

    test('omits bottom-tab destinations', () {
      const bottomTabDupes = {
        'billing',
        'customers',
        'availability',
        'purchase',
        'dashboard',
      };
      expect(
        kQuickActionsDisplayOrder.toSet().intersection(bottomTabDupes),
        isEmpty,
      );
    });
  });

  group('orderQuickActionIds', () {
    test('filters by access while preserving display order', () {
      final ordered = orderQuickActionIds([
        QuickActionIds.gst,
        QuickActionIds.products,
        QuickActionIds.invoices,
        QuickActionIds.expenses,
      ]);
      expect(ordered, [
        QuickActionIds.invoices,
        QuickActionIds.products,
        QuickActionIds.expenses,
        QuickActionIds.gst,
      ]);
    });

    test('drops unknown ids', () {
      final ordered = orderQuickActionIds([
        QuickActionIds.invoices,
        'not-a-real-action',
        QuickActionIds.reports,
      ]);
      expect(ordered, [
        QuickActionIds.invoices,
        QuickActionIds.reports,
      ]);
    });
  });

  group('wiring', () {
    test('quick actions builds expenses and reports; not bottom tabs', () {
      final src = File(
        'lib/common_widgets/quick_actions_overlay.dart',
      ).readAsStringSync();
      expect(src.contains('QuickActionIds.expenses'), isTrue);
      expect(src.contains('QuickActionIds.reports'), isTrue);
      expect(src.contains('ExpensesPage'), isTrue);
      expect(src.contains('UnifiedReportsPage'), isTrue);
      expect(src.contains('QuickActionIds.billing'), isFalse);
      expect(src.contains('QuickActionIds.customers'), isFalse);
      expect(src.contains('QuickActionIds.availability'), isFalse);
      expect(src.contains('QuickActionIds.purchase,'), isFalse);
      expect(src.contains('CustomerTransactionOfflineController'), isFalse);
      expect(src.contains('Timer.periodic'), isFalse);
    });

    test('flyout keeps account/settings; ops moved out of business section', () {
      final src = File(
        'lib/features/dashboard/presentation/pages/flyout_menu.dart',
      ).readAsStringSync();
      expect(src.contains("route: 'ShopDetails'"), isTrue);
      expect(src.contains("route: 'Employees'"), isTrue);
      expect(src.contains("route: 'Profile'"), isTrue);
      // Ops hubs live in Quick Actions — not duplicated in flyout Business.
      final businessStart = src.indexOf('final business = <_MenuItem>[');
      final manageStart = src.indexOf('final manage = <_MenuItem>[');
      expect(businessStart, greaterThanOrEqualTo(0));
      expect(manageStart, greaterThan(businessStart));
      final businessBlock = src.substring(businessStart, manageStart);
      expect(businessBlock.contains("route: 'Gst'"), isFalse);
      expect(businessBlock.contains("route: 'Expenses'"), isFalse);
      expect(businessBlock.contains("route: 'Reports'"), isFalse);
    });
  });
}
