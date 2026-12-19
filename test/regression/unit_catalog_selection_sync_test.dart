import 'package:c_billing/core/services/purchase_settings_service.dart';
import 'package:c_billing/core/services/unit_catalog_service.dart';
import 'package:flutter_test/flutter_test.dart';

UnitDefinition _unit(
  String name, {
  bool isActive = true,
  bool isBuiltIn = false,
}) {
  return UnitDefinition(
    id: 'unit_${name.toLowerCase()}',
    name: name,
    isActive: isActive,
    isBuiltIn: isBuiltIn,
  );
}

void main() {
  group('Unit catalog selection sync', () {
    test('cloud availableUnits win over local install defaults', () {
      final catalog = [
        _unit('Item', isBuiltIn: true),
        _unit('Kg', isBuiltIn: true, isActive: false),
        _unit('Pcs', isBuiltIn: true),
        _unit('Carton'),
      ];
      final resolved = UnitCatalogService.resolveSyncedAvailableUnits(
        catalog: catalog,
        localAvailable: PurchaseSettingsService.defaultAvailableUnits,
        cloudAvailable: const ['Item', 'Pcs', 'Carton'],
      );
      expect(resolved, ['Item', 'Pcs', 'Carton']);
      expect(PurchaseSettingsService.listHasUnit(resolved, 'Kg'), isFalse);
    });

    test('legacy docs merge active custom units onto local chips', () {
      final catalog = [
        _unit('Item', isBuiltIn: true),
        _unit('Kg', isBuiltIn: true),
        _unit('Carton'),
      ];
      final resolved = UnitCatalogService.resolveSyncedAvailableUnits(
        catalog: catalog,
        localAvailable: const ['Item', 'Kg', 'Pcs'],
      );
      expect(PurchaseSettingsService.listHasUnit(resolved, 'Carton'), isTrue);
      expect(PurchaseSettingsService.listHasUnit(resolved, 'Item'), isTrue);
    });

    test('legacy docs drop catalog-inactive names from local chips', () {
      final catalog = [
        _unit('Item', isBuiltIn: true),
        _unit('Kg', isBuiltIn: true, isActive: false),
        _unit('Pcs', isBuiltIn: true),
      ];
      final resolved = UnitCatalogService.resolveSyncedAvailableUnits(
        catalog: catalog,
        localAvailable: const ['Item', 'Kg', 'Pcs'],
      );
      expect(resolved, ['Item', 'Pcs']);
    });

    test('cloud payload still surfaces active customs missing from chips', () {
      final catalog = [
        _unit('Item', isBuiltIn: true),
        _unit('Bundle'),
      ];
      final resolved = UnitCatalogService.resolveSyncedAvailableUnits(
        catalog: catalog,
        localAvailable: const ['Item'],
        cloudAvailable: const ['Item'],
      );
      expect(PurchaseSettingsService.listHasUnit(resolved, 'Bundle'), isTrue);
    });

    test('customNamesFromCatalog skips built-ins', () {
      final names = UnitCatalogService.customNamesFromCatalog([
        _unit('Item', isBuiltIn: true),
        _unit('Kg', isBuiltIn: true),
        _unit('Carton'),
        _unit('carton'),
      ]);
      expect(names, ['Carton']);
    });

    test('default selection is the six install chips with no customs', () {
      expect(
        UnitCatalogService.looksLikeDefaultUnitSelection(
          available: PurchaseSettingsService.defaultAvailableUnits,
          custom: const [],
        ),
        isTrue,
      );
      expect(
        UnitCatalogService.looksLikeDefaultUnitSelection(
          available: const ['Item', 'Carton'],
          custom: const ['Carton'],
        ),
        isFalse,
      );
    });

    test('stringListFrom reads Firestore-style lists', () {
      expect(
        UnitCatalogService.stringListFrom([' Item ', '', 'Carton']),
        ['Item', 'Carton'],
      );
      expect(UnitCatalogService.stringListFrom(null), isNull);
    });
  });
}
