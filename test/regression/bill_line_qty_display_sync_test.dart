import 'package:c_billing/core/services/pack_unit_conversion.dart';
import 'package:c_billing/features/billing/domain/entities/bill_item.dart';
import 'package:c_billing/features/billing/domain/utils/bill_cart_sale_unit.dart';
import 'package:c_billing/features/billing/presentation/widgets/billing_line_item_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Qty TextField must refresh when sellUnit / qty basis changes after chip taps.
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

    test('Box→Item via BillCartSaleUnit: display 1 and total ₹250', () {
      const itemSale = 250.0;
      const boxSale = 2000.0;
      const packN = 10;

      final asBox = BillCartSaleUnit.apply(
        currentBaseQty: 1,
        newSellUnit: 'Box',
        baseUnit: 'Item',
        packUnit: 'Box',
        itemUnitsPerPack: packN,
        catalogUnitsPerPack: packN,
        baseSalesPrice: itemSale,
        packSalesPrice: boxSale,
        maxStock: 100,
      );
      final boxItem = plierLine(
        sellUnit: asBox.sellUnit,
        sellingPricePerBase: asBox.sellingPricePerBase,
        baseQty: asBox.quantity,
      );
      expect(billItemDisplayQtyText(boxItem), '1');
      expect(boxItem.subtotal, boxSale);

      final asItem = BillCartSaleUnit.apply(
        currentBaseQty: asBox.quantity,
        newSellUnit: 'Item',
        baseUnit: 'Item',
        packUnit: 'Box',
        itemUnitsPerPack: asBox.unitsPerPack,
        catalogUnitsPerPack: packN,
        baseSalesPrice: itemSale,
        packSalesPrice: boxSale,
        maxStock: 100,
      );
      final itemLine = plierLine(
        sellUnit: asItem.sellUnit,
        sellingPricePerBase: asItem.sellingPricePerBase,
        baseQty: asItem.quantity,
      );

      expect(billItemQtyDisplayBasisChanged(boxItem, itemLine), isTrue);
      expect(billItemDisplayQtyText(itemLine), '1');
      expect(itemLine.subtotal, itemSale);
    });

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

    test('display conversion for Box vs Item', () {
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
          baseQty: 1,
          sellUnit: 'Item',
          baseUnit: 'Item',
          packUnit: 'Box',
          unitsPerPack: 10,
        ),
        1,
      );
    });
  });
}
