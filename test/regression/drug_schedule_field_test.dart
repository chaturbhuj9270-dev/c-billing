// Medical shops choose the drug schedule (H / H1 / X) while adding a product
// from Add Purchase and on the purchase form. Feature: pharmacy-medical-shop.
//   Pictures: flutter test … --dart-define=OUT=/some/folder
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:c_billing/core/services/gst_settings_service.dart';
import 'package:c_billing/core/services/inventory_integration_service.dart';
import 'package:c_billing/core/services/local_database.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/domain/entities/bill_item.dart';
import 'package:c_billing/features/billing/domain/utils/bill_processable_item.dart';
import 'package:c_billing/features/billing/domain/utils/schedule_h1_register.dart';
import 'package:c_billing/features/inventory_management/domain/entities/product.dart';
import 'package:c_billing/features/inventory_management/presentation/pages/purchase_page.dart';
import 'package:c_billing/features/product/offline/controllers/product_offline_controller.dart';
import 'package:c_billing/features/product/offline/entities/product_entity.dart';
import 'package:c_billing/features/shop/data/repositories/shop_repository.dart';
import 'package:c_billing/features/shop/domain/entities/shop.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  late Directory dir;
  late Map<String, dynamic> supplier;
  final shot = GlobalKey();
  final products = ProductOfflineController.instance;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('drug_schedule');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => dir.path,
        );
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
    await GstSettingsService.instance.setAutoApplyGst(false);
    final s = await SupplierOfflineController.instance.addSupplier(
      firstName: 'Med',
      lastName: 'House',
      supplierCode: 'M1',
      contact: '8000000001',
    );
    supplier = {'id': 'local_${s.id}', 'fullName': 'Med House'};
  });
  tearDownAll(() async {
    ShopRepository.debugShop = null;
    await LocalDatabase.instance.close();
    await dir.delete(recursive: true);
  });

  Future<void> settle(WidgetTester tester, [int times = 10]) async {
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

  Future<void> open(WidgetTester tester, {required bool medical}) async {
    ShopRepository.debugShop = Shop.empty.copyWith(isPharmacy: medical);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 1900);
    addTearDown(tester.view.reset);
    final report = FlutterError.onError!;
    FlutterError.onError = (d) {
      if (!d.exceptionAsString().startsWith('ListTile background')) report(d);
    };
    addTearDown(() => FlutterError.onError = report);
    await tester.pumpWidget(
      RepaintBoundary(
        key: shot,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: PurchasePage(lockedSupplier: supplier),
        ),
      ),
    );
    await settle(tester, 12);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 61));
  }

  Future<void> openAddProduct(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Add product'));
    await settle(tester);
    expect(find.text('Add New Product'), findsOneWidget);
  }

  Future<ProductEntity> named(WidgetTester tester, String name) async =>
      (await tester.runAsync(
        () => products.getAllProducts(),
      ))!.firstWhere((p) => p.name == name);

  Future<void> type(WidgetTester tester, String label, String text) async {
    await tester.enterText(
      find
          .descendant(
            of: find
                .ancestor(of: find.text(label), matching: find.byType(Column))
                .first,
            matching: find.byType(TextField),
          )
          .first,
      text,
    );
    await tester.pump();
  }

  testWidgets(
    'a medical shop adds an H1 medicine and it reaches the register',
    (tester) async {
      await open(tester, medical: true);
      await openAddProduct(tester);
      await tester.enterText(find.byType(TextField).last, 'Alprazolam');
      await settle(tester, 2);
      await tester.tap(find.text('H1').last);
      await settle(tester, 3);
      await save(tester, 'add_product');
      await tester.tap(find.text('Add Product').last);
      await settle(tester, 14);
      var medicine = await named(tester, 'Alprazolam');
      expect(medicine.drugSchedule, 'H1');

      // The new medicine is selected, and the form shows its schedule.
      final h1 = find.widgetWithText(ChoiceChip, 'H1');
      expect(tester.widget<ChoiceChip>(h1).selected, isTrue);
      await save(tester, 'purchase');

      // Changed on the purchase form: saved with the purchase, not before.
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'X'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'X'));
      await settle(tester, 2);
      expect((await named(tester, 'Alprazolam')).drugSchedule, 'H1');
      await type(tester, 'Purchase Quantity', '10');
      await type(tester, 'Purchase price / Item', '5');
      await type(tester, 'Sale price / Item', '9');
      await tester.tap(find.text('Record Purchase').last);
      await settle(tester, 20);
      medicine = await named(tester, 'Alprazolam');
      expect(medicine.drugSchedule, 'X');
      expect(medicine.currentStock, 10);
      expect(medicine.salesPrice, 9);
      await close(tester);

      final product = Product.fromProductEntity(medicine);
      final sold = (await tester.runAsync(
        () => InventoryIntegrationService.instance.processBill(
          items: [
            BillProcessableItem.fromCartLine(
              cartItem: BillItem(
                id: 'line',
                billId: '',
                productId: product.id,
                productName: product.name,
                sellingPrice: 9,
                quantity: 2,
                subtotal: 18,
              ),
              batches: const [],
              products: [product],
            ),
          ],
          totalQuantity: 2,
          totalAmount: 18,
          finalAmount: 18,
          patientName: 'Asha',
          rxNumber: 'RX7',
          doctorName: 'Rao',
        ),
      ))!;
      final row = ScheduleH1Register.fromBills([
        Bill.fromBillEntity(sold.billEntity!),
      ]).single;
      expect(
        (row.productName, row.quantity, row.drugSchedule, row.patientName),
        ('Alprazolam', 2, 'X', 'Asha'),
      );
    },
  );

  testWidgets('other shops do not see the drug schedule', (tester) async {
    await open(tester, medical: false);
    await openAddProduct(tester);
    expect(find.text('Drug Schedule'), findsNothing);
    await tester.enterText(find.byType(TextField).last, 'Soap');
    await settle(tester, 2);
    await tester.tap(find.text('Add Product').last);
    await settle(tester, 14);
    expect((await named(tester, 'Soap')).drugSchedule, isNull);
    expect(find.text('Drug Schedule'), findsNothing);
    await close(tester);
  });

  test('other product changes keep the schedule; None clears it', () async {
    final p = await products.addProduct(
      name: 'Tramadol',
      purchasePrice: 1,
      salesPrice: 2,
      drugSchedule: 'H1',
    );
    await products.updateProduct(id: p.id, salesPrice: 3);
    expect((await products.getProductById(p.id))!.drugSchedule, 'H1');
    await products.updateProduct(id: p.id, updateDrugSchedule: true);
    final cleared = (await products.getProductById(p.id))!;
    expect(cleared.drugSchedule, isNull);
    expect(cleared.salesPrice, 3);
  });
}
