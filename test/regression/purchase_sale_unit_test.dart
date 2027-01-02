// Buy in one unit, sell in another: 1.5 Kg of cable = 100 Meter, also sold in
// Feet. The supplier is owed what was bought, stock is only in the sold unit.
// Feature: purchase-different-sale-unit.
//   Pictures: flutter test … --dart-define=OUT=/some/folder
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/printing/models/print_bill_data.dart';
import 'package:c_billing/core/services/gst_settings_service.dart';
import 'package:c_billing/core/services/inventory_integration_service.dart';
import 'package:c_billing/core/services/local_database.dart';
import 'package:c_billing/core/services/product_settings_service.dart';
import 'package:c_billing/core/services/purchase_settings_service.dart';
import 'package:c_billing/core/services/purchase_unit_link.dart';
import 'package:c_billing/core/services/unit_catalog_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/domain/entities/bill_item.dart';
import 'package:c_billing/features/billing/domain/utils/bill_cart_sale_unit.dart';
import 'package:c_billing/features/billing/domain/utils/return_line_quantity.dart';
import 'package:c_billing/features/billing/offline/controllers/bill_offline_controller.dart';
import 'package:c_billing/features/billing/presentation/widgets/billing_line_item_widgets.dart';
import 'package:c_billing/features/inventory_management/domain/entities/product.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_cart_line.dart';
import 'package:c_billing/features/inventory_management/offline/controllers/purchase_batch_offline_controller.dart';
import 'package:c_billing/features/inventory_management/offline/controllers/purchase_offline_controller.dart';
import 'package:c_billing/features/inventory_management/presentation/pages/purchase_page.dart';
import 'package:c_billing/features/inventory_management/presentation/pages/purchase_settings_page.dart';
import 'package:c_billing/features/product/offline/controllers/product_offline_controller.dart';
import 'package:c_billing/features/product/offline/entities/product_entity.dart';
import 'package:c_billing/features/supplier/offline/controllers/supplier_offline_controller.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _out = String.fromEnvironment('OUT');
const _dark = bool.fromEnvironment('DARK');
const _wide = bool.fromEnvironment('WIDE');

class _NoAuth extends FirebaseAuthPlatform {
  @override
  FirebaseAuthPlatform delegateFor({required FirebaseApp app}) => this;
  @override
  FirebaseAuthPlatform setInitialValues({
    PigeonUserDetails? currentUser,
    String? languageCode,
  }) => this;
  @override
  UserPlatform? get currentUser => null;
  @override
  Stream<UserPlatform?> authStateChanges() => Stream.value(null);
  @override
  Stream<UserPlatform?> idTokenChanges() => Stream.value(null);
  @override
  Stream<UserPlatform?> userChanges() => Stream.value(null);
}

