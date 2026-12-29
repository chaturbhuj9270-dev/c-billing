// Shared start of the app tour tests: the real app with one of everything.
import 'dart:io';

import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/services/local_database.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/features/app_tour/app_tour.dart';
import 'package:c_billing/features/app_tour/tour_badge.dart';
import 'package:c_billing/features/billing/offline/controllers/bill_offline_controller.dart';
import 'package:c_billing/features/billing/offline/entities/bill_entity.dart';
import 'package:c_billing/features/company/offline/controllers/company_offline_controller.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_offline_controller.dart';
import 'package:c_billing/features/dashboard/presentation/pages/optimized_dashboard_page.dart';
import 'package:c_billing/features/event_order/domain/entities/event_order.dart';
import 'package:c_billing/features/event_order/offline/controllers/event_order_offline_controller.dart';
import 'package:c_billing/features/expense/offline/controllers/expense_offline_controller.dart';
import 'package:c_billing/features/expense/offline/entities/expense_entity.dart';
import 'package:c_billing/features/inventory_management/offline/controllers/purchase_batch_offline_controller.dart';
import 'package:c_billing/features/product/offline/controllers/product_offline_controller.dart';
import 'package:c_billing/features/supplier/offline/controllers/supplier_offline_controller.dart';
import 'package:drift/drift.dart' show TableInfo;
// ignore: depend_on_referenced_packages
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const kPhone = Size(390, 844);
const kDesktop = Size(1440, 900);

final shot = GlobalKey();
late Directory _dir;

class _PretendAuth extends FirebaseAuthPlatform {
  @override
  FirebaseAuthPlatform delegateFor({required FirebaseApp app}) => this;
  @override
  FirebaseAuthPlatform setInitialValues({
    PigeonUserDetails? currentUser,
    String? languageCode,
  }) => this;
  @override
  late final UserPlatform? currentUser = _PretendUser(this);
  @override
  Stream<UserPlatform?> authStateChanges() => Stream.value(currentUser);
  @override
  Stream<UserPlatform?> idTokenChanges() => Stream.value(currentUser);
  @override
  Stream<UserPlatform?> userChanges() => Stream.value(currentUser);
}

class _PretendMultiFactor extends MultiFactorPlatform {
  _PretendMultiFactor(super.auth);
}

class _PretendUser extends UserPlatform {
  _PretendUser(FirebaseAuthPlatform auth)
    : super(
        auth,
        _PretendMultiFactor(auth),
        PigeonUserDetails(
          userInfo: PigeonUserInfo(
            uid: 'tour-test',
            email: 'nobody@example.com',
            isAnonymous: false,
            isEmailVerified: true,
          ),
          providerData: [],
        ),
      );
}

