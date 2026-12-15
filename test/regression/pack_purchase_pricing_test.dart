import 'package:c_billing/features/billing/domain/entities/bill_tax_settings.dart';
import 'package:c_billing/features/inventory_management/domain/utils/pack_purchase_pricing.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_line_total.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PackPurchasePricing base from pack', () {
    test('box ₹1000 ÷ 10 items = ₹100 per item', () {
      expect(
        PackPurchasePricing.basePurchaseFromPack(
          packPurchasePrice: 1000,
          unitsPerPack: 10,
        ),
        100,
      );
    });

    test('50kg sugar bag ₹5000 ÷ 50 = ₹100 per kg', () {
      expect(
        PackPurchasePricing.basePurchaseFromPack(
          packPurchasePrice: 5000,
          unitsPerPack: 50,
        ),
        100,
      );
    });

    test('matches PackUnitConversion / PurchaseLineTotal stock cost path', () {
      const packPrice = 1000.0;
      const n = 10;
      final base = PackPurchasePricing.basePurchaseFromPack(
        packPurchasePrice: packPrice,
        unitsPerPack: n,
      );
      final basis = PurchaseLineTotal.resolve(
        enteredQty: 2,
        enteredUnitPrice: base,
        buyAsPack: true,
        packUnit: 'Box',
        unitsPerPack: n,
      );
      expect(basis.baseQty, 20);
      expect(basis.baseUnitPrice, 100);
      expect(basis.exclusiveLineTotal, 2000);
    });
  });

  group('PackPurchasePricing GST default for pack buy', () {
    test('default is includeGst (Exclude GST toggle OFF)', () {
      expect(
        PackPurchasePricing.defaultGstModeForPackBuy(),
        GstMode.includeGst,
      );
      expect(
        PackPurchasePricing.excludeToggleFromGstMode(GstMode.includeGst),
        isFalse,
      );
    });

    test('Exclude GST ON maps to excludeGst; OFF maps to includeGst', () {
      expect(
        PackPurchasePricing.gstModeFromExcludeToggle(true),
        GstMode.excludeGst,
      );
      expect(
        PackPurchasePricing.gstModeFromExcludeToggle(false),
        GstMode.includeGst,
      );
    });

    test('inclusive pack price stays consistent with PurchaseLineTotal', () {
      // 1 box × 10 × ₹100/item inclusive @ 18% → total = 1000, taxable extracted.
      final invoice = PurchaseLineTotal.invoiceTotal(
        enteredQty: 1,
        enteredUnitPrice: 100,
        buyAsPack: true,
        packUnit: 'Box',
        unitsPerPack: 10,
        cgstPercent: 9,
        sgstPercent: 9,
        isGstApplied: true,
        gstMode: PackPurchasePricing.defaultGstModeForPackBuy(),
      );
      expect(invoice.totalAmount, closeTo(1000, 0.02));
      expect(invoice.taxableValue, lessThan(1000));
      expect(invoice.isTaxInclusive, isTrue);
    });

    test('exclude toggle ON adds GST on top (existing exclusive math)', () {
      final invoice = PurchaseLineTotal.invoiceTotal(
        enteredQty: 1,
        enteredUnitPrice: 100,
        buyAsPack: true,
        packUnit: 'Box',
        unitsPerPack: 10,
        cgstPercent: 9,
        sgstPercent: 9,
        isGstApplied: true,
        gstMode: PackPurchasePricing.gstModeFromExcludeToggle(true),
      );
      expect(invoice.taxableValue, closeTo(1000, 0.01));
      expect(invoice.totalAmount, closeTo(1180, 0.02));
      expect(invoice.isTaxInclusive, isFalse);
    });
  });

  group('PackPurchasePricing sale fields', () {
    test('pack buy leaves sale prices empty; base-unit buy does not', () {
      expect(
        PackPurchasePricing.shouldLeaveSalePricesEmpty(buyAsPack: true),
        isTrue,
      );
      expect(
        PackPurchasePricing.shouldLeaveSalePricesEmpty(buyAsPack: false),
        isFalse,
      );
    });
  });

  group('Pack buy invoice total must not lose paise to 2dp base rounding', () {
    test('10 Box × ₹70 with 12 Ltr/Box = ₹700 (not ₹699.60)', () {
      // Old bug: 70/12 → toStringAsFixed(2) = 5.83; 10×12×5.83 = 699.60
      const packQty = 10.0;
      const packPrice = 70.0;
      const unitsPerPack = 12;
      final roundedBase = double.parse(
        PackPurchasePricing.basePurchaseFromPack(
          packPurchasePrice: packPrice,
          unitsPerPack: unitsPerPack,
        ).toStringAsFixed(2),
      );
      expect(packQty * unitsPerPack * roundedBase, closeTo(699.60, 0.001));

      final invoice = PurchaseLineTotal.invoiceTotal(
        enteredQty: packQty,
        enteredUnitPrice: PackPurchasePricing.basePurchaseFromPack(
          packPurchasePrice: packPrice,
          unitsPerPack: unitsPerPack,
        ),
        buyAsPack: true,
        packUnit: 'Box',
        unitsPerPack: unitsPerPack,
        packPurchasePrice: packPrice,
        isGstApplied: true,
        gstMode: GstMode.includeGst,
        cgstPercent: 9,
        sgstPercent: 9,
      );
      expect(invoice.totalAmount, closeTo(700, 0.01));
      expect(
        PackPurchasePricing.packInvoiceLineTotal(
          packQty: packQty,
          packPurchasePrice: packPrice,
        ),
        700,
      );
    });

    test('formatBasePurchasePrice displays 2dp; invoice uses pack price path', () {
      final base = PackPurchasePricing.basePurchaseFromPack(
        packPurchasePrice: 70,
        unitsPerPack: 12,
      );
      final formatted = PackPurchasePricing.formatBasePurchasePrice(base);
      expect(formatted, '5.83');
      // Display truncation must not drive the invoice: pack × ₹/pack = ₹700.
      expect(
        PackPurchasePricing.packInvoiceLineTotal(
          packQty: 10,
          packPurchasePrice: 70,
        ),
        700,
      );
      expect(10 * 12 * double.parse(formatted), closeTo(699.60, 0.001));
    });
  });
}
