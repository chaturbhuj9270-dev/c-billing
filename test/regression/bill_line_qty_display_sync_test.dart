import 'package:c_billing/core/services/pack_unit_conversion.dart';
import 'package:c_billing/features/billing/domain/entities/bill_item.dart';
import 'package:c_billing/features/billing/presentation/widgets/billing_line_item_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Regression: Box→Item (pack→base) keeps base qty; qty TextField must refresh
/// display from "1" to "10" so the UI does not look like 1×₹250 while totaling ₹2500.
void main() {
  group('bill line qty display sync after sell-unit switch', () {
    BillItem plierLine({
      required String sellUnit,
      required double sellingPricePerBase,
      required double baseQty,
    }) {
      return BillItem.create(
        productId: 'plier',
        productName: 'PLIER',
        sellingPrice: sellingPricePerBase,
        quantity: baseQty,
        unit: 'Item',
        sellUnit: sellUnit,
        unitsPerPack: 10,
      );
    }

    test(
      'Box→Item with unchanged base qty: display becomes 10 and basis flagged',
      () {
        // 1 Box @ pack list ₹2000 → per-base ₹200, base qty 10.
        final asBox = plierLine(
          sellUnit: 'Box',
          sellingPricePerBase: 200,
          baseQty: 10,
        );
        expect(billItemDisplayQtyText(asBox), '1');
        expect(asBox.subtotal, 2000);

        // Keep stock amount; only switch sell unit + loose list price (₹250).
        final asItem = plierLine(
          sellUnit: 'Item',
          sellingPricePerBase: 250,
          baseQty: 10,
        );

        expect(billItemQtyDisplayBasisChanged(asBox, asItem), isTrue);
        expect(asBox.quantity, asItem.quantity);
        expect(billItemDisplayQtyText(asItem), '10');
        expect(asItem.subtotal, 2500);

        // Display conversion matches PackUnitConversion for both units.
        expect(
          PackUnitConversion.baseToDisplayQty(
            baseQty: 10,
            sellUnit: 'Box',
            baseUnit: 'Item',
            packUnit: 'Box',
            unitsPerPack: 10,
          ),
          1,
        );
        expect(
          PackUnitConversion.baseToDisplayQty(
            baseQty: 10,
            sellUnit: 'Item',
            baseUnit: 'Item',
            packUnit: 'Box',
            unitsPerPack: 10,
          ),
          10,
        );
      },
    );

    test('quantity-only change also flags display basis', () {
      final a = plierLine(
        sellUnit: 'Item',
        sellingPricePerBase: 250,
        baseQty: 10,
      );
      final b = plierLine(
        sellUnit: 'Item',
        sellingPricePerBase: 250,
        baseQty: 9,
      );
      expect(billItemQtyDisplayBasisChanged(a, b), isTrue);
      expect(billItemDisplayQtyText(b), '9');
    });

    test('identical sell-unit metadata does not flag display basis', () {
      final a = plierLine(
        sellUnit: 'Item',
        sellingPricePerBase: 250,
        baseQty: 10,
      );
      final b = plierLine(
        sellUnit: 'Item',
        sellingPricePerBase: 999, // price alone must not force qty refresh
        baseQty: 10,
      );
      expect(billItemQtyDisplayBasisChanged(a, b), isFalse);
    });
  });
}
