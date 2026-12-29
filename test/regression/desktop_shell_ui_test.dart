// Desktop / web shell: menu bar, page tools and side drawers.
// Feature: desktop-web-shell. Phones must keep their own chrome.
import 'dart:io';

import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/common_widgets/desktop_drawer_scope.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/local_database.dart';
import 'package:c_billing/features/app_tour/app_tour.dart';
import 'package:c_billing/features/dashboard/presentation/pages/flyout_menu.dart';
import 'package:c_billing/features/dashboard/presentation/pages/optimized_dashboard_page.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  const desktop = TargetPlatformVariant({
    TargetPlatform.macOS,
    TargetPlatform.windows,
  });
  const phone = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
  });
  final close = find.byIcon(Icons.close_rounded);

  Future<BuildContext> host(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('page'))),
    );
    return tester.element(find.text('page'));
  }

  Widget settingsPage(BuildContext context) => Scaffold(
    body: Column(
      children: [
        AppTopBar(
          title: 'Settings',
          onBack: () => Navigator.pop(context, true),
        ),
      ],
    ),
  );

  testWidgets('a page drawer has one X that does what Back did', (
    tester,
  ) async {
    final context = await host(tester, const Size(1280, 800));
    final result = showAppPage<bool>(context, Builder(builder: settingsPage));
    await tester.pumpAndSettle();
    expect(close, findsOneWidget);
    expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(await result, isTrue);
  }, variant: desktop);

  testWidgets('form and plain drawers have exactly one X', (tester) async {
    final context = await host(tester, const Size(1280, 800));
    showAppFormSheet<void>(
      context: context,
      builder: (_, controller) => AppFormSheetScaffold(
        icon: Icons.add,
        title: 'Add',
        scrollController: controller,
        body: const Text('form'),
      ),
    );
    await tester.pumpAndSettle();
    expect(close, findsOneWidget);
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(find.text('form'), findsNothing);

    showAppBottomSheet<void>(
      context: context,
      builder: (_) => const Text('plain'),
    );
    await tester.pumpAndSettle();
    expect(close, findsOneWidget);
    // Escape closes a drawer too.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('plain'), findsNothing);
  }, variant: desktop);

  testWidgets('phones keep the back arrow and bottom sheets', (tester) async {
    final context = await host(tester, const Size(390, 844));
    showAppPage<bool>(context, Builder(builder: settingsPage));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
    expect(close, findsNothing);
    expect(find.byType(DesktopDrawerScope), findsNothing);
  }, variant: phone);

  test('menu texts exist in all three languages', () {
    for (final lang in ['English', 'Hindi', 'Marathi']) {
      final t = AppLocalizations.of(lang);
      for (final text in [
        t.navPurchasing,
        t.navBusiness,
        t.newBillTitle,
        t.billSearchHint,
        t.addItemAction,
        t.clearItemsAction,
        t.scanFirstItem,
        t.scannerReady,
        t.findExistingCustomer,
        t.prescriptionTitle,
        t.billSummaryTitle,
        t.serviceChargeAction,
        t.cashReceivedLabel,
        t.changeToReturn,
        t.cashStillDue,
        t.addItemToPrint,
        t.printBillAction,
        t.showPaymentQr,
        t.collapseMenu,
        t.expandMenu,
        t.accountMenu,
        t.employees,
        t.manageStaffAccess,
        t.addExpense,
        t.addEmployee,
        t.reportsForEveryModule,
      ]) {
        expect(text, isNotEmpty);
      }
    }
  });

  group('shell', () {
    late Directory dir;
    setUpAll(() async {
      SharedPreferences.setMockInitialValues({
        // The welcome of the app tour was already answered.
        AppTour.storeKey(null): ['welcomed'],
      });
      dir = await Directory.systemTemp.createTemp('desktop_shell');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => dir.path,
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity'),
        (_) async => ['wifi'],
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
        (_) async => null,
      );
      FirebaseAuthPlatform.instance = _PretendAuth();
      final poppins = FontLoader('Poppins');
      for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
        poppins.addFont(
          rootBundle.load('assets/fonts/poppins/poppins/Poppins-$weight.ttf'),
        );
      }
      await poppins.load();
      await Firebase.initializeApp();
      await LocalDatabase.instance.initialize();
    });
    tearDownAll(() async {
      await LocalDatabase.instance.close();
      await dir.delete(recursive: true);
    });

    testWidgets(
      'menu fits, page tools sit in the heading, account opens',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        Future<void> settle() async {
          for (var i = 0; i < 12; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)),
            );
            await tester.pump(const Duration(milliseconds: 90));
          }
        }

        await tester.pumpWidget(
          const MaterialApp(home: OptimizedDashboardPage()),
        );
        await settle();
        for (final label in [
          'Dashboard',
          'Invoices',
          'Expenses',
          'Employees',
        ]) {
          expect(find.text(label).hitTestable(), findsOneWidget, reason: label);
        }
        // Billing is the first section: download, settings, report settings.
        expect(find.text('New bill'), findsOneWidget);
        expect(find.text('Bill summary'), findsOneWidget);
        for (final tip in ['Download', 'Settings', 'Report Settings']) {
          expect(
            find.byTooltip(tip).hitTestable(),
            findsOneWidget,
            reason: tip,
          );
        }
        // A misspelt name is not wiped while typing; an unknown code is.
        final search = find.byType(TextField).first;
        String typed() => tester.widget<TextField>(search).controller!.text;
        await tester.enterText(search, 'parasetamol');
        await settle();
        expect(typed(), 'parasetamol');
        await tester.enterText(search, '8901234567890');
        await settle();
        expect(typed(), isEmpty);

        await tester.tap(find.byTooltip('Settings'));
        await settle();
        expect(find.text('Bill Settings'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle();
        expect(find.text('Bill Settings'), findsNothing);

        await tester.tap(find.byKey(const ValueKey('web-account-menu')));
        await settle();
        expect(find.byType(FlyoutMenu), findsOneWidget);
        expect(find.text('Logout').hitTestable(), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle();
        await tester.tap(find.byTooltip('Collapse Menu'));
        await settle();
        expect(find.byTooltip('Expand Menu'), findsOneWidget);
        // A narrow window always has the small menu: no dead expand button.
        tester.view.physicalSize = const Size(860, 800);
        await settle();
        expect(find.byTooltip('Expand Menu'), findsNothing);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 61));
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );
  });
}
