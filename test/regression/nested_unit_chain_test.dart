import 'dart:io';

import 'package:c_billing/core/printing/models/print_bill_data.dart';
import 'package:c_billing/core/services/local_database.dart';
import 'package:c_billing/core/services/pack_unit_conversion.dart';
import 'package:c_billing/core/services/unit_catalog_service.dart';
import 'package:c_billing/core/services/unit_chain.dart';
import 'package:c_billing/features/billing/domain/entities/bill_item.dart';
import 'package:c_billing/features/billing/domain/utils/bill_cart_sale_unit.dart';
import 'package:c_billing/features/billing/presentation/widgets/billing_line_item_widgets.dart';
import 'package:c_billing/features/inventory_management/domain/entities/product.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_line_total.dart';
import 'package:c_billing/features/product/offline/controllers/product_offline_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _bunch = [
  UnitChainStep(unit: 'Box', qty: 10),
  UnitChainStep(unit: 'Bottle', qty: 12),
  UnitChainStep(unit: 'ml', qty: 100),
];

Product _product({
  List<UnitChainStep> chain = _bunch,
  String packUnit = 'Bunch',
  double salesPrice = 0.5,
  double? packSalesPrice = 5400,
}) {
  final f = UnitChain.resolve(chain)!;
  return Product(
    id: 'p1',
    indexNo: 1,
    name: 'Syrup',
    companyName: '',
    category: '',
    purchasePrice: 0.3,
    salesPrice: salesPrice,
    currentStock: 24000,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
    unit: f.stockUnit,
    packUnit: packUnit,
    unitsPerPack: f.unitsPerPack,
    packSalesPrice: packSalesPrice,
    innerUnit: f.innerUnit,
    innerUnitsPerPack: f.innerUnitsPerPack,
    baseQtyPerInner: f.baseQtyPerInner,
    uomConversionsJson: ProductUomConversion.encode(f.levels),
    defaultSalesUnit: f.stockUnit,
  );
}

BillItem _line(Product p, String sellUnit, double typedQty) {
  final pack = p.salePackFor(sellUnit);
  final asPack = PackUnitConversion.isSellingAsPack(
    sellUnit: sellUnit,
    baseUnit: p.unit,
    packUnit: pack.packUnit,
    unitsPerPack: pack.unitsPerPack,
  );
  return BillItem.create(
    productId: p.id,
    productName: p.name,
    sellingPrice: PackUnitConversion.sellPricePerBaseUnit(
      baseSalesPrice: p.salesPrice,
      packSalesPrice: pack.packSalesPrice,
      sellingAsPack: asPack,
      unitsPerPack: pack.unitsPerPack,
    ),
    purchasePrice: p.purchasePrice,
    quantity: PackUnitConversion.displayToBaseQty(
      displayQty: typedQty,
      sellUnit: sellUnit,
      baseUnit: p.unit,
      packUnit: pack.packUnit,
      unitsPerPack: pack.unitsPerPack,
    ),
    unit: p.unit,
    sellUnit: sellUnit,
    unitsPerPack: pack.unitsPerPack,
  );
}

