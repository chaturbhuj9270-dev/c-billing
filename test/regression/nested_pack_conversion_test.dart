import 'package:c_billing/core/services/pack_unit_conversion.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Nested pack effective base', () {
    test('effectiveBase = bottlesPerBox × basePerBottle', () {
      expect(
        PackUnitConversion.effectiveBaseUnitsPerPack(
          innerUnitsPerPack: 12,
          baseQtyPerInner: 1,
        ),
        12,
      );
      expect(
        PackUnitConversion.effectiveBaseUnitsPerPack(
          innerUnitsPerPack: 12,
          baseQtyPerInner: 0.5,
        ),
        6,
      );
      expect(
        PackUnitConversion.effectiveBaseUnitsPerPack(
          innerUnitsPerPack: 12,
          baseQtyPerInner: 500,
        ),
        6000,
      );
    });

    test('10 Box × 12 Bottle × 1 Ltr → 120 base', () {
      final perBox = PackUnitConversion.effectiveBaseUnitsPerPack(
        innerUnitsPerPack: 12,
        baseQtyPerInner: 1,
      );
      expect(PackUnitConversion.toBaseQuantity(10, perBox), 120);
    });

    test('10 Box × 12 × 500ml (base ml) → 60000', () {
      final basePerBottle = PackUnitConversion.baseQtyPerInnerFromSize(
        sizeValue: 500,
        sizeUnit: 'ml',
        stockUnit: 'ml',
      );
      expect(basePerBottle, 500);
      final perBox = PackUnitConversion.effectiveBaseUnitsPerPack(
        innerUnitsPerPack: 12,
        baseQtyPerInner: basePerBottle,
      );
      expect(perBox, 6000);
      expect(PackUnitConversion.toBaseQuantity(10, perBox), 60000);
    });

    test('500 ml bottle with base Ltr → 0.5 per bottle → 6 Ltr/Box', () {
      final basePerBottle = PackUnitConversion.baseQtyPerInnerFromSize(
        sizeValue: 500,
        sizeUnit: 'ml',
        stockUnit: 'Ltr',
      );
      expect(basePerBottle, 0.5);
      final perBox = PackUnitConversion.effectiveBaseUnitsPerPack(
        innerUnitsPerPack: 12,
        baseQtyPerInner: basePerBottle,
      );
      expect(perBox, 6);
      expect(PackUnitConversion.toBaseQuantity(10, perBox), 60);
    });

    test('single-level pack unchanged (10 Strip × 10 Tablet)', () {
      expect(
        PackUnitConversion.hasNestedPack(
          innerUnit: null,
          innerUnitsPerPack: null,
          baseQtyPerInner: null,
        ),
        isFalse,
      );
      expect(
        PackUnitConversion.resolveUnitsPerPack(unitsPerPack: 10),
        10,
      );
      expect(PackUnitConversion.toBaseQuantity(10, 10), 100);
      expect(
        PackUnitConversion.hasPack(packUnit: 'Strip', unitsPerPack: 10),
        isTrue,
      );
    });
  });

  group('Nested mid-unit sell (Bottle)', () {
    test('Bottle sell uses mid factor to base', () {
      expect(
        PackUnitConversion.displayToBaseQty(
          displayQty: 3,
          sellUnit: 'Bottle',
          baseUnit: 'Ltr',
          packUnit: 'Box',
          unitsPerPack: 12,
          innerUnit: 'Bottle',
          baseQtyPerInner: 1,
        ),
        3,
      );
      expect(
        PackUnitConversion.displayToBaseQty(
          displayQty: 2,
          sellUnit: 'Bottle',
          baseUnit: 'Ltr',
          packUnit: 'Box',
          unitsPerPack: 6,
          innerUnit: 'Bottle',
          baseQtyPerInner: 0.5,
        ),
        1,
      );
    });

    test('Box sell still uses effective unitsPerPack', () {
      expect(
        PackUnitConversion.displayToBaseQty(
          displayQty: 2,
          sellUnit: 'Box',
          baseUnit: 'Ltr',
          packUnit: 'Box',
          unitsPerPack: 12,
          innerUnit: 'Bottle',
          baseQtyPerInner: 1,
        ),
        24,
      );
    });

    test('isSellingAsPack is false for Bottle mid unit', () {
      expect(
        PackUnitConversion.isSellingAsPack(
          sellUnit: 'Bottle',
          baseUnit: 'Ltr',
          packUnit: 'Box',
          unitsPerPack: 12,
          innerUnit: 'Bottle',
        ),
        isFalse,
      );
      expect(
        PackUnitConversion.isSellingAsInner(
          sellUnit: 'Bottle',
          baseUnit: 'Ltr',
          innerUnit: 'Bottle',
          baseQtyPerInner: 1,
        ),
        isTrue,
      );
    });
  });
}
