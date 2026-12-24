// Billing page: a pack product starts on its child unit, and Partial payment
// shows the amount field right below the buttons.
// Features: pack-unit-pricing, billing-checkout.
import 'dart:io';

import 'package:c_billing/core/services/local_database.dart';
import 'package:c_billing/features/billing/presentation/pages/billing_page.dart';
import 'package:c_billing/features/billing/presentation/widgets/billing_add_items_widgets.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_offline_controller.dart';
import 'package:c_billing/features/product/offline/controllers/product_offline_controller.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  late Directory dir;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('billing_child_unit');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => dir.path,
        );
    // The wide default test font would overflow rows that fit in the app.
    final poppins = FontLoader('Poppins');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      poppins.addFont(
        rootBundle.load('assets/fonts/poppins/poppins/Poppins-$weight.ttf'),
      );
    }
    await poppins.load();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final name in [
      'registerIdTokenListener',
      'registerAuthStateListener',
    ]) {
      messenger.setMockMessageHandler(
        'dev.flutter.pigeon.firebase_auth_platform_interface.'
        'FirebaseAuthHostApi.$name',
        (_) async =>
            const StandardMessageCodec().encodeMessage(<Object?>['auth_$name']),
      );
      messenger.setMockMethodCallHandler(
        MethodChannel('auth_$name'),
        (_) async => null,
      );
    }
    await Firebase.initializeApp();
    await LocalDatabase.instance.initialize();
    final products = ProductOfflineController.instance;
    await products.addProduct(
      name: 'Dolo',
      companyName: 'Micro',
      indexNo: 11,
      purchasePrice: 1,
      salesPrice: 2,
      currentStock: 100,
      unit: 'Tablet',
      packUnit: 'Strip',
      unitsPerPack: 10,
      packSalesPrice: 18,
    );
    await products.addProduct(
      name: 'Saline',
      companyName: 'Micro',
      indexNo: 12,
      purchasePrice: 1,
      salesPrice: 2,
      currentStock: 100,
      unit: 'Bottle',
      packUnit: 'Box',
      unitsPerPack: 10,
      packSalesPrice: 18,
      defaultSalesUnit: 'Box',
    );
    await products.addProduct(
      name: 'Gauze',
      companyName: 'Micro',
      indexNo: 13,
      purchasePrice: 1,
      salesPrice: 0,
      currentStock: 100,
      unit: 'Piece',
      packUnit: 'Box',
      unitsPerPack: 10,
      packSalesPrice: 50,
    );
    await CustomerOfflineController.instance.addCustomer(
      name: 'Asha',
      mobile: '9000000001',
    );
  });
  tearDownAll(() async {
    await LocalDatabase.instance.close();
    await dir.delete(recursive: true);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 15; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 15)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> closeSheet(WidgetTester tester) async {
    Navigator.of(tester.element(find.byType(BatchSelectionSheet))).pop();
    await settle(tester);
  }

  Future<void> closePage(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  /// A small phone, where the payment card starts below the visible part.
  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: BillingPage()));
    await settle(tester);
  }

  Future<void> addByCode(WidgetTester tester, String code) async {
    await tester.enterText(find.byType(TextField).first, code);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
  }

  String selectedAdd(WidgetTester tester) =>
      tester.widget<Text>(find.textContaining('Add to Bill ·')).data!;

  testWidgets('batch sheet starts on the child unit', (tester) async {
    await open(tester);
    // Tablet 2, Strip of 10 for 18.
    await addByCode(tester, '11');
    expect(selectedAdd(tester), 'Add to Bill · ₹2.00');
    expect(find.text('Max 100 Tablet'), findsOneWidget);
    await tester.tap(find.text('STRIP'));
    await tester.pump();
    expect(selectedAdd(tester), 'Add to Bill · ₹18.00');
    await closeSheet(tester);
    // The product's own default sales unit still wins.
    await addByCode(tester, '12');
    expect(find.text('Max 10 Box'), findsOneWidget);
    await closeSheet(tester);
    // Only the box has a price, so a piece is not offered at zero.
    await addByCode(tester, '13');
    expect(selectedAdd(tester), 'Add to Bill · ₹50.00');
    await closeSheet(tester);
    await closePage(tester);
  });

  testWidgets('Partial shows the amount right below the buttons', (
    tester,
  ) async {
    await open(tester);
    await addByCode(tester, '11');
    await tester.tap(find.textContaining('Add to Bill ·'));
    await settle(tester);
    // One child unit went into the bill.
    expect(find.text('₹2.00 / Tablet'), findsOneWidget);

    // The bottom bar button brings the field up, after the customer is chosen.
    await tester.tap(find.text('Partial').hitTestable());
    await settle(tester);
    await tester.tap(find.text('Asha').hitTestable());
    await settle(tester);
    final field = find.ancestor(
      of: find.text('0.00'),
      matching: find.byType(TextField),
    );
    expect(field.hitTestable(), findsOneWidget);
    expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
    expect(find.text('25%').hitTestable(), findsOneWidget);
    final buttons = tester.getRect(find.text('Partial Payment'));
    expect(tester.getRect(field).top - buttons.bottom, inInclusiveRange(0, 60));

    await tester.enterText(field, '1.50');
    await tester.pump();
    expect(find.text('₹ 0.50'), findsOneWidget);
    // Tapping Partial again keeps the typed amount.
    await tester.tap(find.text('Partial').hitTestable());
    await settle(tester);
    expect(find.text('1.50'), findsOneWidget);
    final typed = find.ancestor(
      of: find.text('1.50'),
      matching: find.byType(TextField),
    );
    // Still reachable above the keyboard.
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await settle(tester);
    expect(typed.hitTestable(), findsOneWidget);
    // More than the total is cut to the total.
    await tester.enterText(typed, '9');
    await tester.pump();
    expect(find.text('2.00'), findsOneWidget);
    expect(find.textContaining('Cannot exceed'), findsOneWidget);
    tester.view.viewInsets = FakeViewPadding.zero;
    await settle(tester);

    await tester.tap(find.text('Full').hitTestable().last);
    await settle(tester);
    expect(find.text('Received Amount'), findsNothing);
    // Adjustments no longer repeats the payment fields.
    await tester.ensureVisible(find.text('Adjustments'));
    await tester.tap(find.text('Adjustments'));
    await settle(tester);
    expect(find.text('Full Payment'), findsOneWidget);
    await closePage(tester);
  });
}
