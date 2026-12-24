import 'package:c_billing/core/services/pack_unit_conversion.dart';
import 'package:c_billing/core/services/unit_catalog_service.dart';
import 'package:c_billing/core/services/unit_chain.dart';
import 'package:c_billing/features/billing/domain/utils/bill_cart_sale_unit.dart';
import 'package:c_billing/features/inventory_management/domain/utils/barcode_label_unit_price.dart';
import 'package:c_billing/features/inventory_management/domain/utils/sale_price_policy.dart';
import 'package:c_billing/features/inventory_management/presentation/widgets/unit_chain_fields.dart';
import 'package:flutter_test/flutter_test.dart';

/// Box → Pack → Ampoule: 1 Box = 10 Pack = 50 Ampoule, sold at ₹350 / ₹40 / ₹10.
UnitChainFields _box([double? packPrice = 40]) => UnitChain.resolve([
  UnitChainStep(unit: 'Pack', qty: 10, salesPrice: packPrice),
  const UnitChainStep(unit: 'Ampoule', qty: 5),
])!;

List<UnitLevel> _mids(UnitChainFields f, [String? json]) => UnitChain.midLevels(
  stockUnit: f.stockUnit,
  packUnit: 'Box',
  unitsPerPack: f.unitsPerPack,
  innerUnit: f.innerUnit,
  innerUnitsPerPack: f.innerUnitsPerPack,
  baseQtyPerInner: f.baseQtyPerInner,
  uomConversionsJson: json ?? ProductUomConversion.encode(f.levels),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the middle unit keeps its own sale price and size', () {
    final level = _mids(_box()).single;
    expect((level.unit, level.factor, level.salesPrice), ('Pack', 5, 40));
    // Without a price nothing extra is stored: same data as before.
    expect(_box(null).levels, isEmpty);
    expect(_mids(_box(null)).single.salesPrice, isNull);
    expect(_box().allLevels.length, 1);
  });

  test('every unit bills at its own price; stock stays in Ampoule', () {
    ({double qty, double total}) sell(String unit, double? packPrice) {
      final pack = UnitChain.salePack(
        sellUnit: unit,
        mids: _mids(_box(packPrice)),
        packUnit: 'Box',
        unitsPerPack: 50,
        packSalesPrice: 350,
      );
      final r = BillCartSaleUnit.apply(
        currentBaseQty: 1,
        newSellUnit: unit,
        baseUnit: 'Ampoule',
        packUnit: pack.packUnit,
        itemUnitsPerPack: 1,
        catalogUnitsPerPack: pack.unitsPerPack,
        baseSalesPrice: 10,
        packSalesPrice: pack.packSalesPrice,
        // The bill cart passes the inner unit too.
        innerUnit: 'Pack',
        baseQtyPerInner: 5,
        maxStock: 50,
      );
      return (qty: r.quantity, total: r.lineTotal);
    }

    expect(sell('Box', 40), (qty: 50.0, total: 350.0));
    expect(sell('Pack', 40), (qty: 5.0, total: 40.0));
    expect(sell('Ampoule', 40), (qty: 1.0, total: 10.0));
    // Left empty: worked out from the Ampoule price, as before.
    expect(sell('Pack', null), (qty: 5.0, total: 50.0));
  });

  test('four levels: each middle unit has its own price', () {
    final f = UnitChain.resolve(const [
      UnitChainStep(unit: 'Box', qty: 10, salesPrice: 560),
      UnitChainStep(unit: 'Bottle', qty: 12, salesPrice: 48),
      UnitChainStep(unit: 'ml', qty: 100),
    ])!;
    final mids = UnitChain.midLevels(
      stockUnit: 'ml',
      packUnit: 'Bunch',
      unitsPerPack: f.unitsPerPack,
      innerUnit: f.innerUnit,
      innerUnitsPerPack: f.innerUnitsPerPack,
      baseQtyPerInner: f.baseQtyPerInner,
      uomConversionsJson: ProductUomConversion.encode(f.levels),
    );
    expect(mids.map((l) => (l.unit, l.factor, l.salesPrice)), [
      ('Box', 1200, 560),
      ('Bottle', 100, 48),
    ]);
  });

  test('saved price comes back in the form; empty shows the auto price', () {
    final f = _box();
    final form = UnitChainForm()
      ..load(
        UnitChain.fromProduct(
          stockUnit: 'Ampoule',
          packUnit: 'Box',
          unitsPerPack: 50,
          innerUnit: f.innerUnit,
          innerUnitsPerPack: f.innerUnitsPerPack,
          baseQtyPerInner: f.baseQtyPerInner,
          uomConversionsJson: ProductUomConversion.encode(f.levels),
        ),
      );
    expect(form.middlePrices.single.unit, 'Pack');
    expect(form.middlePrices.single.price.text, '40.00');
    expect(form.autoPrice('Pack', '10'), '50.00');
    form.middlePrices.single.price.text = '';
    expect(form.fields!.levels, isEmpty);
  });

  test('edit purchase updates or clears the price and keeps the levels', () {
    final f = _box();
    List<UnitLevel> edit(Map<String, double?> prices) {
      final m = UnitChain.mergeAfterPurchase(
        oldStockUnit: 'Ampoule',
        oldPackUnit: 'Box',
        oldInnerUnit: 'Pack',
        oldBaseQtyPerInner: 5,
        oldDefaultPurchaseUnit: null,
        oldDefaultSalesUnit: 'Ampoule',
        oldUomConversionsJson: ProductUomConversion.encode(f.levels),
        stockUnit: 'Ampoule',
        packUnit: 'Box',
        unitsPerPack: 50,
        levelSalesPrices: prices,
      );
      expect(m.innerUnit, 'Pack');
      return _mids(f, m.uomConversionsJson ?? '');
    }

    expect(edit(const {}).single.salesPrice, 40);
    expect(edit(const {'Pack': 45}).single.salesPrice, 45);
    expect(edit(const {'Pack': null}).single.salesPrice, isNull);
  });

  test('a middle price at or below its own cost is refused', () {
    bool ok(double? price) => SalePricePolicy.areLevelSalesAboveCost(
      levels: _box(price).allLevels,
      unitPurchase: 5,
    );
    expect(ok(40), isTrue);
    expect(ok(25), isFalse); // 5 Ampoule × ₹5 cost
    expect(ok(null), isTrue);
  });

  test('barcode label uses the middle price', () {
    double pack(double? price) => barcodeLabelUnitChoices(
      packUnit: 'Box',
      unitsPerPack: 50,
      packSalesPrice: 350,
      baseUnit: 'Ampoule',
      innerUnit: 'Pack',
      innerUnitsPerPack: 10,
      baseQtyPerInner: 5,
      innerSalesPrice: price,
      subunitPrice: 10,
    ).firstWhere((c) => c.unitName == 'Pack').price;
    expect(pack(40), 40);
    expect(pack(null), 50);
  });

  test('quick add per-stock price of a middle unit', () {
    expect(
      PackUnitConversion.sellPricePerBaseUnit(
        baseSalesPrice: 10,
        packSalesPrice: _mids(_box()).single.salesPrice,
        sellingAsPack: true,
        unitsPerPack: 5,
      ),
      8,
    );
  });
}
