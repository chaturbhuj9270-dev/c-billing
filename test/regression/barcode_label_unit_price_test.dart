// Master vs subunit barcode label price. Feature: barcode-labels.
import 'package:c_billing/core/printing/barcode_label/barcode_label_models.dart';
import 'package:c_billing/core/services/barcode_service.dart';
import 'package:c_billing/core/services/pack_unit_conversion.dart';
import 'package:c_billing/features/inventory_management/domain/utils/barcode_label_unit_price.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pack product master price uses packSalesPrice', () {
    const subunit = 250.0;
    final choices = barcodeLabelUnitChoices(
      packUnit: 'Strip',
      unitsPerPack: 10,
      packSalesPrice: 2400,
      baseUnit: 'Tablet',
      subunitPrice: subunit,
    );
    expect(choices.map((c) => c.unitName), ['Tablet', 'Strip']);
    final master = choices.firstWhere(
      (c) => c.kind == BarcodeLabelPriceUnit.master,
    );
    expect(master.price, 2400);
    expect(
      master.price,
      PackUnitConversion.displaySellPrice(
        baseSalesPrice: subunit,
        packSalesPrice: 2400,
        sellingAsPack: true,
        unitsPerPack: 10,
      ),
    );
  });

  test('PLIER item label uses the purchase batch sale price, not 3500', () {
    expect(
      barcodeLabelSubunitPrice(productSalesPrice: 250, batchSellingPrice: 250),
      250,
    );
    final choices = barcodeLabelUnitChoices(
      packUnit: 'Box',
      unitsPerPack: 10,
      packSalesPrice: 2000,
      baseUnit: 'Item',
      subunitPrice: 250,
    );
    expect(
      choices.firstWhere((c) => c.kind == BarcodeLabelPriceUnit.subunit).price,
      250,
    );
    expect(
      choices.firstWhere((c) => c.kind == BarcodeLabelPriceUnit.master).price,
      2000,
    );
  });

  test('subunit price stays the base/batch price', () {
    expect(
      barcodeLabelSubunitPrice(productSalesPrice: 200, batchSellingPrice: 250),
      250,
    );
    expect(
      barcodeLabelSubunitPrice(productSalesPrice: 200, batchSellingPrice: 0),
      200,
    );
    final choices = barcodeLabelUnitChoices(
      packUnit: 'Strip',
      unitsPerPack: 10,
      packSalesPrice: 2400,
      baseUnit: 'Tablet',
      subunitPrice: 250,
    );
    final resolved = barcodeLabelResolvedChoice(
      choices: choices,
      selected: barcodeLabelDefaultUnit(),
      subunitPrice: 250,
      baseUnit: 'Tablet',
      packUnit: 'Strip',
    );
    expect(barcodeLabelDefaultUnit(), BarcodeLabelPriceUnit.subunit);
    expect(resolved.kind, BarcodeLabelPriceUnit.subunit);
    expect(resolved.price, 250);
    expect(resolved.unitName, 'Tablet');
  });

  test('non-pack product has no unit choice and price unchanged', () {
    expect(
      barcodeLabelOffersUnitChoice(packUnit: null, unitsPerPack: 1),
      isFalse,
    );
    expect(
      barcodeLabelUnitChoices(
        packUnit: null,
        unitsPerPack: 1,
        packSalesPrice: null,
        baseUnit: 'pcs',
        subunitPrice: 99,
      ),
      isEmpty,
    );
    final resolved = barcodeLabelResolvedChoice(
      choices: const [],
      selected: BarcodeLabelPriceUnit.master,
      subunitPrice: 99,
      baseUnit: 'pcs',
    );
    expect(resolved.price, 99);
    expect(
      barcodeLabelPriceUnitName(hasPack: false, resolved: resolved),
      isNull,
    );
    final content = LabelContent.build(
      name: 'Soap',
      code: '2000000000015',
      format: BarcodeFormat.ean13,
      settings: const BarcodeLabelSettings(),
      price: resolved.price,
    );
    expect(content.priceText, 'Rs. 99');
  });

  test('label price text includes the selected unit', () {
    final subunit = LabelContent.build(
      name: 'Crocin',
      code: '2000000000015',
      format: BarcodeFormat.ean13,
      settings: const BarcodeLabelSettings(),
      price: 250,
      mrp: 280,
      priceUnit: 'Tablet',
    );
    expect(subunit.priceText, 'Rs. 250 / Tablet (MRP 280)');

    final master = LabelContent.build(
      name: 'Crocin',
      code: '2000000000015',
      format: BarcodeFormat.ean13,
      settings: const BarcodeLabelSettings(),
      price: 2400,
      priceUnit: 'Strip',
    );
    expect(master.priceText, 'Rs. 2400 / Strip');
    expect(
      barcodeLabelIncludeMrp(
        hasPack: true,
        selected: BarcodeLabelPriceUnit.master,
      ),
      isFalse,
    );
    expect(
      barcodeLabelIncludeMrp(
        hasPack: true,
        selected: BarcodeLabelPriceUnit.subunit,
      ),
      isTrue,
    );
  });

  test('nested pack inner price uses displayInnerSellPrice', () {
    final choices = barcodeLabelUnitChoices(
      packUnit: 'Box',
      unitsPerPack: 12,
      packSalesPrice: 1080,
      baseUnit: 'Ltr',
      innerUnit: 'Bottle',
      innerUnitsPerPack: 12,
      baseQtyPerInner: 1,
      subunitPrice: 90,
    );
    final inner = choices.firstWhere(
      (c) => c.kind == BarcodeLabelPriceUnit.inner,
    );
    expect(inner.unitName, 'Bottle');
    expect(
      inner.price,
      PackUnitConversion.displayInnerSellPrice(
        baseSalesPrice: 90,
        baseQtyPerInner: 1,
      ),
    );
  });
}
