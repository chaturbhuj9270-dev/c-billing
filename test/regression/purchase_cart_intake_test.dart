import 'package:c_billing/features/billing/domain/entities/bill_tax_settings.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_cart_checkout.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_cart_line.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_cart_totals.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_tax_calculator.dart';
import 'package:c_billing/features/supplier/domain/utils/supplier_ledger_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:io';

PurchaseCartLine _line(double total) {
  final tax = PurchaseTaxResult.untaxed(lineTotal: total);
  return PurchaseCartLine(
    id: 't',
    productId: 'p1',
    productName: 'Item',
    quantity: 1,
    unit: 'pcs',
    displayQty: 1,
    displayUnit: 'pcs',
    purchasePrice: total,
    salesPrice: total + 1,
    isGstApplied: false,
    isInterstate: false,
    cgstPercent: 0,
    sgstPercent: 0,
    gstMode: GstMode.excludeGst,
    claimItc: true,
    taxSnapshot: tax,
    lineTotal: total,
  );
}

void main() {
  group('PurchaseCartTotals', () {
    test('grand total sums line totals', () {
      expect(
        PurchaseCartTotals.grandTotal([_line(100), _line(50.5)]),
        closeTo(150.5, 0.001),
      );
    });

    test('amount due = previous pending + cart grand', () {
      expect(
        PurchaseCartTotals.amountDue(
          previousPendingPayable: 200,
          cartGrandTotal: 150,
        ),
        350,
      );
      expect(
        PurchaseCartTotals.amountDue(
          previousPendingPayable: 0.004,
          cartGrandTotal: 10,
        ),
        10,
      );
    });

    test('session amount due is 0 when cart has no lines', () {
      expect(
        PurchaseCartTotals.sessionAmountDue(
          previousPendingPayable: 4000,
          cartGrandTotal: 0,
          cartHasLines: false,
        ),
        0,
      );
      expect(
        PurchaseCartTotals.sessionAmountDue(
          previousPendingPayable: 4000,
          cartGrandTotal: 500,
          cartHasLines: true,
        ),
        4500,
      );
    });

    test('clamp payment never exceeds due', () {
      expect(
        PurchaseCartTotals.clampPaymentAmount(
          requested: 999,
          amountDue: 100,
        ),
        100,
      );
      expect(
        PurchaseCartTotals.clampPaymentAmount(
          requested: 0,
          amountDue: 100,
        ),
        0,
      );
    });
  });

  group('PurchaseCartCheckout order', () {
    test('payment must follow processPurchaseLines', () {
      expect(
        PurchaseCartCheckout.paymentAfterPurchases([
          'processPurchaseLines',
          'addPaymentTransaction',
        ]),
        isTrue,
      );
      expect(
        PurchaseCartCheckout.paymentAfterPurchases([
          'addPaymentTransaction',
          'processPurchaseLines',
        ]),
        isFalse,
      );
      expect(
        PurchaseCartCheckout.paymentAfterPurchases(['processPurchaseLines']),
        isTrue,
      );
    });
  });

  group('Check payment maps to Bank', () {
    test('normalizePaymentMethod Check/Cheque/CHQ → Bank', () {
      expect(SupplierLedgerMath.normalizePaymentMethod('Check'), 'Bank');
      expect(SupplierLedgerMath.normalizePaymentMethod('Cheque'), 'Bank');
      expect(SupplierLedgerMath.normalizePaymentMethod('CHQ'), 'Bank');
      expect(SupplierLedgerMath.normalizePaymentMethod('Cash'), 'Cash');
    });
  });

  group('wiring', () {
    test('FAB opens supplier pick then cart session', () {
      final src = File(
        'lib/features/inventory_management/presentation/pages/'
        'enhanced_purchase_screen.dart',
      ).readAsStringSync();
      expect(src.contains('PurchaseSupplierPickSheet.show'), isTrue);
      expect(src.contains('PurchaseCartSessionPage'), isTrue);
      expect(
        src.contains('showAppPage(context, const PurchasePage'),
        isFalse,
      );
    });

    test('PurchasePage supports cartLineMode without processPurchase', () {
      final src = File(
        'lib/features/inventory_management/presentation/pages/'
        'purchase_page.dart',
      ).readAsStringSync();
      expect(src.contains('cartLineMode'), isTrue);
      expect(src.contains('PurchaseCartLine'), isTrue);
      expect(src.contains('if (widget.cartLineMode)'), isTrue);
      expect(src.contains('_supplierLocked'), isTrue);
      expect(src.contains('if (!_supplierLocked)'), isTrue);
      expect(src.contains('PurchaseCompanyPickSheet.show'), isTrue);
      expect(src.contains('if (!cartMode)'), isTrue);
      // Company picker is AppFormSheet; supplier inline dialog may remain.
      final companyPickerStart =
          src.indexOf('Future<Map<String, dynamic>?> _showInlineCompanyPicker');
      final companyPickerEnd = src.indexOf(
        'Future<Map<String, dynamic>?> _showInlineSupplierPicker',
      );
      expect(companyPickerStart, greaterThanOrEqualTo(0));
      expect(companyPickerEnd, greaterThan(companyPickerStart));
      final companyPicker =
          src.substring(companyPickerStart, companyPickerEnd);
      expect(companyPicker.contains('PurchaseCompanyPickSheet.show'), isTrue);
      expect(companyPicker.contains('showDialog'), isFalse);
      expect(companyPicker.contains('AlertDialog'), isFalse);
    });

    test('checkout commits purchases then payment', () {
      final src = File(
        'lib/features/inventory_management/presentation/pages/'
        'purchase_cart_session_page.dart',
      ).readAsStringSync();
      expect(src.contains('processPurchase'), isTrue);
      expect(src.contains('addPaymentTransaction'), isTrue);
      expect(src.contains('_buildSupplierCard'), isTrue);
      expect(src.contains('_buildGlassyAddFab'), isTrue);
      expect(src.contains('cartItemsBadge'), isTrue);
      expect(src.contains('amountDueBreakdown'), isTrue);
      expect(src.contains('sessionAmountDue'), isTrue);
      expect(src.contains('BackdropFilter'), isTrue);
      // Empty state has no solid in-body Add pill — glassy circular FAB only.
      final emptyStart = src.indexOf('Widget _buildEmptyState');
      final emptyEnd = src.indexOf('Widget _buildLineCard');
      expect(emptyStart, greaterThanOrEqualTo(0));
      expect(emptyEnd, greaterThan(emptyStart));
      final emptySrc = src.substring(emptyStart, emptyEnd);
      expect(emptySrc.contains('AppPillButton'), isFalse);
      expect(src.contains('_buildPendingChip'), isFalse);
      expect(
        src.contains('CustomerTransactionOfflineController'),
        isFalse,
      );
    });

    test('company pick sheet uses AppFormSheet chrome', () {
      final src = File(
        'lib/features/inventory_management/presentation/widgets/'
        'purchase_company_pick_sheet.dart',
      ).readAsStringSync();
      expect(src.contains('showAppFormSheet'), isTrue);
      expect(src.contains('AppFormSheetScaffold'), isTrue);
      expect(src.contains('AlertDialog'), isFalse);
    });

    test('purchase supplier add auto-selects via QuickAddPartySheet', () {
      final src = File(
        'lib/features/inventory_management/presentation/pages/'
        'purchase_page.dart',
      ).readAsStringSync();
      expect(src.contains('_quickAddAndSelectSupplier'), isTrue);
      expect(src.contains('QuickAddPartySheet.supplier'), isTrue);
      expect(src.contains('addPickerItemIfAbsent'), isTrue);
      expect(src.contains('_selectedSupplier = item'), isTrue);
      expect(src.contains('_showAddSupplierDialog'), isFalse);
    });

    test('supplier pick sheet empty UX and id alignment', () {
      final src = File(
        'lib/features/inventory_management/presentation/widgets/'
        'purchase_supplier_pick_sheet.dart',
      ).readAsStringSync();
      expect(src.contains('noSuppliersAvailable'), isTrue);
      expect(src.contains('purchaseSupplierPickerId'), isTrue);
      expect(src.contains('cartEmptyHint'), isFalse);
      expect(src.contains("'local_\${"), isFalse);
    });
  });
}
