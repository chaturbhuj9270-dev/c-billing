import 'package:c_billing/core/utils/money_format.dart';
import 'package:c_billing/features/billing/domain/entities/bill_tax_settings.dart';
import 'package:c_billing/features/inventory_management/domain/utils/pack_purchase_pricing.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_line_total.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MoneyFormat', () {
    test('amount always uses exactly 2 decimal places', () {
      expect(MoneyFormat.amount(null), '0.00');
      expect(MoneyFormat.amount(70), '70.00');
      expect(MoneyFormat.amount(70.0), '70.00');
      expect(MoneyFormat.amount(5.833333), '5.83');
      expect(MoneyFormat.amount(0), '0.00');
      expect(MoneyFormat.amount(-1.5), '-1.50');
    });

    test('rupee prefixes amount', () {
      expect(MoneyFormat.rupee(null), '₹0.00');
      expect(MoneyFormat.rupee(70), '₹70.00');
      expect(MoneyFormat.rupee(5.833333), '₹5.83');
    });
  });

  group('formatBasePurchasePrice display vs pack invoice path', () {
    test('display is 2dp but 10×12×(70/12) invoice total stays ₹700', () {
      const packQty = 10.0;
      const packPrice = 70.0;
      const unitsPerPack = 12;

      final base = PackPurchasePricing.basePurchaseFromPack(
        packPurchasePrice: packPrice,
        unitsPerPack: unitsPerPack,
      );
      final formatted = PackPurchasePricing.formatBasePurchasePrice(base);
      expect(formatted, MoneyFormat.amount(base));
      expect(formatted, '5.83');

      // Truncating the displayed base must NOT be used for invoice math.
      final truncated = double.parse(formatted);
      expect(packQty * unitsPerPack * truncated, closeTo(699.60, 0.001));

      final invoice = PurchaseLineTotal.invoiceTotal(
        enteredQty: packQty,
        enteredUnitPrice: base,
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
  });
}
