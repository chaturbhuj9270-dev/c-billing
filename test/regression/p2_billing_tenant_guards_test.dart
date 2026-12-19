import 'dart:io';

import 'package:c_billing/features/billing/domain/entities/bill_tax_settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BillTaxSettings owner-scoped prefs', () {
    test('scopedPrefsKey includes owner id', () {
      expect(
        BillTaxSettings.scopedPrefsKey('tax_enable_cgst', 'owner123'),
        'tax_enable_cgst_owner123',
      );
      expect(
        BillTaxSettings.scopedPrefsKey('tax_default_include', null),
        'tax_default_include_anonymous',
      );
    });

    test('isPrefsKey matches legacy and scoped tax keys', () {
      expect(BillTaxSettings.isPrefsKey('tax_enable_cgst'), isTrue);
      expect(BillTaxSettings.isPrefsKey('tax_enable_cgst_abc'), isTrue);
      expect(BillTaxSettings.isPrefsKey('bill_enable_extra_charges'), isTrue);
      expect(BillTaxSettings.isPrefsKey('held_bill_drafts_v1'), isFalse);
    });

    test('load/save use scopedPrefsKey helper in source', () {
      final src = File(
        'lib/features/billing/domain/entities/bill_tax_settings.dart',
      ).readAsStringSync();
      expect(src.contains('TenantContext.dataOwnerIdOrNull'), isTrue);
      expect(src.contains('scopedPrefsKey'), isTrue);
      expect(src.contains('clearAllPrefs'), isTrue);
    });
  });

  group('LocalUserDataGuard tax wipe', () {
    test('logout wipe clears BillTaxSettings prefs', () {
      final guard = File(
        'lib/core/services/local_user_data_guard.dart',
      ).readAsStringSync();
      expect(guard.contains('BillTaxSettings.clearAllPrefs'), isTrue);
    });
  });

  group('Composition dealer billing', () {
    test('billing forces no tax breakdown when composition', () {
      final billing = File(
        'lib/features/billing/presentation/pages/billing_page.dart',
      ).readAsStringSync();
      expect(billing.contains('_isCompositionDealer'), isTrue);
      expect(billing.contains('if (_isCompositionDealer) return null;'), isTrue);
      expect(billing.contains('compositionBillingNoGst'), isTrue);
      expect(billing.contains('shop.isCompositionDealer'), isTrue);
    });
  });

  group('Billing customer gstin publish', () {
    test('_publishBillingCustomers includes gstin map key', () {
      final billing = File(
        'lib/features/billing/presentation/pages/billing_page.dart',
      ).readAsStringSync();
      expect(billing.contains("'gstin': entity.gstin"), isTrue);
    });
  });

  group('Add-items productIdsMatch', () {
    test('GST/HSN/pack lookup uses productIdsMatch', () {
      final addItems = File(
        'lib/features/billing/presentation/widgets/billing_add_items_widgets.dart',
      ).readAsStringSync();
      expect(addItems.contains('product_id_matching.dart'), isTrue);
      expect(
        addItems.contains('productIdsMatch(p!.id, batch.productId)'),
        isTrue,
      );
      expect(
        addItems.contains('productIdsMatch(batchPid, product.id)'),
        isTrue,
      );
    });
  });

  group('Employee TenantContext paths', () {
    test('purchase return suppliers prefer offline / TenantContext', () {
      final screen = File(
        'lib/features/purchase_return/presentation/pages/purchase_return_screen.dart',
      ).readAsStringSync();
      final pick = File(
        'lib/features/inventory_management/presentation/widgets/'
        'purchase_supplier_pick_sheet.dart',
      ).readAsStringSync();
      expect(screen.contains('PurchaseSupplierPickSheet'), isTrue);
      expect(screen.contains('FirebaseAuth'), isFalse);
      expect(pick.contains('SupplierOfflineController.instance'), isTrue);
      expect(pick.contains('FirebaseAuth'), isFalse);
    });

    test('purchase page does not dual-write product stock with auth.uid', () {
      final src = File(
        'lib/features/inventory_management/presentation/pages/purchase_page.dart',
      ).readAsStringSync();
      expect(src.contains("collection('products')"), isFalse);
      expect(src.contains('FirebaseAuth'), isFalse);
      expect(src.contains('ProductSyncService.instance.syncNow()'), isTrue);
    });

    test('customer fallbacks use TenantContext.dataOwnerIdOrNull', () {
      final src = File(
        'lib/features/customer/presentation/pages/enhanced_customer_page.dart',
      ).readAsStringSync();
      expect(src.contains('TenantContext.dataOwnerIdOrNull'), isTrue);
      // Fallbacks must not target auth uid for owner data.
      expect(
        src.contains(".doc(_auth.currentUser?.uid)"),
        isFalse,
      );
    });
  });

  group('Event cancel refund-first', () {
    test('cubit credits ledger before cancelEventOrder when refunding', () {
      final cubit = File(
        'lib/features/event_order/presentation/cubit/event_order_cubit.dart',
      ).readAsStringSync();
      final refundIdx = cubit.indexOf('addEventAdvanceRefundTransaction');
      final cancelIdx = cubit.indexOf(
        'await _controller.cancelEventOrder(',
      );
      expect(refundIdx, greaterThan(0));
      expect(cancelIdx, greaterThan(refundIdx));
      expect(cubit.contains('Refund-first'), isTrue);
    });
  });
}
