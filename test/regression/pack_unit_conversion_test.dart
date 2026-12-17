import 'package:c_billing/core/services/pack_unit_conversion.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PackUnitConversion quantity', () {
    test('toBaseQuantity multiplies packs by unitsPerPack', () {
      expect(PackUnitConversion.toBaseQuantity(2, 10), 20);
      expect(PackUnitConversion.toBaseQuantity(1.5, 10), 15);
      expect(PackUnitConversion.toBaseQuantity(5, 1), 5);
    });

    test('toPackQuantity divides base by unitsPerPack', () {
      expect(PackUnitConversion.toPackQuantity(20, 10), 2);
      expect(PackUnitConversion.toPackQuantity(15, 10), 1.5);
      expect(PackUnitConversion.toPackQuantity(5, 1), 5);
    });

    test('displayToBaseQty and baseToDisplayQty round-trip for pack sell', () {
      const packs = 3.0;
      final base = PackUnitConversion.displayToBaseQty(
        displayQty: packs,
        sellUnit: 'Strip',
        baseUnit: 'Tablet',
        packUnit: 'Strip',
        unitsPerPack: 10,
      );
      expect(base, 30);
      expect(
        PackUnitConversion.baseToDisplayQty(
          baseQty: base,
          sellUnit: 'Strip',
          baseUnit: 'Tablet',
          packUnit: 'Strip',
          unitsPerPack: 10,
        ),
        packs,
      );
    });

    test('base sell unit leaves quantity unchanged', () {
      expect(
        PackUnitConversion.displayToBaseQty(
          displayQty: 7,
          sellUnit: 'Tablet',
          baseUnit: 'Tablet',
          packUnit: 'Strip',
          unitsPerPack: 10,
        ),
        7,
      );
    });
  });

  group('PackUnitConversion price', () {
    test('pack ↔ base purchase price round-trip', () {
      const packPrice = 100.0;
      const n = 10;
      final base = PackUnitConversion.toBaseUnitPrice(packPrice, n);
      expect(base, 10);
      expect(PackUnitConversion.toPackUnitPrice(base, n), packPrice);
    });

    test('sellPricePerBaseUnit uses packSalesPrice / N when selling as pack', () {
      expect(
        PackUnitConversion.sellPricePerBaseUnit(
          baseSalesPrice: 12,
          packSalesPrice: 100,
          sellingAsPack: true,
          unitsPerPack: 10,
        ),
        10,
      );
    });

    test('sellPricePerBaseUnit keeps loose salesPrice when not pack', () {
      expect(
        PackUnitConversion.sellPricePerBaseUnit(
          baseSalesPrice: 12,
          packSalesPrice: 100,
          sellingAsPack: false,
          unitsPerPack: 10,
        ),
        12,
      );
    });

    test('displaySellPrice prefers independent packSalesPrice', () {
      expect(
        PackUnitConversion.displaySellPrice(
          baseSalesPrice: 12,
          packSalesPrice: 95,
          sellingAsPack: true,
          unitsPerPack: 10,
        ),
        95,
      );
      expect(
        PackUnitConversion.displaySellPrice(
          baseSalesPrice: 12,
          packSalesPrice: null,
          sellingAsPack: true,
          unitsPerPack: 10,
        ),
        120,
      );
      expect(
        PackUnitConversion.displaySellPrice(
          baseSalesPrice: 12,
          packSalesPrice: 95,
          sellingAsPack: false,
          unitsPerPack: 10,
        ),
        12,
      );
    });

    test(
      'Strip vs Tablet bill line: packSalesPrice for Strip, loose salesPrice for Tablet '
      '(no double × unitsPerPack)',
      () {
        const packSale = 100.0;
        const tabletSale = 12.0;
        const n = 10;

        final stripPerBase = PackUnitConversion.sellPricePerBaseUnit(
          baseSalesPrice: tabletSale,
          packSalesPrice: packSale,
          sellingAsPack: true,
          unitsPerPack: n,
        );
        expect(stripPerBase, 10);
        // 1 Strip → 10 tablets stock; line total must be ₹100 not ₹1000.
        final stripBaseQty = PackUnitConversion.displayToBaseQty(
          displayQty: 1,
          sellUnit: 'Strip',
          baseUnit: 'Tablet',
          packUnit: 'Strip',
          unitsPerPack: n,
        );
        expect(stripBaseQty, 10);
        expect(stripPerBase * stripBaseQty, 100);

        final tabletPerBase = PackUnitConversion.sellPricePerBaseUnit(
          baseSalesPrice: tabletSale,
          packSalesPrice: packSale,
          sellingAsPack: false,
          unitsPerPack: n,
        );
        expect(tabletPerBase, 12);
        expect(tabletPerBase * 1, 12);

        // Missing packSalesPrice must not use tablet list as if it were pack/N
        // then multiply again for display — fallback is base × N for pack UI only.
        expect(
          PackUnitConversion.displaySellPrice(
            baseSalesPrice: tabletSale,
            packSalesPrice: null,
            sellingAsPack: true,
            unitsPerPack: n,
          ),
          120,
        );
        expect(
          PackUnitConversion.sellPricePerBaseUnit(
            baseSalesPrice: tabletSale,
            packSalesPrice: null,
            sellingAsPack: true,
            unitsPerPack: n,
          ),
          tabletSale,
        );
      },
    );
  });

  group('PackUnitConversion hasPack / selling', () {
    test('hasPack requires packUnit and unitsPerPack > 1', () {
      expect(
        PackUnitConversion.hasPack(packUnit: 'Strip', unitsPerPack: 10),
        isTrue,
      );
      expect(
        PackUnitConversion.hasPack(packUnit: 'Strip', unitsPerPack: 1),
        isFalse,
      );
      expect(
        PackUnitConversion.hasPack(packUnit: null, unitsPerPack: 10),
        isFalse,
      );
    });

    test('isSellingAsPack matches pack unit', () {
      expect(
        PackUnitConversion.isSellingAsPack(
          sellUnit: 'Strip',
          baseUnit: 'Tablet',
          packUnit: 'Strip',
          unitsPerPack: 10,
        ),
        isTrue,
      );
      expect(
        PackUnitConversion.isSellingAsPack(
          sellUnit: 'Tablet',
          baseUnit: 'Tablet',
          packUnit: 'Strip',
          unitsPerPack: 10,
        ),
        isFalse,
      );
    });

    test('suggestedBaseUnitForPack maps Strip to Tablet', () {
      expect(PackUnitConversion.suggestedBaseUnitForPack('Strip'), 'Tablet');
      expect(PackUnitConversion.suggestedBaseUnitForPack('Bag'), 'Kg');
      expect(PackUnitConversion.suggestedBaseUnitForPack('Box'), 'Pcs');
    });
  });
}
