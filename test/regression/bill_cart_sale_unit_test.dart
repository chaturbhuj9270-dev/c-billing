import 'package:c_billing/features/billing/domain/utils/bill_cart_sale_unit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BillCartSaleUnit — Strip ↔ Tablet cart recalc', () {
    const packSale = 100.0;
    const tabletSale = 12.0;
    const n = 10;
    const maxStock = 100.0;

    test(
      'Tablet → Strip uses packSalesPrice and sets qty to one pack '
      '(even when line unitsPerPack was stuck at 1)',
      () {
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

    test('Strip → Tablet restores loose salesPrice and resets to 1 unit', () {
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
      expect(asTablet.quantity, 1);
      expect(asTablet.lineTotal, tabletSale);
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

    test(
      'PLIER: Box→Item shows 1×₹250 not 10×₹250 (no leftover pack base qty)',
      () {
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
          maxStock: maxStock,
        );
        expect(asBox.quantity, packN);
        expect(asBox.lineTotal, boxSale);

        final asItem = BillCartSaleUnit.apply(
          currentBaseQty: asBox.quantity,
          newSellUnit: 'Item',
          baseUnit: 'Item',
          packUnit: 'Box',
          itemUnitsPerPack: asBox.unitsPerPack,
          catalogUnitsPerPack: packN,
          baseSalesPrice: itemSale,
          packSalesPrice: boxSale,
          maxStock: maxStock,
        );
        expect(asItem.sellingPricePerBase, itemSale);
        expect(asItem.quantity, 1);
        expect(asItem.lineTotal, itemSale);
      },
    );

    test('repeated Item↔Box↔Item always totals 1 of the selected unit', () {
      const itemSale = 250.0;
      const boxSale = 2000.0;
      const packN = 10;
      var line = BillCartSaleUnit.apply(
        currentBaseQty: 1,
        newSellUnit: 'Item',
        baseUnit: 'Item',
        packUnit: 'Box',
        itemUnitsPerPack: packN,
        catalogUnitsPerPack: packN,
        baseSalesPrice: itemSale,
        packSalesPrice: boxSale,
        maxStock: maxStock,
      );
      expect(line.lineTotal, itemSale);

      line = BillCartSaleUnit.apply(
        currentBaseQty: line.quantity,
        newSellUnit: 'Box',
        baseUnit: 'Item',
        packUnit: 'Box',
        itemUnitsPerPack: line.unitsPerPack,
        catalogUnitsPerPack: packN,
        baseSalesPrice: itemSale,
        packSalesPrice: boxSale,
        maxStock: maxStock,
      );
      expect(line.lineTotal, boxSale);

      line = BillCartSaleUnit.apply(
        currentBaseQty: line.quantity,
        newSellUnit: 'Item',
        baseUnit: 'Item',
        packUnit: 'Box',
        itemUnitsPerPack: line.unitsPerPack,
        catalogUnitsPerPack: packN,
        baseSalesPrice: itemSale,
        packSalesPrice: boxSale,
        maxStock: maxStock,
      );
      expect(line.quantity, 1);
      expect(line.lineTotal, itemSale);

      line = BillCartSaleUnit.apply(
        currentBaseQty: line.quantity,
        newSellUnit: 'Box',
        baseUnit: 'Item',
        packUnit: 'Box',
        itemUnitsPerPack: line.unitsPerPack,
        catalogUnitsPerPack: packN,
        baseSalesPrice: itemSale,
        packSalesPrice: boxSale,
        maxStock: maxStock,
      );
      expect(line.lineTotal, boxSale);

      line = BillCartSaleUnit.apply(
        currentBaseQty: line.quantity,
        newSellUnit: 'Item',
        baseUnit: 'Item',
        packUnit: 'Box',
        itemUnitsPerPack: line.unitsPerPack,
        catalogUnitsPerPack: packN,
        baseSalesPrice: itemSale,
        packSalesPrice: boxSale,
        maxStock: maxStock,
      );
      expect(line.quantity, 1);
      expect(line.lineTotal, itemSale);
    });
  });
}
