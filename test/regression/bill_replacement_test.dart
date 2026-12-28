// Replace products: a return and a new bill in one step, settling only the
// difference. Features: billing-checkout, customer-ledger.
import 'dart:io';

import 'package:c_billing/core/services/local_database.dart';
import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/domain/utils/bill_replacement.dart';
import 'package:c_billing/features/billing/offline/controllers/bill_offline_controller.dart';
import 'package:c_billing/features/billing/offline/entities/bill_entity.dart';
import 'package:c_billing/features/billing/presentation/pages/billing_page.dart';
import 'package:c_billing/features/billing/presentation/pages/return_bill_page.dart';
import 'package:c_billing/features/billing/presentation/widgets/bill_replacement_summary.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_offline_controller.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_transaction_offline_controller.dart';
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
    // The print preview after a save has no printer here.
    messenger.setMockMethodCallHandler(
      const MethodChannel('net.nfet.printing'),
      (_) async => null,
    );
    await Firebase.initializeApp();
    await LocalDatabase.instance.initialize();
    for (final (code, name, price) in [
      (11, 'Fan', 200.0),
      (12, 'Lamp', 300.0),
      (13, 'Bulb', 50.0),
    ]) {
      await ProductOfflineController.instance.addProduct(
        name: name,
        companyName: 'Acme',
        indexNo: code,
        purchasePrice: 10,
        salesPrice: price,
        currentStock: 100,
        unit: 'Piece',
      );
    }
  });
  tearDownAll(() async {
    await LocalDatabase.instance.close();
    await dir.delete(recursive: true);
  });

  late final bills = BillOfflineController.instance;
  late final ledger = CustomerTransactionOfflineController.instance;
  var phone = 0;

  /// One Fan sold for 200, [paid] received, on top of [older] dues.
  Future<({BillReplacement replacement, String? customerId})> sell({
    double paid = 160,
    double older = 0,
    bool walkIn = false,
  }) async {
    final fan = (await ProductOfflineController.instance.getAllProducts())
        .firstWhere((p) => p.name == 'Fan');
    String? customerId;
    if (!walkIn) {
      final customer = await CustomerOfflineController.instance.addCustomer(
        name: 'Asha',
        mobile: '9${(++phone).toString().padLeft(9, '0')}',
      );
      customerId = 'local_${customer.id}';
      if (older != 0) {
        await ledger.addAdjustmentTransaction(
          customerId: customerId,
          customerName: 'Asha',
          amount: older,
        );
      }
    }
    final bill = await bills.addBill(
      customerId: customerId,
      customerName: walkIn ? null : 'Asha',
      customerContact: walkIn ? null : '9${phone.toString().padLeft(9, '0')}',
      items: [
        BillItemEmbedded(
          itemId: 'line1',
          productId: 'local_${fan.id}',
          productName: 'Fan',
          sellingPrice: 200,
          quantity: 1,
          subtotal: 200,
        ),
      ],
      totalQuantity: 1,
      totalAmount: 200,
      finalAmount: 200,
      paymentStatus: paid >= 200
          ? BillPaymentStatus.paid
          : BillPaymentStatus.partiallyPaid,
      paidAmount: paid,
      pendingAmount: 200 - paid,
    );
    if (customerId != null) {
      await ledger.addBillTransaction(
        customerId: customerId,
        customerName: 'Asha',
        amount: 200,
        billId: 'local_${bill.id}',
      );
      if (paid > 0) {
        await ledger.addPaymentTransaction(
          customerId: customerId,
          customerName: 'Asha',
          amount: paid,
          billId: 'local_${bill.id}',
        );
      }
    }
    return (
      replacement: BillReplacement(
        bill: Bill.fromBillEntity(bill),
        billLocalId: bill.id,
        quantities: const {'line1': 1},
      ),
      customerId: customerId,
    );
  }

  Future<void> settle(WidgetTester tester, [int times = 15]) async {
    for (var i = 0; i < times; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 15)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> open(WidgetTester tester, BillReplacement replacement) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: BillingPage(replacement: replacement)),
    );
    await settle(tester);
  }

  Future<void> add(WidgetTester tester, String code) async {
    await tester.enterText(find.byType(TextField).first, code);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    await tester.tap(find.textContaining('Add to Bill ·'));
    await settle(tester);
  }

  Future<void> closePage(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 31));
  }

  Finder inSummary(String text) => find.descendant(
    of: find.byType(BillReplacementSummary),
    matching: find.text(text),
  );

  /// Newest bill, old bill and the customer's balance after the save.
  Future<({BillEntity made, BillEntity old, double balance})> result(
    WidgetTester tester,
    ({BillReplacement replacement, String? customerId}) sale,
  ) async => (await tester.runAsync(() async {
    final all = await bills.getAllBills()
      ..sort((a, b) => a.id.compareTo(b.id));
    final id = sale.customerId;
    return (
      made: all.last,
      old: (await bills.getBillById(sale.replacement.billLocalId))!,
      balance: id == null ? 0.0 : await ledger.repairAndRecomputePending(id),
    );
  }))!;

  testWidgets('dearer products: only the difference is received', (
    tester,
  ) async {
    final sale = (await tester.runAsync(() => sell(older: 500)))!;
    final before = (await tester.runAsync(bills.getAllBills))!.length;
    await open(tester, sale.replacement);
    expect(find.text('Replace Products'), findsOneWidget);
    expect(inSummary('₹160.00'), findsWidgets);
    await add(tester, '12');
    // 300 new, 160 credit: 140 to receive, and nothing saved yet.
    expect(inSummary('Receive From Customer'), findsOneWidget);
    expect(inSummary('₹140.00'), findsOneWidget);
    expect((await tester.runAsync(bills.getAllBills))!.length, before);

    await tester.tap(find.text('Print').hitTestable());
    await settle(tester);
    expect(find.textContaining('₹140.00'), findsWidgets);
    await tester.tap(find.text('Confirm & print').hitTestable());
    await settle(tester, 40);

    final r = await result(tester, sale);
    expect((r.made.finalAmount, r.made.paidAmount), (300.0, 300.0));
    expect(r.made.pendingAmount, 0);
    expect(r.made.customerId, sale.customerId);
    expect(r.old.returnStatus, isTrue);
    expect((r.old.paidAmount, r.old.pendingAmount), (0.0, 0.0));
    expect(r.balance, closeTo(500, 0.01));
    // The credit is not counted as money received.
    final rows = (await tester.runAsync(
      () => ledger.getTransactionsByCustomerId(sale.customerId!),
    ))!;
    final credit = rows
        .where((t) => BillReplacement.isCreditRow(t.description))
        .toList();
    expect(credit.single.amount, 160);
    await closePage(tester);
  });

  testWidgets('cheaper products: the rest is paid to the customer', (
    tester,
  ) async {
    final sale = (await tester.runAsync(sell))!;
    await open(tester, sale.replacement);
    await add(tester, '13');
    expect(inSummary('Pay To Customer'), findsOneWidget);
    expect(inSummary('₹110.00'), findsOneWidget);
    await tester.tap(find.text('Print').hitTestable());
    await settle(tester);
    expect(find.text('Pay To Customer: ₹110.00'), findsOneWidget);
    await tester.tap(find.text('Confirm & print').hitTestable());
    await settle(tester, 40);

    final r = await result(tester, sale);
    expect((r.made.finalAmount, r.made.paidAmount), (50.0, 50.0));
    expect(r.old.returnStatus, isTrue);
    expect(r.balance, closeTo(0, 0.01));
    await closePage(tester);
  });

  testWidgets('pay later keeps only the difference pending', (tester) async {
    final sale = (await tester.runAsync(sell))!;
    await open(tester, sale.replacement);
    await add(tester, '12');
    await tester.tap(find.text('Print').hitTestable());
    await settle(tester);
    await tester.tap(find.text('Pay later').hitTestable());
    await settle(tester, 40);
    final r = await result(tester, sale);
    expect((r.made.paidAmount, r.made.pendingAmount), (160.0, 140.0));
    expect(r.balance, closeTo(140, 0.01));
    await closePage(tester);
  });

  testWidgets('a bill without a customer can be replaced too', (tester) async {
    final sale = (await tester.runAsync(() => sell(paid: 200, walkIn: true)))!;
    await open(tester, sale.replacement);
    await add(tester, '12');
    expect(inSummary('₹100.00'), findsOneWidget);
    await tester.tap(find.text('Print').hitTestable());
    await settle(tester, 40);
    final r = await result(tester, sale);
    expect((r.made.finalAmount, r.made.paidAmount), (300.0, 300.0));
    expect(r.old.returnStatus, isTrue);
    await closePage(tester);
  });

  testWidgets('leaving, or a bill returned meanwhile, saves nothing', (
    tester,
  ) async {
    final sale = (await tester.runAsync(sell))!;
    await open(tester, sale.replacement);
    await add(tester, '12');
    await tester.runAsync(() => sale.replacement.saveReturn());
    final before = (await tester.runAsync(bills.getAllBills))!.length;
    await tester.tap(find.text('Print').hitTestable());
    await settle(tester);
    expect(find.text('Confirm & print'), findsNothing);
    expect((await tester.runAsync(bills.getAllBills))!.length, before);
    await closePage(tester);
    final r = await result(tester, sale);
    expect(r.old.returnStatus, isTrue);
    expect(r.balance, closeTo(0, 0.01));
  });

  testWidgets('the invoice opens billing with the returned products', (
    tester,
  ) async {
    final sale = (await tester.runAsync(sell))!;
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: ReturnBillPage(
          initialBill: sale.replacement.bill,
          replaceProducts: true,
        ),
      ),
    );
    await settle(tester);
    expect(find.text('Replace Products'), findsOneWidget);
    expect(find.text('Process Return'), findsNothing);
    final all = find.text('Select All');
    await tester.ensureVisible(all);
    await tester.tap(all);
    await tester.pump();
    expect(find.text('₹160.00'), findsWidgets);
    await tester.ensureVisible(find.text('Choose New Products'));
    await tester.tap(find.text('Choose New Products'));
    await settle(tester);
    expect(find.byType(BillReplacementSummary), findsOneWidget);
    // Going back keeps the bill untouched.
    Navigator.of(tester.element(find.byType(BillReplacementSummary))).pop();
    await settle(tester);
    final r = await result(tester, sale);
    expect(r.old.returnStatus, isFalse);
    expect(r.balance, closeTo(40, 0.01));
    expect(find.text('Choose New Products'), findsOneWidget);
    await closePage(tester);
  });

  group('what was sold is the most that comes back', () {
    Future<Bill> stored(List<BillItemEmbedded> items) async {
      final total = items.fold(0.0, (sum, i) => sum + i.subtotal);
      return Bill.fromBillEntity(
        await bills.addBill(
          items: items,
          totalQuantity: items.fold(0.0, (sum, i) => sum + i.quantity),
          totalAmount: total,
          finalAmount: total,
          paymentStatus: BillPaymentStatus.paid,
          paidAmount: total,
        ),
      );
    }

    Future<void> show(WidgetTester tester, Bill bill) async {
      tester.view.physicalSize = const Size(400, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(home: ReturnBillPage(initialBill: bill)),
      );
      await settle(tester);
    }

    Future<void> plus(WidgetTester tester, [int line = 0]) async {
      await tester.tap(find.byIcon(Icons.add).at(line));
      await tester.pump();
    }

    testWidgets('one piece stops at 1', (tester) async {
      final sale = (await tester.runAsync(sell))!;
      await show(tester, sale.replacement.bill);
      await plus(tester);
      await plus(tester);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('2'), findsNothing);
      await closePage(tester);
    });

    testWidgets('one strip of 10 stops at 1 strip', (tester) async {
      final bill = (await tester.runAsync(
        () => stored([
          BillItemEmbedded(
            itemId: 'a',
            productId: 'p1',
            productName: 'Dolo',
            sellingPrice: 2,
            quantity: 10,
            subtotal: 20,
            unit: 'Tablet',
            sellUnit: 'Strip',
            unitsPerPack: 10,
          ),
        ]),
      ))!;
      await show(tester, bill);
      expect(find.text('₹20.00 × 1 Strip sold'), findsOneWidget);
      for (var i = 0; i < 3; i++) {
        await plus(tester);
      }
      expect(find.text('1'), findsOneWidget);
      expect(find.text('Refund: ₹20.00'), findsOneWidget);
      // Loose tablets of the strip can still come back.
      await tester.tap(find.text('Tablet'));
      await tester.pump();
      expect(find.text('10'), findsOneWidget);
      await plus(tester);
      expect(find.text('10'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.remove));
      await tester.pump();
      expect(find.text('Refund: ₹18.00'), findsOneWidget);
      await tester.tap(find.text('Strip'));
      await tester.pump();
      expect(find.text('Refund: ₹18.00'), findsNothing);
      await closePage(tester);
    });

    testWidgets('two lines with the same id keep their own quantity', (
      tester,
    ) async {
      BillItemEmbedded line(double quantity) => BillItemEmbedded(
        itemId: 'same',
        productId: 'p1',
        productName: 'Fan',
        sellingPrice: 100,
        quantity: quantity,
        subtotal: 100 * quantity,
      );
      final bill = (await tester.runAsync(() => stored([line(5), line(1)])))!;
      expect(bill.items.map((i) => i.id).toSet(), hasLength(2));
      await show(tester, bill);
      await plus(tester);
      await plus(tester);
      await plus(tester);
      expect(find.text('0'), findsOneWidget, reason: 'second line untouched');
      await plus(tester, 1);
      await plus(tester, 1);
      expect(find.text('1'), findsOneWidget);
      // And the return is written on the right lines.
      final after = (await tester.runAsync(() async {
        final done = await BillReplacement(
          bill: bill,
          billLocalId: bill.localId!,
          quantities: {bill.items[0].id: 3, bill.items[1].id: 1},
        ).saveReturn();
        expect(done.success, isTrue, reason: done.errorMessage);
        return bills.getBillById(bill.localId!);
      }))!;
      expect([for (final i in after.items) i.returnedQuantity], [3, 1]);
      await closePage(tester);
    });
  });

  testWidgets('a normal bill shows no replacement card', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: BillingPage()));
    await settle(tester);
    expect(find.byType(BillReplacementSummary), findsNothing);
    await closePage(tester);
  });

  test('credit, receive and pay back always add up', () {
    for (final (credit, total, receive, back) in [
      (160.0, 300.0, 140.0, 0.0),
      (160.0, 50.0, 0.0, 110.0),
      (160.0, 160.0, 0.0, 0.0),
      (0.0, 300.0, 300.0, 0.0),
    ]) {
      expect(BillReplacement.amountToReceive(credit, total), receive);
      expect(BillReplacement.amountToPayBack(credit, total), back);
      expect(BillReplacement.creditUsed(credit, total) + receive, total);
    }
  });
}