ProductOfflineController get products => ProductOfflineController.instance;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  late Directory dir;
  final shot = GlobalKey();
  var next = 0;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('purchase_sale_unit');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => dir.path,
        );
    // Real letters, so a label that does not fit fails here.
    final fonts =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final family in fonts) {
      final loader = FontLoader(family['family'] as String);
      for (final font in family['fonts'] as List) {
        loader.addFont(rootBundle.load(font['asset'] as String));
      }
      await loader.load();
    }
    FirebaseAuthPlatform.instance = _NoAuth();
    await Firebase.initializeApp();
    await LocalDatabase.instance.initialize();
  });
  tearDownAll(() async {
    await LocalDatabase.instance.close();
    await dir.delete(recursive: true);
  });
  setUp(() async {
    await PurchaseSettingsService.instance.setDifferentSaleUnit(true);
    await GstSettingsService.instance.setAutoApplyGst(false);
  });

  Future<void> settle(WidgetTester tester, [int times = 8]) async {
    for (var i = 0; i < times; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 12)),
      );
      await tester.pump(const Duration(milliseconds: 90));
    }
  }

  Future<void> save(WidgetTester tester, String name) async {
    if (_out.isEmpty) return;
    await tester.runAsync(() async {
      final boundary =
          shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final png = await (await boundary.toImage()).toByteData(
        format: ui.ImageByteFormat.png,
      );
      await File('$_out/$name.png').writeAsBytes(png!.buffer.asUint8List());
    });
  }

  Future<ProductEntity> addProduct(
    WidgetTester tester, {
    String unit = 'Kg',
    double salesPrice = 0,
  }) async {
    next++;
    final p = await tester.runAsync(
      () => products.addProduct(
        name: 'Cable $next',
        indexNo: 500 + next,
        purchasePrice: 0,
        salesPrice: salesPrice,
        unit: unit,
      ),
    );
    return p!;
  }

  Future<({String id, int localId})> addSupplier(WidgetTester tester) async {
    final s = await tester.runAsync(
      () => SupplierOfflineController.instance.addSupplier(
        firstName: 'Wire',
        lastName: 'House $next',
        supplierCode: 'W$next',
        contact: '80000000${next.toString().padLeft(2, '0')}',
      ),
    );
    return (id: 'local_${s!.id}', localId: s.id);
  }

  Finder field(String label) => find
      .descendant(
        of: find
            .ancestor(of: find.text(label), matching: find.byType(Column))
            .first,
        matching: find.byType(TextField),
      )
      .first;

  Future<void> type(WidgetTester tester, String label, String text) async {
    await tester.enterText(field(label), text);
    await tester.pump();
  }

  String textOf(WidgetTester tester, String label) =>
      tester.widget<TextField>(field(label)).controller!.text;

  Future<void> pick(WidgetTester tester, String label, String unit) async {
    await tester.tap(
      find
          .descendant(
            of: find
                .ancestor(of: find.text(label), matching: find.byType(Column))
                .first,
            matching: find.byType(InkWell),
          )
          .first,
    );
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, unit);
    await settle(tester, 2);
    await tester.tap(find.text(unit).last);
    await settle(tester);
  }

  late Future<PurchaseCartLine?> cartResult;

  Future<void> open(
    WidgetTester tester,
    ProductEntity product,
    ({String id, int localId}) supplier, {
    bool cart = false,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = _wide
        ? const Size(1280, 1100)
        : const Size(412, 1900);
    addTearDown(tester.view.reset);
    // Debug-only note about the GST switches; older than this feature.
    final report = FlutterError.onError!;
    FlutterError.onError = (d) {
      if (!d.exceptionAsString().startsWith('ListTile background')) report(d);
    };
    addTearDown(() => FlutterError.onError = report);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      RepaintBoundary(
        key: shot,
        child: MaterialApp(
          navigatorKey: navigator,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: _dark ? ThemeMode.dark : ThemeMode.light,
          home: const SizedBox(),
        ),
      ),
    );
    cartResult = navigator.currentState!.push<PurchaseCartLine>(
      MaterialPageRoute(
        builder: (_) => PurchasePage(
          cartLineMode: cart,
          lockedSupplier: {'id': supplier.id, 'fullName': 'Wire House'},
        ),
      ),
    );
    await settle(tester, 12);
    await tester.tap(find.textContaining('Select product').first);
    await settle(tester, 10);
    await tester.tap(find.text(product.name).last);
    await settle(tester, 10);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 61));
  }

  Future<ProductEntity> reload(WidgetTester tester, int id) async =>
      (await tester.runAsync(() => products.getProductById(id)))!;

  Future<double> payable(WidgetTester tester, int id) async =>
      (await tester.runAsync(
        () => SupplierOfflineController.instance.getAllSuppliers(),
      ))!.firstWhere((s) => s.id == id).pendingPayable;

  Future<void> record(WidgetTester tester) async {
    await tester.tap(find.text('Record Purchase').last);
    await settle(tester, 20);
  }

  /// 1.5 Kg at 700 per Kg gives 100 Meter, sold at 15 per Meter.
  Future<void> fillCable(WidgetTester tester) async {
    await pick(tester, 'Sold Unit', 'Meter');
    await type(tester, 'Quantity Bought (Kg)', '1.5');
    await type(tester, 'Quantity To Sell (Meter)', '100');
    await type(tester, 'Purchase price / Kg', '700');
    await type(tester, 'Sale price / Meter', '15');
  }

  testWidgets('1.5 Kg bought, 100 Meter to sell, Feet as second unit', (
    tester,
  ) async {
    final product = await addProduct(tester);
    final supplier = await addSupplier(tester);
    await open(tester, product, supplier);
    await save(tester, 'form_same_unit');
    await fillCable(tester);
    expect(textOf(tester, 'Purchase price / Meter (auto)'), '10.50');
    await pick(tester, 'Also Sell In', 'Feet');
    expect(textOf(tester, 'Feet In 1 Meter'), '3.28084');
    await settle(tester);
    expect(find.textContaining('1 Kg = 66.667 Meter'), findsOneWidget);
    expect(find.text('₹1050.00'), findsNWidgets(2));
    await save(tester, 'form_cable');
    await record(tester);

    final saved = await reload(tester, product.id);
    expect(saved.currentStock, closeTo(100, 1e-9));
    expect(saved.unit, 'Meter');
    expect(saved.salesPrice, 15);
    expect(saved.purchasePrice, closeTo(10.5, 1e-9));
    expect(saved.defaultPurchaseUnit, 'Kg');
    expect(await payable(tester, supplier.localId), closeTo(1050, 1e-6));
    final batch = (await tester.runAsync(
      () => PurchaseBatchOfflineController.instance.getBatchesByProductId(
        'local_${product.id}',
      ),
    ))!.single;
    expect(batch.quantityRemaining, 100);
    expect(batch.unit, 'Meter');
    expect(batch.purchasePrice, closeTo(10.5, 1e-9));
    expect(batch.notes, contains('Bought 1.5 Kg @ ₹700.00/Kg = 100 Meter'));

    final feet = Product.fromProductEntity(saved).linkedSaleUnits.single;
    expect(feet.unit, 'Feet');
    expect(feet.factorToStock, closeTo(0.3048, 1e-12));

    // Next time the form already knows Kg → Meter and only needs the weight.
    await close(tester);
    await open(tester, saved, supplier);
    expect(textOf(tester, 'Purchase price / Kg'), '700.00');
    await type(tester, 'Quantity Bought (Kg)', '3');
    expect(textOf(tester, 'Quantity To Sell (Meter)'), '200');
    expect(find.text('Feet'), findsOneWidget);
    await record(tester);
    expect((await reload(tester, product.id)).currentStock, closeTo(300, 1e-6));
    expect(await payable(tester, supplier.localId), closeTo(3150, 1e-6));
    await close(tester);
  });

  testWidgets('A cost that never ends does not change the supplier bill', (
    tester,
  ) async {
    final product = await addProduct(tester);
    final supplier = await addSupplier(tester);
    await open(tester, product, supplier);
    await pick(tester, 'Sold Unit', 'Meter');
    await type(tester, 'Quantity Bought (Kg)', '1');
    await type(tester, 'Quantity To Sell (Meter)', '300');
    await type(tester, 'Purchase price / Kg', '1000');
    await type(tester, 'Sale price / Meter', '3.33');
    await record(tester);
    // 3.33 is below the real cost of 3.3333…, so nothing was saved.
    expect(await payable(tester, supplier.localId), 0);
    await tester.pump(const Duration(seconds: 5));
    await type(tester, 'Sale price / Meter', '5');
    await record(tester);
    expect(await payable(tester, supplier.localId), 1000);
    final purchase = (await tester.runAsync(
      () => PurchaseOfflineController.instance.getPurchasesByProductId(
        'local_${product.id}',
      ),
    ))!.single;
    expect(purchase.quantity, 300);
    expect(purchase.displayTotalAmount, 1000);
    await close(tester);
  });

  testWidgets('GST is worked out on what was bought', (tester) async {
    await GstSettingsService.instance.setAutoApplyGst(true);
    for (final (including, bill, cost) in [
      (false, 1239.0, 10.5),
      (true, 1050.0, 1050 / 1.18 / 100),
    ]) {
      final product = await addProduct(tester);
      final supplier = await addSupplier(tester);
      await open(tester, product, supplier);
      await fillCable(tester);
      final gstChip = find.widgetWithText(
        ChoiceChip,
        including ? 'Including GST' : 'Excluding GST',
      );
      await tester.ensureVisible(gstChip);
      await tester.pump();
      await tester.tap(gstChip);
      await settle(tester, 2);
      await record(tester);
      expect(await payable(tester, supplier.localId), closeTo(bill, 0.011));
      final batch = (await tester.runAsync(
        () => PurchaseBatchOfflineController.instance.getBatchesByProductId(
          'local_${product.id}',
        ),
      ))!.single;
      expect(batch.quantityRemaining, 100);
      expect(batch.purchasePrice, closeTo(cost, 0.0002));
      await close(tester);
    }
  });

  testWidgets('A box can be the sold unit, with its own price per piece', (
    tester,
  ) async {
    final product = await addProduct(tester);
    final supplier = await addSupplier(tester);
    await open(tester, product, supplier);
    await pick(tester, 'Sold Unit', 'Box');
    await type(tester, 'Quantity Bought (Kg)', '2');
    await type(tester, 'Quantity To Sell (Box)', '4');
    await type(tester, 'Purchase price / Kg', '600');
    final perBox = find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          (w.decoration?.hintText ?? '').contains('Pcs') &&
          (w.decoration?.hintText ?? '').contains('Box'),
    );
    await tester.enterText(perBox.first, '10');
    await tester.pump();
    await type(tester, 'Sale price / Box', '400');
    await type(tester, 'Sale price / Pcs', '45');
    expect(textOf(tester, 'Purchase price / Box (auto)'), '300.00');
    expect(textOf(tester, 'Purchase price / Pcs (auto)'), '30.00');
    await save(tester, 'form_box');
    await record(tester);
    final saved = await reload(tester, product.id);
    expect(saved.currentStock, 40);
    expect(saved.unit, 'Pcs');
    expect(saved.packUnit, 'Box');
    expect(saved.packSalesPrice, 400);
    expect(saved.salesPrice, 45);
    expect(saved.purchasePrice, closeTo(30, 1e-9));
    expect(await payable(tester, supplier.localId), closeTo(1200, 1e-6));
    await close(tester);

    await open(tester, saved, supplier);
    await type(tester, 'Quantity Bought (Kg)', '1');
    expect(textOf(tester, 'Quantity To Sell (Box)'), '2');
    await close(tester);
  });

  testWidgets('Stock still counted in Kg is never re-read as Meter', (
    tester,
  ) async {
    final product = await addProduct(tester);
    await tester.runAsync(
      () => products.updateProduct(id: product.id, currentStock: 12),
    );
    final supplier = await addSupplier(tester);
    await open(tester, await reload(tester, product.id), supplier);
    await fillCable(tester);
    expect(find.textContaining('Still Has 12 Kg In Stock'), findsOneWidget);
    await save(tester, 'form_blocked');
    await record(tester);
    final after = await reload(tester, product.id);
    expect(after.unit, 'Kg');
    expect(after.currentStock, 12);
    expect(await payable(tester, supplier.localId), 0);
    await close(tester);
  });

  testWidgets('The purchase cart keeps the unit bought and the exact total', (
    tester,
  ) async {
    final product = await addProduct(tester);
    final supplier = await addSupplier(tester);
    await open(tester, product, supplier, cart: true);
    await fillCable(tester);
    await tester.tap(find.text('Add to cart').last);
    await settle(tester);
    final line = (await tester.runAsync(() => cartResult))!;
    expect((line.displayQty, line.displayUnit), (1.5, 'Kg'));
    expect((line.quantity, line.unit), (100, 'Meter'));
    expect(line.lineTotal, 1050);
    expect(line.purchaseLink!.purchaseUnit, 'Kg');
    expect((await reload(tester, product.id)).currentStock, 0);
    await close(tester);
  });

  testWidgets('Setting off: the form is the old one', (tester) async {
    await PurchaseSettingsService.instance.setDifferentSaleUnit(false);
    final product = await addProduct(tester, salesPrice: 900);
    final supplier = await addSupplier(tester);
    await open(tester, product, supplier);
    for (final label in ['Purchase Unit', 'Sold Unit', 'Also Sell In']) {
      expect(find.text(label), findsNothing);
    }
    expect(find.text('Purchase price / Kg'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a product field added in Purchase Settings is in the open form', (
    tester,
  ) async {
    await PurchaseSettingsService.instance.setDifferentSaleUnit(false);
    final product = await addProduct(tester, salesPrice: 900);
    final supplier = await addSupplier(tester);
    await open(tester, product, supplier);
    await tester.tap(find.byIcon(Icons.settings_rounded).first);
    await settle(tester, 12);
    final add = find.widgetWithText(FilledButton, 'Add Column');
    await tester.ensureVisible(add);
    await tester.tap(add);
    await settle(tester);
    await tester.enterText(
      find.widgetWithText(TextField, 'Column Name *'),
      'Material',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Add'));
    await settle(tester);
    await save(tester, 'settings_custom_field');
    // Shown in the settings at once, also without a cloud answer.
    expect(find.text('Material'), findsOneWidget);
    final column = ProductSettingsService.instance.customColumns.single;
    expect(column.name, 'Material');
    addTearDown(() => ProductSettingsService.instance.deleteColumn(column.id));

    Navigator.of(tester.element(find.text('Material'))).pop();
    await settle(tester, 12);
    expect(find.byType(PurchaseSettingsPage), findsNothing);
    final more = find.text('More details');
    await tester.ensureVisible(more);
    await tester.tap(more);
    await settle(tester);
    final material = find.widgetWithText(TextField, 'Material');
    // With its own editor, so a typed value can be saved.
    expect(tester.widget<TextField>(material).controller, isNotNull);
    await close(tester);
  });

  testWidgets('The switch sits in Purchase Settings and is off by default', (
    tester,
  ) async {
    await PurchaseSettingsService.instance.setDifferentSaleUnit(false);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 1900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepaintBoundary(
        key: shot,
        child: MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: _dark ? ThemeMode.dark : ThemeMode.light,
          home: const PurchaseSettingsPage(),
        ),
      ),
    );
    await settle(tester);
    final title = find.text('Buy In One Unit, Sell In Another');
    await tester.ensureVisible(title);
    await settle(tester);
    await tester.tap(
      find.descendant(
        of: find.ancestor(of: title, matching: find.byType(Row)).first,
        matching: find.byType(Switch),
      ),
    );
    await settle(tester);
    await save(tester, 'settings');
    expect(PurchaseSettingsService.instance.differentSaleUnit, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('purchase_different_sale_unit'), isTrue);
    await close(tester);
  });

  group('A line sold in Feet of cable kept in Meter', () {
    const feet = ProductUomConversion(
      unit: 'Feet',
      factorToStock: 0.3048,
      isSaleUnit: true,
    );
    BillItem line({double count = 10, ProductUomConversion unit = feet}) =>
        BillItem.create(
          id: 'l1',
          productId: 'p1',
          productName: 'Cable',
          sellingPrice: unit.salePriceFrom(15) / unit.factorToStock,
          purchasePrice: 10.5,
          quantity: count * unit.factorToStock,
          unit: 'Meter',
          sellUnit: unit.unit,
          innerUnit: unit.unit,
          baseQtyPerInner: unit.factorToStock,
        );

    test('shows, prices and prints Feet while stock is Meter', () {
      final item = line();
      expect(item.quantity, closeTo(3.048, 1e-9));
      expect(item.displayQuantity, '10 Feet');
      expect(
        billStockLimitMessage(
          localizations: AppLocalizations('English'),
          productName: 'Cable',
          available: 100,
          line: item,
        ),
        contains('328.084 Feet'),
      );
      expect(billItemDisplayQtyText(item), '10');
      expect(displayUnitSellPrice(item), closeTo(4.57, 1e-9));
      expect(item.subtotal, closeTo(45.7, 1e-9));
      expect(baseUnitSellPrice(item, 5), closeTo(5 / 0.3048, 1e-9));
      final printed = PrintBillItem.fromBillItem(item);
      expect(printed.displayQuantity, '10 feet');
      expect(
        printed.printedQuantity * printed.displayRate,
        closeTo(printed.amount, 1e-9),
      );
    });

    test('its own Feet price wins over the Meter price', () {
      const own = ProductUomConversion(
        unit: 'Feet',
        factorToStock: 0.3048,
        salesPrice: 6,
        isSaleUnit: true,
      );
      expect(line(unit: own).subtotal, closeTo(60, 1e-9));
    });

    test('comes back in Feet', () {
      final item = line(count: 2.5);
      expect(ReturnLineQuantity.label(item, item.quantity), '2.5 Feet');
      expect(ReturnLineQuantity.isPack(item), isFalse);
      var back = 0.0;
      for (var i = 0; i < 5; i++) {
        back = ReturnLineQuantity.increase(item, back);
      }
      expect(back, closeTo(item.quantity, 1e-9));
    });

    test('switching the unit starts at one Feet, or what is left', () {
      final one = BillCartSaleUnit.apply(
        currentBaseQty: 5,
        newSellUnit: 'Feet',
        baseUnit: 'Meter',
        itemUnitsPerPack: 1,
        baseSalesPrice: 15,
        innerUnit: 'Feet',
        baseQtyPerInner: 0.3048,
        maxStock: 100,
      );
      expect(one.quantity, 0.3048);
      expect(one.unitsPerPack, 1);
    });

    test('a pack line and a gm line are not linked lines', () {
      BillItem of(String unit, String sell, int pack, double inner) =>
          BillItem.create(
            productId: 'p',
            productName: 'x',
            sellingPrice: 1,
            quantity: 1,
            unit: unit,
            sellUnit: sell,
            unitsPerPack: pack,
            innerUnit: sell,
            baseQtyPerInner: inner,
          );
      expect(of('ml', 'Bottle', 100, 100).linkedUnitFactor, isNull);
      expect(of('Kg', 'gm', 1, 0.001).linkedUnitFactor, isNull);
      expect(of('Meter', 'Meter', 1, 0.3048).linkedUnitFactor, isNull);
    });

    test(
      'checkout takes Meter from stock and the saved bill says Feet',
      () async {
        final product = await products.addProduct(
          name: 'Cable for bill',
          indexNo: 900,
          purchasePrice: 10.5,
          salesPrice: 15,
          unit: 'Meter',
        );
        await PurchaseBatchOfflineController.instance.addBatch(
          productId: 'local_${product.id}',
          productName: product.name,
          companyName: '',
          purchasePrice: 10.5,
          sellingPrice: 15,
          quantity: 100,
        );
        final item = line().copyWith(productId: 'local_${product.id}');
        final result = await InventoryIntegrationService.instance.processBill(
          items: [item],
          totalQuantity: item.quantity,
          totalAmount: item.subtotal,
          finalAmount: item.subtotal,
          paidAmount: item.subtotal,
        );
        expect(result.success, isTrue, reason: result.errorMessage);
        final batch =
            (await PurchaseBatchOfflineController.instance
                    .getBatchesByProductId('local_${product.id}'))
                .single;
        expect(batch.quantityRemaining, closeTo(96.952, 1e-6));
        final stored = (await BillOfflineController.instance.getAllBills())
            .firstWhere(
              (b) => b.items.any((i) => i.productId == 'local_${product.id}'),
            );
        final read = Bill.fromBillEntity(stored).items.single;
        expect(read.displayQuantity, '10 Feet');
        expect(read.subtotal, closeTo(45.7, 1e-9));
      },
    );
  });

  group('What the product remembers', () {
    const link = PurchaseUnitLink(
      purchaseUnit: 'Kg',
      factorToStock: 66,
      purchasePrice: 700,
    );

    test('other units stay while the stock unit stays', () {
      final old = ProductUomConversion.encode(const [
        ProductUomConversion(unit: 'Roll', factorToStock: 90),
        ProductUomConversion(unit: 'Kg', factorToStock: 50),
        ProductUomConversion(
          unit: 'Feet',
          factorToStock: 0.3,
          isSaleUnit: true,
        ),
      ]);
      final out = link.applyTo(
        oldStockUnit: 'Meter',
        stockUnit: 'Meter',
        defaultPurchaseUnit: null,
        uomConversionsJson: old,
      );
      final rows = ProductUomConversion.decode(out.uomConversionsJson);
      expect(
        [for (final r in rows) (r.unit, r.factorToStock)],
        [('Roll', 90), ('Kg', 66)],
      );
      expect(out.defaultPurchaseUnit, 'Kg');
    });

    test('sizes counted in the old stock unit are dropped', () {
      final out = link.applyTo(
        oldStockUnit: 'Pcs',
        stockUnit: 'Meter',
        defaultPurchaseUnit: 'Roll',
        uomConversionsJson: ProductUomConversion.encode(const [
          ProductUomConversion(unit: 'Roll', factorToStock: 90),
        ]),
      );
      expect(
        ProductUomConversion.decode(out.uomConversionsJson).single.unit,
        'Kg',
      );
    });

    test('fixed sizes are known, weight to length is not', () {
      expect(PurchaseUnitLink.knownFactor('Feet', 'Meter'), 0.3048);
      expect(PurchaseUnitLink.knownFactor('Kg', 'Grams'), closeTo(1000, 1e-9));
      expect(PurchaseUnitLink.knownFactor('Kg', 'Meter'), isNull);
    });
  });
}
