import 'package:c_billing/core/services/gst_settings_service.dart';
import 'package:c_billing/core/services/inventory_integration_service.dart';
import 'package:c_billing/features/billing/domain/entities/bill_item.dart';
import 'package:c_billing/features/billing/domain/entities/bill_tax_settings.dart';
import 'package:c_billing/features/event_order/domain/entities/order_item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GST auto-apply defaults', () {
    test('autoApplyGst is on by default', () {
      expect(GstSettingsService.instance.autoApplyGst, isTrue);
      expect(GstSettingsService.instance.defaultCgstPercent, 9);
      expect(GstSettingsService.instance.defaultSgstPercent, 9);
    });
  });

  group('GST product stamp from purchase', () {
    test('stamps only when product rates are both zero and purchase has GST', () {
      expect(
        InventoryIntegrationService.shouldStampProductGst(
          productCgstPercent: 0,
          productSgstPercent: 0,
          isGstApplied: true,
          cgstPercent: 9,
          sgstPercent: 9,
        ),
        isTrue,
      );
    });

    test('never overwrites an existing product GST rate', () {
      expect(
        InventoryIntegrationService.shouldStampProductGst(
          productCgstPercent: 6,
          productSgstPercent: 6,
          isGstApplied: true,
          cgstPercent: 9,
          sgstPercent: 9,
        ),
        isFalse,
      );
    });

    test('does not stamp when purchase GST is off or rates are zero', () {
      expect(
        InventoryIntegrationService.shouldStampProductGst(
          productCgstPercent: 0,
          productSgstPercent: 0,
          isGstApplied: false,
          cgstPercent: 9,
          sgstPercent: 9,
        ),
        isFalse,
      );
      expect(
        InventoryIntegrationService.shouldStampProductGst(
          productCgstPercent: 0,
          productSgstPercent: 0,
          isGstApplied: true,
          cgstPercent: 0,
          sgstPercent: 0,
        ),
        isFalse,
      );
    });
  });

  group('Sale line gstApplied', () {
    test('old JSON without gstApplied defaults to applied', () {
      final item = BillItem.fromJson({
        'id': '1',
        'billId': 'b1',
        'productId': 'p1',
        'productName': 'Fan',
        'sellingPrice': 100,
        'quantity': 1,
        'subtotal': 100,
        'cgstPercent': 9,
        'sgstPercent': 9,
      });
      expect(item.gstApplied, isTrue);
      expect(item.effectiveCgstPercent, 9);
    });

    test('BillItem.create rebuild must pass gstApplied or it resets to true', () {
      final off = BillItem.create(
        productId: 'p1',
        productName: 'Fan',
        sellingPrice: 100,
        quantity: 1,
        cgstPercent: 9,
        sgstPercent: 9,
        gstApplied: false,
      );
      // Mimics _saveBill processableItems without gstApplied (the bug).
      final dropped = BillItem.create(
        productId: off.productId,
        productName: off.productName,
        sellingPrice: off.sellingPrice,
        quantity: off.quantity,
        cgstPercent: off.cgstPercent,
        sgstPercent: off.sgstPercent,
        hsnCode: off.hsnCode,
      );
      expect(dropped.gstApplied, isTrue);

      final kept = BillItem.create(
        productId: off.productId,
        productName: off.productName,
        sellingPrice: off.sellingPrice,
        quantity: off.quantity,
        cgstPercent: off.cgstPercent,
        sgstPercent: off.sgstPercent,
        gstApplied: off.gstApplied,
        hsnCode: off.hsnCode,
      );
      expect(kept.gstApplied, isFalse);
      expect(kept.effectiveCgstPercent, 0);
    });

    test('gstApplied false zeroes effective rates and line tax', () {
      final on = BillItem.create(
        productId: 'p1',
        productName: 'Fan',
        sellingPrice: 100,
        quantity: 1,
        cgstPercent: 9,
        sgstPercent: 9,
      );
      final off = on.copyWith(gstApplied: false);
      expect(off.gstApplied, isFalse);
      expect(off.effectiveCgstPercent, 0);
      expect(off.effectiveSgstPercent, 0);
      expect(off.totalGstAmount, 0);

      final breakdown = BillTaxSettings.fromItemTaxes(
        items: [
          (
            subtotal: off.subtotal,
            cgstPercent: off.effectiveCgstPercent,
            sgstPercent: off.effectiveSgstPercent,
          ),
        ],
        discountAmount: 0,
        gstMode: GstMode.excludeGst,
      );
      expect(breakdown.totalTaxAmount, 0);
      expect(breakdown.grandTotal(), closeTo(100, 0.01));
    });

    test('mixed bill: disabled line is untaxed, other line keeps GST', () {
      final taxed = BillItem.create(
        productId: 'a',
        productName: 'A',
        sellingPrice: 100,
        quantity: 1,
        cgstPercent: 9,
        sgstPercent: 9,
      );
      final untaxed = BillItem.create(
        productId: 'b',
        productName: 'B',
        sellingPrice: 100,
        quantity: 1,
        cgstPercent: 9,
        sgstPercent: 9,
        gstApplied: false,
      );
      final breakdown = BillTaxSettings.fromItemTaxes(
        items: [
          (
            subtotal: taxed.subtotal,
            cgstPercent: taxed.effectiveCgstPercent,
            sgstPercent: taxed.effectiveSgstPercent,
          ),
          (
            subtotal: untaxed.subtotal,
            cgstPercent: untaxed.effectiveCgstPercent,
            sgstPercent: untaxed.effectiveSgstPercent,
          ),
        ],
        discountAmount: 0,
        gstMode: GstMode.excludeGst,
      );
      expect(breakdown.totalTaxAmount, closeTo(18, 0.01));
      expect(breakdown.grandTotal(), closeTo(218, 0.01));
    });
  });

  group('OrderItem gstApplied', () {
    test('disabling GST zeroes tax while keeping stored rates', () {
      final item = OrderItem.fromProductData(
        id: '1',
        productId: 'p1',
        productName: 'Chair',
        quantity: 2,
        rate: 100,
        cgstPercent: 9,
        sgstPercent: 9,
      );
      expect(item.taxAmount, closeTo(36, 0.01));
      expect(item.total, closeTo(236, 0.01));

      final off = item.copyWith(gstApplied: false);
      expect(off.cgstPercent, 9);
      expect(off.sgstPercent, 9);
      expect(off.taxAmount, 0);
      expect(off.total, closeTo(200, 0.01));
    });

    test('fromJson without gstApplied keeps tax from rates', () {
      final item = OrderItem.fromJson({
        'id': '1',
        'productId': 'p1',
        'productName': 'Chair',
        'quantity': 1,
        'rate': 100,
        'cgstPercent': 9,
        'sgstPercent': 9,
      });
      expect(item.gstApplied, isTrue);
      expect(item.taxAmount, closeTo(18, 0.01));
    });
  });
}
