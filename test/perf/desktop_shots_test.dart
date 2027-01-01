// Pictures of the desktop / web shell with made-up data, for a design review.
//   flutter test test/perf/desktop_shots_test.dart --dart-define=OUT=/some/folder
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/core/services/local_database.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/features/billing/presentation/pages/bill_settings_page.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_offline_controller.dart';
import 'package:c_billing/features/dashboard/presentation/pages/optimized_dashboard_page.dart';
import 'package:c_billing/features/dashboard/presentation/pages/web_shell.dart';
import 'package:c_billing/features/event_order/domain/entities/event_order.dart';
import 'package:c_billing/features/event_order/offline/controllers/event_order_offline_controller.dart';
import 'package:c_billing/features/inventory_management/offline/controllers/purchase_batch_offline_controller.dart';
import 'package:c_billing/features/shop/data/repositories/shop_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:c_billing/features/product/offline/controllers/product_offline_controller.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _out = String.fromEnvironment('OUT');
const _dark = bool.fromEnvironment('DARK');
const _only = String.fromEnvironment('ONLY');
final _accent = AppAccentPaletteX.fromStorage(
  const String.fromEnvironment('ACCENT'),
);

// A shop document without a server, so the medical fields show.
// ignore_for_file: subtype_of_sealed_class
typedef _Json = Map<String, dynamic>;

class _ShopStore extends Fake implements FirebaseFirestore {
  @override
  CollectionReference<_Json> collection(String path) => _ShopCollection();
}

class _ShopCollection extends Fake implements CollectionReference<_Json> {
  @override
  DocumentReference<_Json> doc([String? path]) => _ShopRef();
}

class _ShopRef extends Fake implements DocumentReference<_Json> {
  @override
  CollectionReference<_Json> collection(String path) => _ShopCollection();
  @override
  Future<DocumentSnapshot<_Json>> get([GetOptions? options]) async =>
      _ShopSnapshot();
}

