import 'package:c_billing/core/services/pack_unit_conversion.dart';
import 'package:c_billing/features/billing/domain/entities/bill_tax_settings.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_line_total.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PurchaseLineTotal pack purchase (footer bug)', () {
    test('10 Miter × 36 Item × ₹2.78/Item = ₹1000.80 taxable', () {
      final basis = PurchaseLineTotal.resolve(
        enteredQty: 10,
        enteredUnitPrice: 2.78,
        buyAsPack: true,
        packUnit: 'Miter',
        unitsPerPack: 36,
      );
      expect(basis.baseQty, 360);
      expect(basis.exclusiveLineTotal, closeTo(1000.80, 0.001));
      expect(
        PackUnitConversion.packPurchaseTotal(
          packQty: 10,
          unitsPerPack: 36,
          pricePerBaseUnit: 2.78,
        ),
        closeTo(1000.80, 0.001),
      );
    });

    test('footer must NOT be 10 × ₹2.78 when buying packs', () {
      final wrongFooter = 10 * 2.78;
      final invoice = PurchaseLineTotal.invoiceTotal(
        enteredQty: 10,
        enteredUnitPrice: 2.78,
        buyAsPack: true,
        packUnit: 'Miter',
        unitsPerPack: 36,
        cgstPercent: 9,
        sgstPercent: 9,
        isGstApplied: true,
        gstMode: GstMode.excludeGst,
      );
      expect(wrongFooter, closeTo(27.80, 0.001));
      expect(invoice.taxableValue, closeTo(1000.80, 0.01));
      expect(invoice.totalAmount, closeTo(1180.94, 0.02));
      expect(invoice.totalAmount, isNot(closeTo(wrongFooter, 0.01)));
    });

    test('plain unit purchase stays qty × price', () {
      final invoice = PurchaseLineTotal.invoiceTotal(
        enteredQty: 10,
        enteredUnitPrice: 100,
        buyAsPack: false,
        packUnit: null,
        unitsPerPack: 1,
      );
      expect(invoice.totalAmount, 1000);
    });

    test('alternate UOM: entered price is per alternate unit', () {
      // 10 boxes × ₹500/box, 12 items/box → 120 items @ ₹500/12
      final basis = PurchaseLineTotal.resolve(
        enteredQty: 10,
        enteredUnitPrice: 500,
        buyAsPack: false,
        alternatePurchaseUnit: 'Box',
        alternateFactorToStock: 12,
      );
      expect(basis.baseQty, 120);
      expect(basis.baseUnitPrice, closeTo(500 / 12, 0.0001));
      expect(basis.exclusiveLineTotal, closeTo(5000, 0.01));
    });
  });
}
