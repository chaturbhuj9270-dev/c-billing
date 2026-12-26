// View QR: billing opens on the received amount, Invoices on the pending
// amount, both with a switch. Feature: billing-checkout.
import 'dart:io';

import 'package:barcode_widget/barcode_widget.dart';
import 'package:c_billing/common_widgets/glass_qr_frame.dart';
import 'package:c_billing/core/services/local_database.dart';
import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/offline/controllers/bill_offline_controller.dart';
import 'package:c_billing/features/billing/offline/entities/bill_entity.dart';
import 'package:c_billing/features/billing/presentation/widgets/bill_payment_qr_sheet.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_transaction_offline_controller.dart';
import 'package:c_billing/features/shop/data/repositories/shop_repository.dart';
import 'package:c_billing/features/shop/domain/entities/shop.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeShopRepository implements ShopRepository {
  @override
  Future<Shop> getShopDetails({bool forceRefresh = false}) async =>
      Shop.empty.copyWith(shopName: 'Shop', upiId: 'shop@upi');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Bill _bill({required double paid, required double pending}) {
  final now = DateTime(2026, 12, 24);
  return Bill(
    id: '1',
    items: const [],
    totalQuantity: 1,
    totalAmount: 1000,
    finalAmount: 1000,
    billDate: now,
    createdAt: now,
    updatedAt: now,
    paidAmount: paid,
    pendingAmount: pending,
    paymentStatus: PaymentStatus.pending,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;

  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('bill_qr_toggle');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => dir.path,
        );
    await LocalDatabase.instance.initialize();
  });
  tearDownAll(() async {
    await LocalDatabase.instance.close();
    await dir.delete(recursive: true);
  });

  List<(BillQrAmountKind, double)> options(Bill bill, bool showReceived) => [
    for (final o in billQrAmountOptions(bill, showReceived: showReceived))
      (o.kind, o.amount),
  ];
  const received = BillQrAmountKind.received;
  const pending = BillQrAmountKind.pending;

  test('1000 bill, 800 paid: billing starts at 800, Invoices at 200', () {
    final bill = _bill(paid: 800, pending: 200);
    expect(options(bill, true), [(received, 800.0), (pending, 200.0)]);
    expect(options(bill, false), [(pending, 200.0), (received, 800.0)]);
  });

  test('fully paid and unpaid bills offer one amount', () {
    final paid = _bill(paid: 1000, pending: 0);
    expect(options(paid, true), [(received, 1000.0)]);
    expect(options(paid, false), isEmpty);
    final unpaid = _bill(paid: 0, pending: 1000);
    expect(options(unpaid, true), [(pending, 1000.0)]);
    expect(options(unpaid, false), [(pending, 1000.0)]);
  });

  test('unsaved draft keeps the single amount being paid now', () {
    final draft = buildDraftBillForPaymentQr(
      finalAmount: 1000,
      totalAmount: 1000,
      totalQuantity: 1,
      pendingAmount: 800,
    );
    expect(options(draft, false), [(pending, 800.0)]);
  });

  Future<BillEntity> savedBill() => BillOfflineController.instance.addBill(
    customerId: 'local_1',
    customerName: 'Asha',
    items: const [],
    totalQuantity: 1,
    totalAmount: 1000,
    finalAmount: 1000,
    paymentStatus: BillPaymentStatus.partiallyPaid,
    paidAmount: 800,
    pendingAmount: 200,
  );

  Future<void> open(
    WidgetTester tester,
    Bill bill,
    bool showReceived, {
    Size size = const Size(360, 640),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showBillPaymentQrSheet(
                context: context,
                bill: bill,
                shopRepository: _FakeShopRepository(),
                showReceived: showReceived,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  // Drift ends a cancelled watch with a zero timer.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  // The barcode widget keeps its data as bytes.
  String qr(WidgetTester tester) => String.fromCharCodes(
    tester.widget<BarcodeWidget>(find.byType(BarcodeWidget)).data,
  );

  Bill draft() => buildDraftBillForPaymentQr(
    finalAmount: 210,
    totalAmount: 210,
    totalQuantity: 1,
    pendingAmount: 210,
  );

  testWidgets('QR and amount are in the middle of a tall screen', (
    tester,
  ) async {
    await open(tester, draft(), false, size: const Size(360, 900));
    final area = tester.getRect(
      find.ancestor(
        of: find.byType(BarcodeWidget),
        matching: find.byType(SingleChildScrollView),
      ),
    );
    final amount = tester.getRect(find.text('₹210.00'));
    final upiId = tester.getRect(find.textContaining('shop@upi'));
    final above = amount.top - area.top;
    final below = area.bottom - upiId.bottom;
    expect(above, greaterThan(60));
    expect((above - below).abs(), lessThan(24));
    await close(tester);
  });

  testWidgets('a very small screen scrolls instead of cutting the QR', (
    tester,
  ) async {
    await open(tester, draft(), false, size: const Size(320, 480));
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(BarcodeWidget), const Offset(0, -200));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('shop@upi').hitTestable(), findsOneWidget);
    await close(tester);
  });

  testWidgets('received view only closes; bill and ledger stay the same', (
    tester,
  ) async {
    final entity = (await tester.runAsync(savedBill))!;
    await open(tester, Bill.fromBillEntity(entity), true);

    expect(qr(tester), contains('am=800.00'));
    expect(find.textContaining('as received'), findsNothing);

    await tester.tap(find.byKey(const ValueKey(pending)));
    await tester.pump();
    expect(qr(tester), contains('am=200.00'));
    expect(find.text('Mark ₹200 as received'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey(received)));
    await tester.pump();
    expect(qr(tester), contains('am=800.00'));
    await tester.tap(find.text('Done'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    expect(find.byType(BarcodeWidget), findsNothing);
    await close(tester);

    await tester.runAsync(() async {
      final after = await BillOfflineController.instance.getBillById(entity.id);
      expect(after!.paidAmount, 800);
      expect(after.pendingAmount, 200);
      final rows = await CustomerTransactionOfflineController.instance
          .getTransactionsByCustomerId('local_1');
      expect(rows, isEmpty);
    });
  });

  testWidgets('an older copy of the bill shows the stored amounts', (
    tester,
  ) async {
    final entity = (await tester.runAsync(savedBill))!;
    final stale = Bill.fromBillEntity(entity);
    await tester.runAsync(
      () => BillOfflineController.instance.updatePayment(
        id: entity.id,
        paidAmount: 1000,
        paymentStatus: BillPaymentStatus.paid,
      ),
    );
    await open(tester, stale, true);
    // Nothing left to pay: no QR, no UPI, only the finished state.
    expect(find.byType(BarcodeWidget), findsNothing);
    expect(find.text('Fully paid'), findsOneWidget);
    expect(find.text('Received ₹1000.00 (100%)'), findsOneWidget);
    expect(find.text('Share QR'), findsNothing);
    expect(find.text('Print Bill'), findsOneWidget);
    expect(find.textContaining('as received'), findsNothing);
    await close(tester);
  });

  testWidgets('header names the bill; a draft offers no Print bill', (
    tester,
  ) async {
    final entity = (await tester.runAsync(savedBill))!;
    final bill = Bill.fromBillEntity(entity);
    await open(tester, bill, false);
    expect(find.text('Scan to pay'), findsOneWidget);
    expect(
      find.text('${bill.billNumber} · Asha · Total ₹1000.00'),
      findsOneWidget,
    );
    expect(find.text('Share QR'), findsOneWidget);
    expect(find.text('Print Bill'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    await close(tester);

    await open(
      tester,
      buildDraftBillForPaymentQr(
        finalAmount: 1000,
        totalAmount: 1000,
        totalQuantity: 1,
        pendingAmount: 1000,
      ),
      false,
    );
    expect(find.text('Total ₹1000.00'), findsOneWidget);
    expect(find.text('Share QR'), findsOneWidget);
    expect(find.text('Print Bill'), findsNothing);
    expect(find.text('Done'), findsOneWidget);
  });

  test('progress stays between 0 and 100% and handles a zero total', () {
    expect(billReceivedShare(received: 0, pending: 0), 0);
    expect(billReceivedShare(received: 150, pending: 60), closeTo(0.714, 0.01));
    expect(billReceivedShare(received: 210, pending: 0), 1);
    expect(billReceivedShare(received: 210, pending: -10), 1);
    expect(billReceivedShare(received: -5, pending: 100), 0);
  });

  testWidgets('the QR follows a payment recorded while it is open', (
    tester,
  ) async {
    final entity = (await tester.runAsync(savedBill))!;
    await open(
      tester,
      Bill.fromBillEntity(entity),
      false,
      size: const Size(412, 915),
    );
    expect(find.text('Received ₹800.00 (80%)'), findsOneWidget);
    expect(qr(tester), contains('am=200.00'));

    Future<void> pay(double paid, BillPaymentStatus status) async {
      await tester.runAsync(() async {
        await BillOfflineController.instance.updatePayment(
          id: entity.id,
          paidAmount: paid,
          paymentStatus: status,
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    await pay(950, BillPaymentStatus.partiallyPaid);
    expect(qr(tester), contains('am=50.00'));
    expect(find.text('Mark ₹50 as received'), findsOneWidget);
    await pay(1000, BillPaymentStatus.paid);
    expect(find.byType(BarcodeWidget), findsNothing);
    expect(find.text('Fully paid'), findsOneWidget);
    await close(tester);
  });

  testWidgets('mark as received asks first; cancel records nothing', (
    tester,
  ) async {
    final entity = (await tester.runAsync(savedBill))!;
    await open(tester, Bill.fromBillEntity(entity), false);
    final mark = find.widgetWithText(FilledButton, 'Mark ₹200 as received');
    // Two quick taps open one question.
    await tester.tap(mark);
    await tester.tap(mark, warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(AlertDialog), findsNothing);
    expect(qr(tester), contains('am=200.00'));
    await tester.runAsync(() async {
      final after = await BillOfflineController.instance.getBillById(entity.id);
      expect(after!.pendingAmount, 200);
    });
    await close(tester);
  });

  testWidgets('only the border turns, and not with animations removed', (
    tester,
  ) async {
    var qrBuilds = 0;
    Widget frame({required bool still}) => MediaQuery(
      data: MediaQueryData(disableAnimations: still),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: GlassQrFrame(
            color: const Color(0xFF186A4A),
            child: Builder(
              builder: (_) {
                qrBuilds++;
                return const SizedBox.square(dimension: 200);
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(frame(still: false));
    final builds = qrBuilds;
    await tester.pump(const Duration(seconds: 1));
    expect(tester.hasRunningAnimations, isTrue);
    expect(qrBuilds, builds);
    await tester.pumpWidget(frame(still: true));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });
}