void main() {
  group('product save after a purchase', () {
    setUpAll(() async {
      final binding = TestWidgetsFlutterBinding.ensureInitialized();
      final dir = Directory.systemTemp.createTempSync('unit_chain');
      binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => dir.path,
      );
      await LocalDatabase.instance.initialize();
    });
    tearDownAll(LocalDatabase.instance.close);

    test('stores the levels and keeps size, MRP and stock', () async {
      final products = ProductOfflineController.instance;
      final created = await products.addProduct(
        name: 'Syrup',
        purchasePrice: 0.3,
        salesPrice: 0.5,
        currentStock: 24000,
        unit: 'ml',
        size: 'L',
        mrp: 99,
        composition: 'Honey',
      );
      final f = UnitChain.resolve(_bunch)!;
      Future<void> save({List<ProductUomConversion>? levels}) =>
          products.updateProduct(
            id: created.id,
            unit: 'ml',
            packUnit: 'Bunch',
            unitsPerPack: f.unitsPerPack,
            packSalesPrice: 5400,
            innerUnit: levels == null ? null : f.innerUnit,
            innerUnitsPerPack: levels == null ? null : f.innerUnitsPerPack,
            baseQtyPerInner: levels == null ? null : f.baseQtyPerInner,
            unitLevels: levels,
            defaultSalesUnit: 'ml',
            updateVariantFields: true,
            packFieldsOnly: true,
          );

      await save(levels: f.levels); // add purchase
      await save(); // edit purchase, which only knows the master
      final saved = Product.fromProductEntity(
        await products.getProductById(created.id),
      );
      expect(saved.midUnitLevels.map((l) => '${l.unit} ${l.factor}'), [
        'Box 1200',
        'Bottle 100',
      ]);
      expect(saved.defaultSalesUnit, 'ml');
      expect(saved.currentStock, 24000);
      expect(saved.size, 'L');
      expect(saved.mrp, 99);
      expect(saved.composition, 'Honey');
    });
  });

  group('chain → product fields', () {
    test('four levels keep the full smallest-unit count on the master', () {
      final f = UnitChain.resolve(_bunch)!;
      expect(f.stockUnit, 'ml');
      expect(f.unitsPerPack, 12000);
      expect(f.innerUnit, 'Box');
      expect(f.innerUnitsPerPack, 10);
      expect(f.baseQtyPerInner, 1200);
      expect(f.levels.single.unit, 'Bottle');
      expect(f.levels.single.factorToStock, 100);
      // Same contract as the existing nested pack.
      expect(
        PackUnitConversion.effectiveBaseUnitsPerPack(
          innerUnitsPerPack: f.innerUnitsPerPack!,
          baseQtyPerInner: f.baseQtyPerInner!,
        ),
        f.unitsPerPack,
      );
      expect(
        UnitChain.hint('Bunch', _bunch),
        '1 Bunch = 10 Box = 120 Bottle = 12000 ml',
      );
    });

    test('three levels (Box → Strip → Tablet) and one level', () {
      final three = UnitChain.resolve(const [
        UnitChainStep(unit: 'Strip', qty: 10),
        UnitChainStep(unit: 'Tablet', qty: 15),
      ])!;
      expect(three.unitsPerPack, 150);
      expect(three.innerUnit, 'Strip');
      expect(three.levels, isEmpty);

      final one = UnitChain.resolve(const [
        UnitChainStep(unit: 'Item', qty: 12),
      ])!;
      expect(one.unitsPerPack, 12);
      expect(one.innerUnit, isNull);
    });

    test('a missing, zero or single quantity is never guessed', () {
      for (final qty in [null, 0, 1]) {
        expect(
          UnitChain.resolve([
            const UnitChainStep(unit: 'Box', qty: 10),
            UnitChainStep(unit: 'Bottle', qty: qty),
          ]),
          isNull,
        );
      }
      expect(UnitChain.hasDuplicates('Box', ['Strip', 'box ']), isTrue);
    });

    test('saved product opens with the same levels', () {
      final p = _product();
      final steps = UnitChain.fromProduct(
        stockUnit: p.unit,
        packUnit: p.packUnit,
        unitsPerPack: p.unitsPerPack,
        innerUnit: p.innerUnit,
        innerUnitsPerPack: p.innerUnitsPerPack,
        baseQtyPerInner: p.baseQtyPerInner,
        uomConversionsJson: p.uomConversionsJson,
      )!;
      expect(steps.map((s) => '${s.qty} ${s.unit}'), [
        '10 Box',
        '12 Bottle',
        '100 ml',
      ]);
    });

    test('single-level and older bottle products keep their own form', () {
      expect(
        UnitChain.fromProduct(
          stockUnit: 'Tablet',
          packUnit: 'Strip',
          unitsPerPack: 10,
        ),
        isNull,
      );
      expect(
        UnitChain.fromProduct(
          stockUnit: 'ml',
          packUnit: 'Box',
          unitsPerPack: 6000,
          innerUnit: 'Bottle',
          innerUnitsPerPack: 12,
          baseQtyPerInner: 500,
        ),
        isNull,
      );
    });
  });

  group('purchase', () {
    test('2 Bunch at ₹3600 is 24000 ml, ₹7200, ₹0.30 per ml', () {
      const f = 12000;
      final total = PurchaseLineTotal.invoiceTotal(
        enteredQty: 2,
        enteredUnitPrice: 3600 / f,
        buyAsPack: true,
        packUnit: 'Bunch',
        unitsPerPack: f,
        packPurchasePrice: 3600,
        cgstPercent: 0,
        sgstPercent: 0,
        isInterstate: false,
        isGstApplied: false,
      );
      expect(total.totalAmount, 7200);
      expect(PackUnitConversion.toBaseQuantity(2, f), 24000);
      expect(24000 * PackUnitConversion.toBaseUnitPrice(3600, f), 7200);
    });

    test('add purchase keeps alternates and saves the last child as default', () {
      final f = UnitChain.resolve(_bunch)!;
      final m = UnitChain.mergeAfterPurchase(
        oldStockUnit: 'ml',
        oldPackUnit: null,
        oldInnerUnit: null,
        oldBaseQtyPerInner: null,
        oldDefaultPurchaseUnit: null,
        oldDefaultSalesUnit: 'Jug',
        oldUomConversionsJson: ProductUomConversion.encode(const [
          ProductUomConversion(unit: 'Cup', factorToStock: 250),
        ]),
        stockUnit: 'ml',
        packUnit: 'Bunch',
        unitsPerPack: f.unitsPerPack,
        innerUnit: f.innerUnit,
        innerUnitsPerPack: f.innerUnitsPerPack,
        baseQtyPerInner: f.baseQtyPerInner,
        levels: f.levels,
        defaultSalesUnit: 'ml',
      );
      final rows = ProductUomConversion.decode(m.uomConversionsJson);
      expect(rows.map((r) => r.unit), ['Cup', 'Bottle']);
      expect(rows.map((r) => r.isLevel), [false, true]);
      // 'Jug' is not a unit of this product any more.
      expect(m.defaultSalesUnit, 'ml');
    });

    test('edit purchase does not lose the saved levels', () {
      final p = _product();
      MergedPackFields edit(int unitsPerPack) => UnitChain.mergeAfterPurchase(
        oldStockUnit: p.unit,
        oldPackUnit: p.packUnit,
        oldInnerUnit: p.innerUnit,
        oldBaseQtyPerInner: p.baseQtyPerInner,
        oldDefaultPurchaseUnit: null,
        oldDefaultSalesUnit: p.defaultSalesUnit,
        oldUomConversionsJson: p.uomConversionsJson,
        stockUnit: 'ml',
        packUnit: 'Bunch',
        unitsPerPack: unitsPerPack,
      );
      expect(edit(12000).innerUnit, 'Box');
      expect(edit(12000).uomConversionsJson, p.uomConversionsJson);
      expect(edit(12000).defaultSalesUnit, 'ml');
      // 20 boxes in a bunch now: box and bottle sizes are unchanged.
      expect(edit(24000).innerUnitsPerPack, 20);
      // Not a whole number of boxes: drop the levels instead of guessing.
      expect(edit(12500).innerUnit, isNull);
      expect(edit(12500).uomConversionsJson, isNull);
    });
  });

  group('sale', () {
    test('every level bills the right stock qty, amount and print', () {
      final p = _product();
      expect(p.midUnitLevels.map((l) => l.unit), ['Box', 'Bottle']);

      void check(String unit, double typed, double stock, double amount) {
        final line = _line(p, unit, typed);
        expect(line.quantity, stock, reason: '$unit stock');
        expect(line.subtotal, closeTo(amount, 1e-6), reason: '$unit amount');
        expect(
          line.itemProfit,
          closeTo(amount - stock * p.purchasePrice, 1e-6),
          reason: '$unit profit',
        );
        expect(billItemDisplayQtyText(line), '${typed.toInt()}');
        expect(line.displayQuantity, '${typed.toInt()} $unit');
        final printed = PrintBillItem(
          name: line.productName,
          quantity: line.quantity,
          rate: line.sellingPrice,
          amount: line.subtotal,
          unit: line.unit,
          sellUnit: line.sellUnit,
          unitsPerPack: line.unitsPerPack,
        );
        expect(
          printed.printedQuantity * printed.displayRate,
          closeTo(amount, 1e-6),
          reason: '$unit printed qty × rate',
        );
        // Saved and reopened bill shows the same unit and quantity.
        expect(
          BillItem.fromJson(line.toJson()).displayQuantity,
          line.displayQuantity,
        );
      }

      check('ml', 250, 250, 125);
      check('Bottle', 3, 300, 150);
      check('Box', 2, 2400, 1200);
      check('Bunch', 1, 12000, 5400); // its own price, not 12000 × 0.50
    });

    test('unit chips restart at one of the picked level', () {
      final p = _product();
      BillCartSaleUnitResult pick(String unit) {
        final pack = p.salePackFor(unit);
        return BillCartSaleUnit.apply(
          currentBaseQty: 12000,
          newSellUnit: unit,
          baseUnit: 'ml',
          packUnit: pack.packUnit,
          itemUnitsPerPack: 12000,
          catalogUnitsPerPack: pack.unitsPerPack,
          baseSalesPrice: p.salesPrice,
          packSalesPrice: pack.packSalesPrice,
          innerUnit: p.innerUnit,
          baseQtyPerInner: p.baseQtyPerInner,
          maxStock: 24000,
        );
      }

      expect(pick('Bottle').quantity, 100);
      expect(pick('Bottle').lineTotal, closeTo(50, 1e-9));
      expect(pick('Box').quantity, 1200);
      expect(pick('Box').lineTotal, closeTo(600, 1e-9));
      expect(pick('Bunch').lineTotal, closeTo(5400, 1e-9));
      // ml is the stock unit here, not a fraction of Ltr.
      expect(pick('ml').quantity, 1);
      expect(billItemInSubUnit(_line(p, 'ml', 1)), isFalse);
    });

    test('kg product typed in gm is still a sub unit', () {
      final line = BillItem.create(
        productId: 'k',
        productName: 'Sugar',
        sellingPrice: 40,
        quantity: 0.25,
        unit: 'Kg',
        sellUnit: 'gm',
      );
      expect(billItemInSubUnit(line), isTrue);
    });

    test('single-level strip keeps its own pack values', () {
      final p = Product(
        id: 's',
        indexNo: 2,
        name: 'Paracetamol',
        companyName: '',
        category: '',
        purchasePrice: 1,
        salesPrice: 2,
        currentStock: 100,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
        unit: 'Tablet',
        packUnit: 'Strip',
        unitsPerPack: 10,
        packSalesPrice: 18,
      );
      expect(p.midUnitLevels, isEmpty);
      expect(p.salePackFor('Strip').unitsPerPack, 10);
      expect(p.salePackFor('Strip').packSalesPrice, 18);
      expect(_line(p, 'Strip', 1).subtotal, closeTo(18, 1e-9));
      expect(_line(p, 'Tablet', 1).subtotal, 2);
    });
  });

  group('shop catalog', () {
    test('children survive the synced document', () {
      const def = UnitDefinition(
        id: 'u1',
        name: 'Bunch',
        isPackContainer: true,
        defaultSubUnit: 'ml',
        children: [
          UnitChainStep(unit: 'Box', qty: 10),
          UnitChainStep(unit: 'ml'),
        ],
      );
      final back = UnitDefinition.fromJson(def.toJson());
      expect(back.children.first.qty, 10);
      expect(back.children.last.unit, 'ml');
      expect(back.children.last.qty, isNull);
      expect(back.copyWith(isActive: false).children, hasLength(2));
    });

    test('old catalog and product rows load without the new keys', () {
      final def = UnitDefinition.fromJson({
        'id': 'x',
        'name': 'Carton',
        'isPackContainer': true,
        'defaultSubUnit': 'Bottle',
      });
      expect(def.children, isEmpty);
      expect(def.toJson().containsKey('children'), isFalse);

      const row = ProductUomConversion(unit: 'Kg', factorToStock: 8.5);
      expect(row.toJson().containsKey('level'), isFalse);
      expect(
        ProductUomConversion.decode(
          '[{"unit":"Kg","factorToStock":8.5}]',
        ).single.isLevel,
        isFalse,
      );
    });
  });
}
