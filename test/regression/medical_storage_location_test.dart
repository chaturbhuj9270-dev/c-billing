import 'package:c_billing/features/billing/domain/utils/medical_storage_location.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MedicalStorageLocation', () {
    test('seedForPurchase prefills for every shop type', () {
      expect(
        MedicalStorageLocation.seedForPurchase(
          productStorageLocation: ' AB1 ',
        ),
        'AB1',
      );
      expect(
        MedicalStorageLocation.seedForPurchase(
          productStorageLocation: null,
        ),
        '',
      );
      // Legacy isPharmacy arg ignored — hardware/supermart still get seed.
      expect(
        MedicalStorageLocation.seedForPurchase(
          isPharmacy: false,
          productStorageLocation: 'AB1',
        ),
        'AB1',
      );
    });

    test('showInBilling when location set (any shop type)', () {
      expect(
        MedicalStorageLocation.showInBilling(
          storageLocation: 'AB1',
        ),
        isTrue,
      );
      expect(
        MedicalStorageLocation.showInBilling(
          storageLocation: '  ',
        ),
        isFalse,
      );
      expect(
        MedicalStorageLocation.showInBilling(
          isPharmacy: false,
          storageLocation: 'AB1',
        ),
        isTrue,
      );
    });

    test('forBatchSheet returns trimmed location or null', () {
      expect(
        MedicalStorageLocation.forBatchSheet(
          storageLocation: ' AB1 ',
        ),
        'AB1',
      );
      expect(
        MedicalStorageLocation.forBatchSheet(
          isPharmacy: false,
          storageLocation: 'AB1',
        ),
        'AB1',
      );
      expect(
        MedicalStorageLocation.forBatchSheet(
          storageLocation: '  ',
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
