import 'dart:io';

import 'package:c_billing/core/localization/english.dart';
import 'package:c_billing/core/localization/hindi.dart';
import 'package:c_billing/core/localization/marathi.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_unit_chip_order.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('purchase unit picker copy exists in English, Hindi, and Marathi', () {
    expect(EnglishLocalization.selectUnit, 'Select unit');
    expect(HindiLocalization.selectUnit, isNotEmpty);
    expect(MarathiLocalization.selectUnit, isNotEmpty);
    expect(EnglishLocalization.searchUnits, isNotEmpty);
    expect(HindiLocalization.searchUnits, isNotEmpty);
    expect(MarathiLocalization.searchUnits, isNotEmpty);
    expect(EnglishLocalization.noUnitsFound, isNotEmpty);
    expect(EnglishLocalization.noUnitsAvailable, isNotEmpty);
  });

  test('unit drawer still orders the selected purchase unit first', () {
    expect(
      orderUnitsWithSelectedFirst(
        ['Kg', 'Strip', 'Pcs', 'Box'],
        selected: 'box',
      ),
      ['Box', 'Kg', 'Strip', 'Pcs'],
    );
  });

  test('Add Purchase unit selection is a dropdown that opens a unit drawer', () {
    final page = File(
      'lib/features/inventory_management/presentation/pages/purchase_page.dart',
    ).readAsStringSync();
    expect(page.contains('_buildUnitDropdown'), isTrue);
    expect(page.contains('PurchaseUnitPickSheet.show'), isTrue);
    expect(page.contains('_onPurchaseUnitSelected'), isTrue);
    expect(page.contains('_purchaseUnitChipOptions'), isTrue);
    expect(page.contains('_baseStockUnitOptions'), isTrue);
    expect(
      page.contains('orderUnitsWithSelectedFirst(units, selected: current)'),
      isTrue,
    );
    expect(page.contains('_packPurchasePriceController'), isTrue);
    expect(page.contains('_syncBasePurchaseFromPack'), isTrue);
    expect(page.contains('CustomerTransactionOfflineController'), isFalse);

    final sheet = File(
      'lib/features/inventory_management/presentation/widgets/purchase_unit_pick_sheet.dart',
    ).readAsStringSync();
    expect(sheet.contains('showAppFormSheet'), isTrue);
    expect(sheet.contains('Navigator.pop(context, unit)'), isTrue);
    expect(sheet.contains('CustomerTransactionOfflineController'), isFalse);
    expect(sheet.contains('processPurchase'), isFalse);
    expect(sheet.contains('InventoryIntegrationService'), isFalse);
  });
}
