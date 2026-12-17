import 'package:c_billing/core/services/gst_mode_resolver.dart';
import 'package:c_billing/features/billing/domain/entities/bill_tax_settings.dart';
import 'package:c_billing/features/event_order/domain/entities/order_item.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_tax_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Purchase GST inclusive vs exclusive', () {
    test('Excluding GST: total = purchasePrice * qty + GST', () {
      final tax = PurchaseTaxCalculator.calculate(
        quantity: 2,
        purchasePrice: 100,
        cgstPercent: 9,
        sgstPercent: 9,
        isGstApplied: true,
        gstMode: GstMode.excludeGst,
      );

      expect(tax.isGstApplied, isTrue);
      expect(tax.isTaxInclusive, isFalse);
      expect(tax.taxableValue, closeTo(200.0, 0.01));
      expect(tax.cgstAmount, closeTo(18.0, 0.01));
      expect(tax.sgstAmount, closeTo(18.0, 0.01));
      expect(tax.totalTaxAmount, closeTo(36.0, 0.01));
      expect(tax.totalAmount, closeTo(236.0, 0.01));
    });

    test('Including GST: total = purchasePrice * qty, GST extracted for ITC', () {
      final tax = PurchaseTaxCalculator.calculate(
        quantity: 2,
        purchasePrice: 118,
        cgstPercent: 9,
        sgstPercent: 9,
        isGstApplied: true,
        gstMode: GstMode.includeGst,
      );

      expect(tax.isGstApplied, isTrue);
      expect(tax.isTaxInclusive, isTrue);
      expect(tax.totalAmount, closeTo(236.0, 0.01));
      expect(tax.taxableValue, closeTo(200.0, 0.01));
      expect(tax.cgstAmount, closeTo(18.0, 0.01));
      expect(tax.sgstAmount, closeTo(18.0, 0.01));
      expect(tax.totalTaxAmount, closeTo(36.0, 0.01));
    });

    test('Interstate inclusive GST extracts IGST cleanly', () {
      final tax = PurchaseTaxCalculator.calculate(
        quantity: 1,
        purchasePrice: 118,
        cgstPercent: 9,
        sgstPercent: 9,
        isInterstate: true,
        isGstApplied: true,
        gstMode: GstMode.includeGst,
      );

      expect(tax.isInterstate, isTrue);
      expect(tax.cgstAmount, 0);
      expect(tax.sgstAmount, 0);
      expect(tax.igstAmount, closeTo(18.0, 0.01));
      expect(tax.taxableValue, closeTo(100.0, 0.01));
      expect(tax.totalAmount, closeTo(118.0, 0.01));
    });
  });

  group('Sale GST inclusive vs exclusive', () {
    test('Excluding GST adds tax on top of sale price', () {
      final breakdown = BillTaxSettings.fromItemTaxes(
        items: const [(subtotal: 100.0, cgstPercent: 9.0, sgstPercent: 9.0)],
        discountAmount: 0,
        gstMode: GstMode.excludeGst,
      );

      expect(breakdown.isInclusive, isFalse);
      expect(breakdown.taxableValue, closeTo(100.0, 0.01));
      expect(breakdown.totalTaxAmount, closeTo(18.0, 0.01));
      expect(breakdown.grandTotal(), closeTo(118.0, 0.01));
    });

    test('Including GST keeps total equal to sale price and extracts tax', () {
      final breakdown = BillTaxSettings.fromItemTaxes(
        items: const [(subtotal: 118.0, cgstPercent: 9.0, sgstPercent: 9.0)],
        discountAmount: 0,
        gstMode: GstMode.includeGst,
      );

      expect(breakdown.isInclusive, isTrue);
      expect(breakdown.taxableValue, closeTo(100.0, 0.01));
      expect(breakdown.totalTaxAmount, closeTo(18.0, 0.01));
      expect(breakdown.grandTotal(), closeTo(118.0, 0.01));
    });
  });

  group('OrderItem sale GST parity (₹250 @ 18%)', () {
    test('excludeGst adds tax → total ≈ 295', () {
      final item = OrderItem.fromProductData(
        id: '1',
        productId: 'p1',
        productName: 'PLIER',
        quantity: 1,
        rate: 250,
        cgstPercent: 9,
        sgstPercent: 9,
        gstMode: GstMode.excludeGst,
      );
      expect(item.isTaxInclusive, isFalse);
      expect(item.taxAmount, closeTo(45.0, 0.01));
      expect(item.cgstAmount + item.sgstAmount, closeTo(45.0, 0.01));
      expect(item.total, closeTo(295.0, 0.01));
    });

    test('includeGst extracts tax → total ≈ 250', () {
      final item = OrderItem.fromProductData(
        id: '1',
        productId: 'p1',
        productName: 'PLIER',
        quantity: 1,
        rate: 250,
        cgstPercent: 9,
        sgstPercent: 9,
        gstMode: GstMode.includeGst,
      );
      expect(item.isTaxInclusive, isTrue);
      expect(item.total, closeTo(250.0, 0.01));
      expect(item.taxAmount, closeTo(250.0 - (250.0 / 1.18), 0.01));
      expect(item.cgstAmount, closeTo(item.taxAmount / 2, 0.01));
      expect(item.sgstAmount, closeTo(item.taxAmount / 2, 0.01));
    });

    test('noGst zeroes tax; JSON round-trip keeps isTaxInclusive', () {
      final none = OrderItem.fromProductData(
        id: '1',
        productId: 'p1',
        productName: 'PLIER',
        quantity: 1,
        rate: 250,
        cgstPercent: 9,
        sgstPercent: 9,
        gstMode: GstMode.noGst,
      );
      expect(none.taxAmount, 0);
      expect(none.total, closeTo(250.0, 0.01));

      final inclusive = OrderItem.fromProductData(
        id: '2',
        productId: 'p1',
        productName: 'PLIER',
        quantity: 1,
        rate: 250,
        cgstPercent: 9,
        sgstPercent: 9,
        gstMode: GstMode.includeGst,
      );
      final restored = OrderItem.fromJson(inclusive.toJson());
      expect(restored.isTaxInclusive, isTrue);
      expect(restored.total, closeTo(250.0, 0.01));
      expect(restored.cgstAmount, closeTo(inclusive.cgstAmount, 0.01));
    });
  });

  group('GstModeResolver precedence & COGS', () {
    test('Product override beats shop default; null inherits shop default', () {
      expect(
        GstModeResolver.resolvePurchaseMode(
          productInclusive: null,
          shopDefaultInclusive: false,
        ),
        GstMode.excludeGst,
      );
      expect(
        GstModeResolver.resolvePurchaseMode(
          productInclusive: null,
          shopDefaultInclusive: true,
        ),
        GstMode.includeGst,
      );
      expect(
        GstModeResolver.resolvePurchaseMode(
          productInclusive: true,
          shopDefaultInclusive: false,
        ),
        GstMode.includeGst,
      );
      expect(
        GstModeResolver.resolveSaleMode(
          productInclusive: false,
          shopDefaultInclusive: true,
        ),
        GstMode.excludeGst,
      );
    });

    test('Inclusive purchase COGS uses exclusive base for ITC or gross when disabled', () {
      final tax = PurchaseTaxCalculator.calculate(
        quantity: 2,
        purchasePrice: 118,
        cgstPercent: 9,
        sgstPercent: 9,
        isGstApplied: true,
        gstMode: GstMode.includeGst,
      );

      final itcCost = GstModeResolver.resolvePurchaseBatchUnitCost(
        enteredUnitPrice: 118,
        quantity: 2,
        tax: tax,
        useExclusiveCogsForInclusive: true,
      );
      expect(itcCost, closeTo(100.0, 0.01));

      final grossCost = GstModeResolver.resolvePurchaseBatchUnitCost(
        enteredUnitPrice: 118,
        quantity: 2,
        tax: tax,
        useExclusiveCogsForInclusive: false,
      );
      expect(grossCost, closeTo(118.0, 0.01));
    });

    test('Exclusive or untaxed purchase COGS always equals entered unit price', () {
      final tax = PurchaseTaxCalculator.calculate(
        quantity: 2,
        purchasePrice: 100,
        cgstPercent: 9,
        sgstPercent: 9,
        isGstApplied: true,
        gstMode: GstMode.excludeGst,
      );

      expect(
        GstModeResolver.resolvePurchaseBatchUnitCost(
          enteredUnitPrice: 100,
          quantity: 2,
          tax: tax,
          useExclusiveCogsForInclusive: true,
        ),
        closeTo(100.0, 0.01),
      );
    });
  });
}