class _ShopSnapshot extends Fake implements DocumentSnapshot<_Json> {
  @override
  bool get exists => true;
  @override
  _Json data() => {
    'shopName': 'Sample Medical',
    'shopType': 'medical',
    'isPharmacy': true,
  };
}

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
            uid: 'desktop-shots',
            email: 'nobody@example.com',
            isAnonymous: false,
            isEmailVerified: true,
          ),
          providerData: [],
        ),
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  late Directory dir;
  final shot = GlobalKey();

  // The four medicines of the design.
  Future<void> addMedicines() async {
    const lines = [
      ('Paracetamol 650 mg, 15 tablets', 30.0, 'PC2417', 2028, 8),
      ('Pantoprazole 40 mg, 10 tablets', 95.0, 'PN1182', 2028, 11),
      ('ORS sachet, orange', 20.0, 'OR0954', 2029, 5),
      ('Cetirizine 10 mg, 10 tablets', 15.0, 'CZ0731', 0, 0),
    ];
    for (final (i, line) in lines.indexed) {
      final (name, price, batch, year, month) = line;
      final product = await ProductOfflineController.instance.addProduct(
        name: name,
        indexNo: 101 + i,
        purchasePrice: 10,
        salesPrice: price,
        unit: 'pcs',
        mrp: price,
      );
      await PurchaseBatchOfflineController.instance.addBatch(
        productId: 'local_${product.id}',
        productName: name,
        companyName: '',
        purchasePrice: 10,
        sellingPrice: price,
        quantity: 50,
        batchNumber: batch,
        expiryDate: year == 0
            ? DateTime.now().add(const Duration(days: 60))
            : DateTime(year, month, 28),
      );
    }
  }

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('desktop_shots');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => dir.path,
    );
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final family in manifest) {
      final loader = FontLoader(family['family'] as String);
      for (final font in family['fonts'] as List) {
        loader.addFont(rootBundle.load(font['asset'] as String));
      }
      await loader.load();
    }
    FirebaseAuthPlatform.instance = _PretendAuth();
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (_) async => ['wifi'],
    );
    await Firebase.initializeApp();
    await LocalDatabase.instance.initialize();
    for (var i = 1; i <= 14; i++) {
      await CustomerOfflineController.instance.addCustomer(
        name: 'Customer $i',
        mobile: '90000000${i.toString().padLeft(2, '0')}',
        address: '12 Market Road, Pune',
      );
      await ProductOfflineController.instance.addProduct(
        name: 'Product $i',
        companyName: 'Acme',
        category: 'General',
        indexNo: i,
        purchasePrice: 80,
        salesPrice: 120,
        currentStock: 20,
        unit: 'Piece',
      );
    }
    await addMedicines();
    for (var i = 1; i <= 2; i++) {
      await EventOrderOfflineController.instance.addEventOrder(
        orderType: OrderType.salesOrder,
        customerId: 'local_$i',
        customerName: 'Customer $i',
        customerContact: '900000000$i',
        orderName: 'Order $i',
        eventDate: DateTime.now().add(Duration(days: i)),
      );
    }
    await ShopRepository(firestore: _ShopStore()).getShopDetails();
  });
  tearDownAll(() async {
    await LocalDatabase.instance.close();
    await dir.delete(recursive: true);
  });

  Future<void> settle(WidgetTester tester, [int times = 14]) async {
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
      final image = await boundary.toImage();
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$_out/$name.png').writeAsBytes(png!.buffer.asUint8List());
    });
  }

  testWidgets('shell', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    // Real soft shadows instead of the solid blocks of tests.
    debugDisableShadows = false;
    final errors = <String>{};
    final old = FlutterError.onError;
    FlutterError.onError = (d) =>
        errors.add(d.toString().split('\n').take(12).join('\n'));
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final navigator = GlobalKey<NavigatorState>();

    Future<void> start(Size size) async {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        RepaintBoundary(
          key: shot,
          child: MaterialApp(
            navigatorKey: navigator,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightFor(BrandAccent.forPalette(_accent)),
            darkTheme: AppTheme.dark,
            themeMode: _dark ? ThemeMode.dark : ThemeMode.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: AppTheme.uiTextScaler(TextScaler.noScaling),
              ),
              child: child!,
            ),
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (_) => const Text('other route'),
            ),
            home: const OptimizedDashboardPage(),
          ),
        ),
      );
      await settle(tester);
    }

    final tag = _dark ? 'dark_' : '';
    bool want(String n) => _only.isEmpty || _only.split(',').contains(n);
    await start(const Size(1440, 900));
    // The tour question would cover the pages.
    final later = find.text('Later');
    for (var i = 0; i < 30 && later.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    if (later.evaluate().isNotEmpty) {
      await tester.tap(later);
      await settle(tester);
    }
    const panes = {
      'dashboard': WebShell.dashboard,
      'customers': WebShell.customers,
      'stock': WebShell.availability,
      'purchase': WebShell.purchase,
      'invoices': WebShell.invoices,
      'products': WebShell.products,
      'suppliers': WebShell.suppliers,
      'expenses': WebShell.expenses,
      'reports': WebShell.reports,
      'gst': WebShell.gst,
      'shop': WebShell.shop,
      'profile': WebShell.profile,
      'orders': WebShell.events,
      'quotations': WebShell.quotations,
      'companies': WebShell.companies,
      'barcode': WebShell.barcode,
      'purchase_return': WebShell.purchaseReturn,
      'employees': WebShell.employees,
    };
    if (want('billing')) {
      WebShell.open(WebShell.billing);
      await settle(tester);
      await save(tester, '${tag}billing_empty');
      for (final (code, more) in const [
        ('101', 1),
        ('Pantoprazole 40 mg, 10 tablets', 0),
        ('103', 1),
        ('104', 0),
      ]) {
        await tester.enterText(find.byType(TextField).first, code);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await settle(tester, 8);
        final add = find.textContaining('Add to Bill');
        if (add.evaluate().isEmpty) await save(tester, '${tag}add_$code');
        await tester.tap(add.last);
        await settle(tester, 8);
        for (var i = 0; i < more; i++) {
          await tester.tap(find.byIcon(Icons.add_rounded).last);
          await settle(tester, 2);
        }
      }
      await tester.enterText(
        find.byKey(const ValueKey('cash-received')),
        '500',
      );
      await settle(tester, 6);
      await save(tester, '${tag}billing');
      await tester.tap(find.byTooltip('Collapse Menu'));
      await settle(tester, 6);
      await save(tester, '${tag}billing_collapsed');
      await tester.tap(find.byTooltip('Expand Menu'));
      await settle(tester, 6);
      await tester.tap(find.text('+ Discount'));
      await settle(tester, 3);
      await tester.tap(find.text('10%'));
      await tester.tap(find.text('Partial'));
      await settle(tester);
      await save(tester, '${tag}billing_partial_picker');
      await tester.tap(find.textContaining(RegExp(r'^Customer \d+$')).first);
      await settle(tester, 8);
      await tester.enterText(
        find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.hintText == '0.00',
        ),
        '100',
      );
      await settle(tester, 4);
      await save(tester, '${tag}billing_partial');
      await tester.tap(find.text('Full').first);
      await settle(tester, 3);
    }
    for (final e in panes.entries) {
      if (!want(e.key)) continue;
      WebShell.open(e.value);
      await settle(tester);
      await save(tester, '$tag${e.key}');
    }
    if (want('settings')) {
      WebShell.open(WebShell.billing);
      await settle(tester, 4);
      showAppPage<void>(navigator.currentContext!, const BillSettingsPage());
      await settle(tester);
      await save(tester, '${tag}drawer_bill_settings');
      navigator.currentState!.pop();
      await settle(tester, 6);
    }
    if (want('menu')) {
      await tester.tap(find.byKey(const ValueKey('web-account-menu')));
      await settle(tester);
      await save(tester, '${tag}menu');
      for (final label in ['Theme', 'Language']) {
        final item = find.text(label);
        if (item.evaluate().isEmpty) continue;
        await tester.ensureVisible(item.first);
        await tester.tap(item.first, warnIfMissed: false);
        await settle(tester);
        await save(tester, '${tag}drawer_${label.toLowerCase()}');
        navigator.currentState!.pop();
        await settle(tester, 6);
        await tester.tap(find.byKey(const ValueKey('web-account-menu')));
        await settle(tester, 8);
      }
      navigator.currentState!.pop();
      await settle(tester, 4);
    }
    if (want('small')) {
      tester.view.physicalSize = const Size(1024, 700);
      WebShell.open(WebShell.billing);
      await settle(tester);
      await save(tester, '${tag}small_billing');
      tester.view.physicalSize = const Size(820, 700);
      WebShell.open(WebShell.dashboard);
      await settle(tester);
      await save(tester, '${tag}small_dashboard');
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 61));
    FlutterError.onError = old;
    debugDefaultTargetPlatformOverride = null;
    debugDisableShadows = true;
    // ignore: avoid_print
    print('LAYOUT ERRORS ${errors.length}\n${errors.join('\n---\n')}');
  });
}
