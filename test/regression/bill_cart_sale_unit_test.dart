import 'package:c_billing/features/billing/domain/utils/bill_cart_sale_unit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BillCartSaleUnit — Strip ↔ Tablet cart recalc', () {
    const packSale = 100.0;
    const tabletSale = 12.0;
    const n = 10;
    const maxStock = 100.0;

    test(
      'Tablet → Strip uses packSalesPrice and bumps qty to one pack '
      '(even when line unitsPerPack was stuck at 1)',
      () {
        // Bug: chips used catalog N=10 but apply used item.unitsPerPack=1,
        // so sellUnit became Strip while price/qty/total stayed tablet.
        final r = BillCartSaleUnit.apply(
          currentBaseQty: 1,
          newSellUnit: 'Strip',
          baseUnit: 'Tablet',
          packUnit: 'Strip',
          itemUnitsPerPack: 1, // stale line metadata
          catalogUnitsPerPack: n,
          baseSalesPrice: tabletSale,
          packSalesPrice: packSale,
          maxStock: maxStock,
        );
        expect(r.sellUnit, 'Strip');
        expect(r.unitsPerPack, n);
        expect(r.sellingPricePerBase, 10); // 100/10
        expect(r.quantity, 10); // one strip in base units
        expect(r.lineTotal, 100);
      },
    );

    test('Strip → Tablet restores loose salesPrice and keeps base qty', () {
      final asStrip = BillCartSaleUnit.apply(
        currentBaseQty: 1,
        newSellUnit: 'Strip',
        baseUnit: 'Tablet',
        packUnit: 'Strip',
        itemUnitsPerPack: n,
        catalogUnitsPerPack: n,
        baseSalesPrice: tabletSale,
        packSalesPrice: packSale,
        maxStock: maxStock,
      );
      final asTablet = BillCartSaleUnit.apply(
        currentBaseQty: asStrip.quantity,
        newSellUnit: 'Tablet',
        baseUnit: 'Tablet',
        packUnit: 'Strip',
        itemUnitsPerPack: asStrip.unitsPerPack,
        catalogUnitsPerPack: n,
        baseSalesPrice: tabletSale,
        packSalesPrice: packSale,
        maxStock: maxStock,
      );
      expect(asTablet.sellUnit, 'Tablet');
      expect(asTablet.sellingPricePerBase, tabletSale);
      expect(asTablet.quantity, 10);
      expect(asTablet.lineTotal, 120);
    });

    test(
      'independent pack vs loose prices: line total changes on unit switch',
      () {
        final tabletLine = BillCartSaleUnit.apply(
          currentBaseQty: 1,
          newSellUnit: 'Tablet',
          baseUnit: 'Tablet',
          packUnit: 'Strip',
          itemUnitsPerPack: n,
          catalogUnitsPerPack: n,
          baseSalesPrice: tabletSale,
          packSalesPrice: packSale,
          maxStock: maxStock,
        );
        final stripLine = BillCartSaleUnit.apply(
          currentBaseQty: tabletLine.quantity,
          newSellUnit: 'Strip',
          baseUnit: 'Tablet',
          packUnit: 'Strip',
          itemUnitsPerPack: tabletLine.unitsPerPack,
          catalogUnitsPerPack: n,
          baseSalesPrice: tabletSale,
          packSalesPrice: packSale,
          maxStock: maxStock,
        );
        expect(tabletLine.lineTotal, 12);
        expect(stripLine.lineTotal, 100);
        expect(stripLine.lineTotal, isNot(tabletLine.lineTotal));
      },
    );

    test('missing catalog pack size still works when item has unitsPerPack', () {
      final r = BillCartSaleUnit.apply(
        currentBaseQty: 1,
        newSellUnit: 'Strip',
        baseUnit: 'Tablet',
        packUnit: 'Strip',
        itemUnitsPerPack: n,
        catalogUnitsPerPack: null,
        baseSalesPrice: tabletSale,
        packSalesPrice: packSale,
        maxStock: maxStock,
      );
      expect(r.lineTotal, 100);
      expect(r.quantity, 10);
    });
  });
}
