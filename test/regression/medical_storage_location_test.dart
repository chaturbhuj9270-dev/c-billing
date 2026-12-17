import 'package:c_billing/features/billing/domain/utils/medical_storage_location.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MedicalStorageLocation', () {
    test('seedForPurchase prefills only when pharmacy', () {
      expect(
        MedicalStorageLocation.seedForPurchase(
          isPharmacy: true,
          productStorageLocation: ' AB1 ',
        ),
        'AB1',
      );
      expect(
        MedicalStorageLocation.seedForPurchase(
          isPharmacy: true,
          productStorageLocation: null,
        ),
        '',
      );
      expect(
        MedicalStorageLocation.seedForPurchase(
          isPharmacy: false,
          productStorageLocation: 'AB1',
        ),
        '',
      );
    });

    test('showInBilling only when pharmacy and location set', () {
      expect(
        MedicalStorageLocation.showInBilling(
          isPharmacy: true,
          storageLocation: 'AB1',
        ),
        isTrue,
      );
      expect(
        MedicalStorageLocation.showInBilling(
          isPharmacy: true,
          storageLocation: '  ',
        ),
        isFalse,
      );
      expect(
        MedicalStorageLocation.showInBilling(
          isPharmacy: false,
          storageLocation: 'AB1',
        ),
        isFalse,
      );
    });

    test('forBatchSheet returns trimmed location or null', () {
      expect(
        MedicalStorageLocation.forBatchSheet(
          isPharmacy: true,
          storageLocation: ' AB1 ',
        ),
        'AB1',
      );
      expect(
        MedicalStorageLocation.forBatchSheet(
          isPharmacy: false,
          storageLocation: 'AB1',
        ),
        isNull,
      );
    });

    test('showOnStockCard is show-when-present (any shop)', () {
      expect(
        MedicalStorageLocation.showOnStockCard('AB1'),
        isTrue,
      );
      expect(
        MedicalStorageLocation.showOnStockCard('  AB1  '),
        isTrue,
      );
      expect(
        MedicalStorageLocation.showOnStockCard('  '),
        isFalse,
      );
      expect(
        MedicalStorageLocation.showOnStockCard(null),
        isFalse,
      );
      expect(MedicalStorageLocation.trimmedOrNull(' AB1 '), 'AB1');
      expect(MedicalStorageLocation.trimmedOrNull(''), isNull);
    });
  });
}
