import 'package:c_billing/core/services/unit_catalog_service.dart';
import 'package:c_billing/features/inventory_management/domain/utils/pack_purchase_pricing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Strip >> Tablet pack flow', () {
    test('stale catalog Strip (isPackContainer false) is repaired', () {
      const stale = UnitDefinition(
        id: 'builtin_strip',
        name: 'Strip',
        isActive: true,
        isPackContainer: false,
        isBuiltIn: true,
      );
      final repaired = UnitCatalogService.repairBuiltInPackDefinitions([stale]);
      expect(repaired, hasLength(1));
      expect(repaired.first.isPackContainer, isTrue);
      expect(repaired.first.defaultSubUnit, 'Tablet');
    });

    test('built-in pack name helper recognizes Strip', () {
      expect(UnitCatalogService.isBuiltInPackName('Strip'), isTrue);
      expect(UnitCatalogService.isBuiltInPackName('strip'), isTrue);
      expect(UnitCatalogService.isBuiltInPackName('Tablet'), isFalse);
      expect(UnitCatalogService.isBuiltInPackName('Item'), isFalse);
    });

    test('₹/Strip ÷ tablets-per-strip → ₹/Tablet', () {
      final tablet = PackPurchasePricing.basePurchaseFromPack(
        packPurchasePrice: 12,
        unitsPerPack: 10,
      );
      expect(tablet, closeTo(1.2, 1e-9));
      expect(
        PackPurchasePricing.formatBasePurchasePrice(tablet),
        '1.20',
      );
    });

    test('product.unit=Strip without packUnit opens pack buy selection', () {
      final sel = PackPurchasePricing.resolvePackBuySelection(
        stockUnit: 'Strip',
        packUnit: null,
        unitsPerPack: 1,
        preferredPurchaseUnit: 'Strip',
        packUnitAvailable: true,
        isPackContainer: UnitCatalogService.isBuiltInPackName,
        suggestedBaseUnit: (p) =>
            p?.toLowerCase() == 'strip' ? 'Tablet' : null,
        fallbackStockUnit: 'Item',
      );
      expect(sel, isNotNull);
      expect(sel!.purchasePackUnit, 'Strip');
      expect(sel.stockUnit, 'Tablet');
      expect(sel.unitsPerPackText, isEmpty);
    });

    test('configured Strip→Tablet pack keeps stock Tablet', () {
      final sel = PackPurchasePricing.resolvePackBuySelection(
        stockUnit: 'Tablet',
        packUnit: 'Strip',
        unitsPerPack: 10,
        preferredPurchaseUnit: 'Strip',
        packUnitAvailable: true,
        isPackContainer: UnitCatalogService.isBuiltInPackName,
        suggestedBaseUnit: (p) =>
            p?.toLowerCase() == 'strip' ? 'Tablet' : null,
        fallbackStockUnit: 'Item',
      );
      expect(sel, isNotNull);
      expect(sel!.purchasePackUnit, 'Strip');
      expect(sel.stockUnit, 'Tablet');
      expect(sel.unitsPerPackText, '10');
    });

    test('plain Item stock does not open pack mode', () {
      final sel = PackPurchasePricing.resolvePackBuySelection(
        stockUnit: 'Item',
        packUnit: null,
        unitsPerPack: 1,
        preferredPurchaseUnit: 'Item',
        packUnitAvailable: false,
        isPackContainer: UnitCatalogService.isBuiltInPackName,
        suggestedBaseUnit: (_) => null,
        fallbackStockUnit: 'Item',
      );
      expect(sel, isNull);
    });
  });
}
