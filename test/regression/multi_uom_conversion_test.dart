import 'package:c_billing/core/services/pack_unit_conversion.dart';
import 'package:c_billing/core/services/unit_catalog_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ProductUomConversion JSON', () {
    test('encode / decode round-trip keeps decimal factor', () {
      final rows = [
        const ProductUomConversion(
          unit: 'Kg',
          factorToStock: 8.5,
          purchasePrice: 400,
          salesPrice: 450,
        ),
      ];
      final json = ProductUomConversion.encode(rows);
      expect(json, isNotNull);
      final decoded = ProductUomConversion.decode(json);
      expect(decoded, hasLength(1));
      expect(decoded.first.unit, 'Kg');
      expect(decoded.first.factorToStock, 8.5);
      expect(decoded.first.purchasePrice, 400);
      expect(decoded.first.salesPrice, 450);
    });

    test('decode empty / invalid returns empty list', () {
      expect(ProductUomConversion.decode(null), isEmpty);
      expect(ProductUomConversion.decode(''), isEmpty);
      expect(ProductUomConversion.decode('not-json'), isEmpty);
    });
  });

  group('PackUnitConversion multi-UOM factor', () {
    test('identical stock and transaction unit → factor 1', () {
      expect(
        PackUnitConversion.factorToStock(
          transactionUnit: 'Meter',
          stockUnit: 'Meter',
        ),
        1,
      );
    });

    test('pack uses unitsPerPack', () {
      expect(
        PackUnitConversion.factorToStock(
          transactionUnit: 'Strip',
          stockUnit: 'Tablet',
          packUnit: 'Strip',
          unitsPerPack: 10,
        ),
        10,
      );
    });

    test('conversion table supports kg → meter (decimal)', () {
      const conversions = [
        ProductUomConversion(unit: 'Kg', factorToStock: 8.5),
      ];
      expect(
        PackUnitConversion.factorToStock(
          transactionUnit: 'Kg',
          stockUnit: 'Meter',
          conversions: conversions,
        ),
        8.5,
      );
      expect(
        PackUnitConversion.toStockQuantity(
          transactionQty: 2,
          transactionUnit: 'Kg',
          stockUnit: 'Meter',
          conversions: conversions,
        ),
        17,
      );
      expect(
        PackUnitConversion.toStockUnitPrice(
          pricePerTransactionUnit: 170,
          transactionUnit: 'Kg',
          stockUnit: 'Meter',
          conversions: conversions,
        ),
        20,
      );
    });

    test('kg ↔ gm subunits still work without conversion table', () {
      expect(
        PackUnitConversion.factorToStock(
          transactionUnit: 'gm',
          stockUnit: 'Kg',
        ),
        0.001,
      );
      expect(
        PackUnitConversion.factorToStock(
          transactionUnit: 'Kg',
          stockUnit: 'gm',
        ),
        1000,
      );
    });
  });

  group('default purchase / sales unit resolution', () {
    test('prefers explicit default over pack', () {
      expect(
        PackUnitConversion.resolveDefaultSalesUnit(
          defaultSalesUnit: 'Strip',
          stockUnit: 'Meter',
        ),
        'Strip',
      );
      expect(
        PackUnitConversion.resolveDefaultPurchaseUnit(
          defaultPurchaseUnit: 'Kg',
          stockUnit: 'Meter',
          packUnit: 'Strip',
          unitsPerPack: 10,
        ),
        'Kg',
      );
    });

    test('a sale starts on the child unit, a purchase on the pack', () {
      expect(
        PackUnitConversion.resolveDefaultSalesUnit(
          stockUnit: 'Tablet',
          packUnit: 'Strip',
          unitsPerPack: 10,
          stockUnitPrice: 2,
          packSalesPrice: 18,
        ),
        'Tablet',
      );
      // Only the strip has a price: a tablet is not offered at zero.
      expect(
        PackUnitConversion.resolveDefaultSalesUnit(
          stockUnit: 'Tablet',
          packUnit: 'Strip',
          unitsPerPack: 10,
          stockUnitPrice: 0,
          packSalesPrice: 18,
        ),
        'Strip',
      );
      expect(
        PackUnitConversion.resolveDefaultPurchaseUnit(
          stockUnit: 'Tablet',
          packUnit: 'Strip',
          unitsPerPack: 10,
        ),
        'Strip',
      );
    });

    test('falls back to stock when no pack or default', () {
      expect(
        PackUnitConversion.resolveDefaultPurchaseUnit(
          stockUnit: 'Pcs',
        ),
        'Pcs',
      );
    });
  });

  group('UnitDefinition', () {
    test('fromJson defaults', () {
      final u = UnitDefinition.fromJson({
        'id': 'u1',
        'name': 'Carton',
        'isPackContainer': true,
      });
      expect(u.isActive, isTrue);
      expect(u.isPackContainer, isTrue);
      expect(u.isBuiltIn, isFalse);
      expect(u.defaultSubUnit, isNull);
    });

    test('fromJson keeps defaultSubUnit for master units', () {
      final u = UnitDefinition.fromJson({
        'id': 'u2',
        'name': 'Carton',
        'isPackContainer': true,
        'defaultSubUnit': 'Bottle',
      });
      expect(u.defaultSubUnit, 'Bottle');
      expect(u.toJson()['defaultSubUnit'], 'Bottle');
    });

    test('old docs without defaultSubUnit still parse', () {
      final u = UnitDefinition.fromJson({
        'id': 'builtin_strip',
        'name': 'Strip',
        'isPackContainer': true,
        'isBuiltIn': true,
      });
      expect(u.defaultSubUnit, isNull);
      expect(u.toJson().containsKey('defaultSubUnit'), isFalse);
    });
  });

  group('suggestedBaseUnitForPack', () {
    test('built-in fallbacks still work without catalog subunit', () {
      expect(PackUnitConversion.suggestedBaseUnitForPack('Strip'), 'Tablet');
      expect(PackUnitConversion.suggestedBaseUnitForPack('Bag'), 'Kg');
      expect(PackUnitConversion.suggestedBaseUnitForPack('Box'), 'Pcs');
    });
  });

  group('UnitCatalogService add result codes', () {
    test('result constants are stable for UI mapping', () {
      expect(UnitCatalogService.addResultOk, 'ok');
      expect(UnitCatalogService.addResultExists, 'exists');
      expect(UnitCatalogService.addResultSubunitRequired, 'subunit_required');
      expect(UnitCatalogService.addResultSubunitSame, 'subunit_same');
    });
  });
}
