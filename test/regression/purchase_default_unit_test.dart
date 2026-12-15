import 'package:c_billing/core/services/purchase_settings_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PurchaseSettingsService unit name matching', () {
    test('unitNamesMatch ignores case and surrounding spaces', () {
      expect(PurchaseSettingsService.unitNamesMatch('Kg', 'kg'), isTrue);
      expect(PurchaseSettingsService.unitNamesMatch(' Kg ', 'KG'), isTrue);
      expect(PurchaseSettingsService.unitNamesMatch('Kg', 'Grams'), isFalse);
    });

    test('listHasUnit finds catalog casing against prefs casing', () {
      final available = ['Item', 'kg', 'Pcs'];
      expect(PurchaseSettingsService.listHasUnit(available, 'Kg'), isTrue);
      expect(PurchaseSettingsService.listHasUnit(available, 'KG'), isTrue);
      expect(PurchaseSettingsService.listHasUnit(available, 'Bag'), isFalse);
    });

    test('canonicalUnitIn returns stored spelling for setDefaultUnit', () {
      final available = ['Item', 'kg', 'Pcs'];
      expect(
        PurchaseSettingsService.canonicalUnitIn(available, 'Kg'),
        'kg',
      );
      expect(
        PurchaseSettingsService.canonicalUnitIn(available, 'PCS'),
        'Pcs',
      );
      expect(
        PurchaseSettingsService.canonicalUnitIn(available, 'Bag'),
        isNull,
      );
    });

    test('dedupeUnits keeps first spelling and drops case duplicates', () {
      expect(
        PurchaseSettingsService.dedupeUnits(['Kg', 'kg', 'Item', 'ITEM', '']),
        ['Kg', 'Item'],
      );
    });

    test('unselect/reselect path does not leave duplicate casings', () {
      // Simulate chip unselect (remove CI) then reselect catalog name.
      var available = ['Item', 'Kg', 'Pcs'];
      available = available
          .where((u) => !PurchaseSettingsService.unitNamesMatch(u, 'kg'))
          .toList();
      expect(PurchaseSettingsService.listHasUnit(available, 'Kg'), isFalse);

      if (!PurchaseSettingsService.listHasUnit(available, 'Kg')) {
        available.add('Kg');
      }
      available = PurchaseSettingsService.dedupeUnits(available);
      expect(available.where((u) => u.toLowerCase() == 'kg').length, 1);
      expect(
        PurchaseSettingsService.canonicalUnitIn(available, 'kg'),
        'Kg',
      );
    });
  });
}
