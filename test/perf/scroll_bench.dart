// Measures how smoothly the real pages scroll. Not a test: it runs as an app on
// an emulator, with made-up data in its own temporary database and a
// pretend user. Switch the emulator offline first (svc wifi/data disable).
//
//   flutter build apk --profile -t test/perf/scroll_bench.dart
//
// Prints per page: [SCROLL] page | frames | build p50/p90/max | raster ...
import 'dart:io';
import 'dart:ui';

import 'package:c_billing/core/services/local_database.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/app_scroll_behavior.dart';
import 'package:c_billing/features/availability/presentation/pages/availability_page.dart';
import 'package:c_billing/features/billing/offline/controllers/bill_offline_controller.dart';
import 'package:c_billing/features/billing/offline/entities/bill_entity.dart';
import 'package:c_billing/features/billing/presentation/pages/bill_settings_page.dart';
import 'package:c_billing/features/billing/presentation/pages/billing_page.dart';
import 'package:c_billing/features/billing/presentation/pages/bills_list_page.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_offline_controller.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_transaction_offline_controller.dart';
import 'package:c_billing/features/customer/presentation/pages/customer_details_page.dart';
import 'package:c_billing/features/customer/presentation/pages/customer_transactions_page.dart';
import 'package:c_billing/features/customer/presentation/pages/enhanced_customer_page.dart';
import 'package:c_billing/features/dashboard/presentation/pages/flyout_menu.dart';
import 'package:c_billing/features/dashboard/presentation/pages/optimized_dashboard_page.dart';
import 'package:c_billing/features/dashboard/presentation/pages/profile_page.dart';
import 'package:c_billing/features/event_order/domain/entities/event_order.dart';
import 'package:c_billing/features/event_order/offline/controllers/event_order_offline_controller.dart';
import 'package:c_billing/features/event_order/presentation/pages/event_order_list_page.dart';
import 'package:c_billing/features/event_order/presentation/pages/event_order_screen.dart';
import 'package:c_billing/features/expense/offline/controllers/expense_offline_controller.dart';
import 'package:c_billing/features/expense/offline/entities/expense_entity.dart';
import 'package:c_billing/features/expense/presentation/pages/expenses_page.dart';
import 'package:c_billing/features/gst/presentation/pages/gst_module_page.dart';
import 'package:c_billing/features/product/offline/controllers/product_offline_controller.dart';
import 'package:c_billing/features/inventory_management/offline/controllers/purchase_batch_offline_controller.dart';
import 'package:c_billing/features/inventory_management/presentation/pages/enhanced_product_page.dart';
import 'package:c_billing/features/inventory_management/presentation/pages/enhanced_purchase_screen.dart';
import 'package:c_billing/features/inventory_management/presentation/pages/purchase_page.dart';
import 'package:c_billing/features/reports/presentation/pages/unified_reports_page.dart';
import 'package:c_billing/features/shop/presentation/pages/shop_details_page.dart';
import 'package:c_billing/features/supplier/offline/controllers/supplier_offline_controller.dart';
import 'package:c_billing/features/supplier/presentation/pages/enhanced_supplier_page.dart';
import 'package:c_billing/main.dart' as app;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core/firebase_core.dart' show FirebaseApp;
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

const _rows = 250;

// --dart-define="ONLY=gst,profile" measures just these pages, and waits longer
// for content that needs the network to give up first.
const _only = String.fromEnvironment('ONLY');

void _say(String text) => debugPrintSynchronously('[SCROLL] $text');

class _OwnFolder extends PathProviderPlatform {
  _OwnFolder(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
  @override
  Future<String?> getApplicationDocumentsPath() async => path;
  @override
  Future<String?> getApplicationSupportPath() async => path;
  @override
  Future<String?> getApplicationCachePath() async => path;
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
            uid: 'scroll-bench',
            email: 'nobody@example.com',
            isAnonymous: false,
            isEmailVerified: true,
          ),
          providerData: [],
        ),
      );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The pages log a lot; only the results matter here.
  debugPrint = (String? message, {int? wrapWidth}) {};
  FirebaseAuthPlatform.instance = _PretendAuth();
  final temp = await PathProviderPlatform.instance.getTemporaryPath();
  final own = await Directory(temp!).createTemp('scroll_bench');
  PathProviderPlatform.instance = _OwnFolder(own.path);
  runApp(const _Bench());
}