/// One of everything, so that lists, details and menus can be opened.
Future<void> startShop() async {
  setupFirebaseCoreMocks();
  SharedPreferences.setMockInitialValues({});
  _dir = await Directory.systemTemp.createTemp('app_tour');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    (_) async => _dir.path,
  );
  messenger.setMockMethodCallHandler(
    const MethodChannel('dev.fluttercommunity.plus/connectivity'),
    (_) async => ['wifi'],
  );
  messenger.setMockMethodCallHandler(
    const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
    (_) async => null,
  );
  for (final channel in [
    'dev.steenbakker.mobile_scanner/scanner/method',
    'dev.steenbakker.mobile_scanner/scanner/event',
    'dev.steenbakker.mobile_scanner/scanner/deviceOrientation',
    'plugins.flutter.io/local_auth',
    'plugins.it_nomads.com/flutter_secure_storage',
    'plugins.flutter.io/url_launcher',
    'plugins.flutter.io/image_picker',
    'miguelruivo.flutter.plugins.filepicker',
    'net.nfet.printing',
  ]) {
    messenger.setMockMethodCallHandler(
      MethodChannel(channel),
      (_) async => null,
    );
  }
  // No Bluetooth here, so a printer scan stops at once.
  messenger.setMockMethodCallHandler(
    const MethodChannel('flutter_blue_plus/methods'),
    (_) async => throw PlatformException(code: 'off'),
  );
  final poppins = FontLoader('Poppins');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    poppins.addFont(
      rootBundle.load('assets/fonts/poppins/poppins/Poppins-$weight.ttf'),
    );
  }
  await poppins.load();
  FirebaseAuthPlatform.instance = _PretendAuth();
  await Firebase.initializeApp();
  await LocalDatabase.instance.initialize();
  final company = await CompanyOfflineController.instance.addCompany(
    companyName: 'Acme',
    companyCode: 'AC',
  );
  final supplier = await SupplierOfflineController.instance.addSupplier(
    firstName: 'Sunil',
    supplierCode: 'S1',
    contact: '9000000020',
  );
  for (var i = 1; i <= 3; i++) {
    final product = await ProductOfflineController.instance.addProduct(
      name: 'Product $i',
      companyName: company.companyName,
      indexNo: i,
      purchasePrice: 80,
      salesPrice: 120,
      unit: 'pcs',
    );
    for (final batch in ['B1', 'B2']) {
      await PurchaseBatchOfflineController.instance.addBatch(
        productId: 'local_${product.id}',
        productName: product.name,
        companyName: 'Acme',
        supplierId: 'local_${supplier.id}',
        supplierName: 'Sunil',
        purchasePrice: 80,
        sellingPrice: 120,
        quantity: 20,
        batchNumber: batch,
        expiryDate: DateTime.now().add(const Duration(days: 400)),
      );
    }
  }
  final customer = await CustomerOfflineController.instance.addCustomer(
    name: 'Asha',
    mobile: '9000000001',
    address: '12 Market Road',
  );
  await BillOfflineController.instance.addBill(
    customerId: 'local_${customer.id}',
    customerName: 'Asha',
    customerContact: '9000000001',
    items: [
      BillItemEmbedded(
        itemId: 'line1',
        productId: 'local_1',
        productName: 'Product 1',
        purchasePrice: 80,
        sellingPrice: 120,
        quantity: 2,
        subtotal: 240,
        unit: 'pcs',
      ),
    ],
    totalQuantity: 2,
    totalAmount: 240,
    finalAmount: 240,
    paymentStatus: BillPaymentStatus.partiallyPaid,
    paidAmount: 100,
    pendingAmount: 140,
  );
  await ExpenseOfflineController.instance.addExpense(
    title: 'Rent',
    category: ExpenseCategory.values.first,
    amount: 500,
  );
  await EventOrderOfflineController.instance.addEventOrder(
    orderType: OrderType.salesOrder,
    customerId: 'local_${customer.id}',
    customerName: 'Asha',
    customerContact: '9000000001',
    orderName: 'Order for Asha',
    eventDate: DateTime.now().add(const Duration(days: 3)),
  );
}

/// Only needed for pictures.
Future<void> loadIcons() async {
  for (final (family, file) in [
    ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    (
      'packages/cupertino_icons/CupertinoIcons',
      'packages/cupertino_icons/assets/CupertinoIcons.ttf',
    ),
  ]) {
    await (FontLoader(family)..addFont(rootBundle.load(file))).load();
  }
}

Future<void> endShop() async {
  await LocalDatabase.instance.close();
  await _dir.delete(recursive: true);
}

Future<void> settle(WidgetTester tester, [int times = 12]) async {
  for (var i = 0; i < times; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 2)),
    );
    await tester.pump(const Duration(milliseconds: 90));
  }
}

/// Every row of every table.
Future<Map<String, String>> allData(
  WidgetTester tester,
) async => (await tester.runAsync(() async {
  final db = LocalDatabase.instance.db;
  return {
    for (final table in db.allTables)
      (table as TableInfo).actualTableName:
          (await db
                  .customSelect(
                    'SELECT * FROM "${(table as TableInfo).actualTableName}"',
                  )
                  .get())
              .map((row) => row.data)
              .toString(),
  };
}))!;

Future<void> openApp(
  WidgetTester tester, {
  required bool phone,
  Size? size,
  List<String> marks = const ['welcomed'],
  bool still = true,
  String language = 'English',
  bool dark = false,
}) async {
  SharedPreferences.setMockInitialValues({
    AppTour.storeKey(null): marks,
    'selected_language': language,
  });
  AppTour.instance.forgetForTest();
  await LanguageService.instance.init();
  tester.view.physicalSize = size ?? (phone ? kPhone : kDesktop);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final badge = TourBadgeObserver();
  addTearDown(badge.dispose);
  await tester.pumpWidget(
    RepaintBoundary(
      key: shot,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        navigatorObservers: [badge],
        theme: dark ? AppTheme.dark : AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: still),
          child: child!,
        ),
        home: const OptimizedDashboardPage(),
      ),
    ),
  );
  await settle(tester);
}

Future<void> closeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 61));
}