class _Bench extends StatefulWidget {
  const _Bench();
  @override
  State<_Bench> createState() => _BenchState();
}

class _BenchState extends State<_Bench> {
  final _navigator = GlobalKey<NavigatorState>();
  final List<FrameTiming> _frames = [];
  static const _dark = bool.fromEnvironment("DARK");

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addTimingsCallback(_frames.addAll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _seed() async {
    final customers = CustomerOfflineController.instance;
    for (var i = 0; i < _rows; i++) {
      final n = i.toString().padLeft(4, '0');
      final c = await customers.addCustomer(
        name: 'Customer $n',
        mobile: '900000$n',
        address: '12 Market Road, Pune',
      );
      if (i < 40) await _bill('local_${c.id}', 'Customer $n', i);
      if (i == 0) {
        for (var k = 0; k < 60; k++) {
          await _bill('local_${c.id}', 'Customer $n', k);
        }
      }
      await ProductOfflineController.instance.addProduct(
        indexNo: i + 1,
        name: 'Product $n',
        companyName: 'Company ${i % 12}',
        category: 'Category ${i % 7}',
        purchasePrice: 80,
        salesPrice: 120,
        currentStock: 0,
        unit: 'pcs',
        skipDuplicateCheck: true,
      );
      await PurchaseBatchOfflineController.instance.addBatch(
        productId: 'local_${i + 1}',
        productName: 'Product $n',
        companyName: 'Company ${i % 12}',
        purchasePrice: 80,
        sellingPrice: 120,
        quantity: 25,
        supplierName: 'Supplier ${i % 9}',
      );
      if (i >= 100) continue;
      await SupplierOfflineController.instance.addSupplier(
        firstName: 'Supplier',
        lastName: n,
        supplierCode: 'S$n',
        contact: '800000$n',
      );
      await ExpenseOfflineController.instance.addExpense(
        title: 'Expense $n',
        category: ExpenseCategory.values[i % ExpenseCategory.values.length],
        amount: 100.0 + i,
      );
      await EventOrderOfflineController.instance.addEventOrder(
        orderType: OrderType.values.first,
        customerName: 'Customer $n',
        orderName: 'Order $n',
        eventDate: DateTime.now().add(Duration(days: i)),
        eventCharges: 500,
      );
    }
  }

  Future<void> _bill(String customerId, String name, int i) async {
    final bill = await BillOfflineController.instance.addBill(
      customerId: customerId,
      customerName: name,
      items: [
        for (var k = 0; k < 3; k++)
          BillItemEmbedded(
            itemId: 'i$k',
            productId: 'local_${k + 1}',
            productName: 'Product $k',
            sellingPrice: 120,
            purchasePrice: 80,
            quantity: 2,
            subtotal: 240,
          ),
      ],
      totalQuantity: 6,
      totalAmount: 720,
      finalAmount: 720,
      paymentStatus: BillPaymentStatus.pending,
      pendingAmount: 720,
    );
    await CustomerTransactionOfflineController.instance.addBillTransaction(
      customerId: customerId,
      customerName: name,
      amount: 720,
      billId: 'local_${bill.id}',
    );
  }

  Future<void> _run() async {
    try {
      await app.initializeServices();
      await _seed();
    } catch (e, s) {
      _say('SEED FAILED $e\n$s');
      return;
    }
    final db = LocalDatabase.instance.db;
    _say('db ready ${db.schemaVersion}');
    final pages = <String, Widget Function()>{
      'home': () => const OptimizedDashboardPage(),
      'billing': () => const BillingPage(isEmbedded: true),
      'bills': () => const BillsListPage(),
      'customers': () => const EnhancedCustomerPage(),
      'customer ledger': () => const CustomerTransactionsPage(
        customerId: 'local_1',
        customerLocalId: '1',
        customerName: 'Customer 0000',
        customerContact: '9000000000',
        currentPendingAmount: 720,
      ),
      'customer details': () =>
          const CustomerDetailsPage(customerId: 'local_1', customerLocalId: '1'),
      'suppliers': () => const EnhancedSupplierPage(),
      'products': () => const EnhancedProductPage(),
      'purchases': () => const EnhancedPurchaseScreen(),
      'add purchase': () => const PurchasePage(),
      'stock': () => const AvailabilityPage(),
      'orders': () => const EventOrderListPage(),
      'new order': () => const EventOrderScreen(),
      'expenses': () => const ExpensesPage(),
      'reports': () => const UnifiedReportsPage(),
      'gst': () => const GstModulePage(),
      'bill settings': () => const BillSettingsPage(),
      'shop details': () => const ShopDetailsPage(),
      'profile': () => const ProfilePage(),
      'menu': () => const FlyoutMenu(),
    };
    for (final entry in pages.entries) {
      if (_only.isNotEmpty && !_only.split(',').contains(entry.key)) continue;
      await _measure(entry.key, entry.value());
    }
    _say('DONE');
  }

  Future<void> _measure(String name, Widget page) async {
    final navigator = _navigator.currentState!;
    navigator.push(
      PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => page,
      ),
    );
    await Future<void>.delayed(
      Duration(milliseconds: _only.isEmpty ? 2500 : 14000),
    );

    // What the page does while nobody touches it.
    _frames.clear();
    await Future<void>.delayed(const Duration(milliseconds: 1000));
    final idle = _frames.length;

    ScrollableState? target;
    void visit(Element element) {
      final widget = element.widget;
      if (widget is Offstage && widget.offstage) return;
      if (element is StatefulElement && element.state is ScrollableState) {
        final state = element.state as ScrollableState;
        if (state.axisDirection == AxisDirection.down &&
            state.position.hasContentDimensions &&
            state.position.maxScrollExtent > 40 &&
            (target == null ||
                state.position.viewportDimension >=
                    target!.position.viewportDimension) &&
            (ModalRoute.of(element)?.isCurrent ?? true)) {
          target = state;
        }
      }
      element.visitChildren(visit);
    }

    navigator.context.visitChildElements(visit);
    final position = target?.position;
    if (position == null) {
      _say('$name | ${_navigator.currentState!.canPop() ? 'open' : 'closed itself'}, nothing to scroll | idle frames $idle');
    } else {
      _frames.clear();
      final reach = position.maxScrollExtent.clamp(0.0, 6000.0);
      await position.animateTo(
        reach,
        duration: const Duration(milliseconds: 1500),
        curve: Curves.easeInOut,
      );
      await position.animateTo(
        0,
        duration: const Duration(milliseconds: 1000),
        curve: Curves.easeInOut,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
      String stats(Duration Function(FrameTiming) part) {
        final ms = [for (final f in _frames) part(f).inMicroseconds / 1000]
          ..sort();
        if (ms.isEmpty) return '-';
        String at(double q) =>
            ms[((ms.length - 1) * q).round()].toStringAsFixed(1);
        return '${at(0.5)}/${at(0.9)}/${at(1)}';
      }

      _say(
        '$name | ${_frames.length} frames over ${reach.round()} px | '
        'build ${stats((f) => f.buildDuration)} | '
        'raster ${stats((f) => f.rasterDuration)} | idle frames $idle',
      );
    }
    navigator.popUntil((route) => route.isFirst);
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: _navigator,
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode: _dark ? ThemeMode.dark : ThemeMode.light,
    scrollBehavior: const AppScrollBehavior(),
    builder: (context, child) {
      final media = MediaQuery.of(context);
      return MediaQuery(
        data: media.copyWith(textScaler: AppTheme.uiTextScaler(media.textScaler)),
        child: child!,
      );
    },
    home: const Scaffold(body: Center(child: Text('Scroll check'))),
  );
}
