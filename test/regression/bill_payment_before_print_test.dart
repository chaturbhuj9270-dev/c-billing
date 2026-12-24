// The payment sheet decides how a bill is paid before it is saved and printed.
// Feature: billing-checkout.
import 'dart:io';

import 'package:c_billing/features/billing/data/services/bill_report_pdf_generator.dart';
import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/domain/entities/bill_item.dart';
import 'package:c_billing/features/billing/offline/entities/bill_entity.dart';
import 'package:c_billing/features/billing/presentation/widgets/bill_payment_qr_sheet.dart';
import 'package:c_billing/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Outcome {
  bool closed = false;
  BillPostPrintPaymentSheetResult? result;
  double? qrAmount;
}

Future<_Outcome> _open(
  WidgetTester tester, {
  int? billLocalId,
  bool hasCustomer = true,
}) async {
  tester.view.physicalSize = const Size(400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final outcome = _Outcome();
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            outcome.result = await showBillPostPrintPaymentSheet(
              context: context,
              bill: buildDraftBillForPaymentQr(
                finalAmount: 1000,
                totalAmount: 1000,
                totalQuantity: 1,
                pendingAmount: 1000,
              ),
              billLocalId: billLocalId,
              hasCustomer: hasCustomer,
              onShowQr: (amount) => outcome.qrAmount = amount,
            );
            outcome.closed = true;
          },
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return outcome;
}

void main() {
  testWidgets('partial payment returns the received and pending amounts', (
    tester,
  ) async {
    final o = await _open(tester);
    await tester.tap(find.text('Partial payment'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '400');
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.textContaining('Scan QR'));
    await tester.tap(find.textContaining('Scan QR'));
    await tester.pumpAndSettle();
    expect(o.qrAmount, 400);

    await tester.tap(find.text('Confirm & print'));
    await tester.pumpAndSettle();
    expect(o.result?.paidAmount, 400);
    expect(o.result?.pendingAmount, 600);
    expect(o.result?.paymentStatus, BillPaymentStatus.partiallyPaid);
  });

  testWidgets('partial payment with no amount is not accepted', (tester) async {
    final o = await _open(tester);
    await tester.tap(find.text('Partial payment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm & print'));
    await tester.pumpAndSettle();
    expect(o.closed, isFalse);
    expect(find.textContaining('Enter the amount received'), findsWidgets);
  });

  testWidgets('pay later leaves the whole bill pending', (tester) async {
    final o = await _open(tester);
    await tester.tap(find.text('Pay later'));
    await tester.pumpAndSettle();
    expect(o.result?.paidAmount, 0);
    expect(o.result?.pendingAmount, 1000);
  });

  testWidgets('walk-in customers cannot pay later', (tester) async {
    await _open(tester, hasCustomer: false);
    expect(find.text('Pay later'), findsNothing);
  });

  testWidgets('back before saving returns nothing to save', (tester) async {
    final o = await _open(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(o.closed, isTrue);
    expect(o.result, isNull);
  });

  testWidgets('a saved bill cannot be closed without a payment status', (
    tester,
  ) async {
    final o = await _open(tester, billLocalId: 7);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(200, 10));
    await tester.pumpAndSettle();
    await tester.drag(find.text('Record payment'), const Offset(0, 900));
    await tester.pumpAndSettle();
    await tester.drag(find.text('Paid via'), const Offset(0, 900));
    await tester.pumpAndSettle();
    expect(o.closed, isFalse);
    expect(find.text('Record payment'), findsOneWidget);
  });

  test('bill report builds with paid and pending columns', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final now = DateTime(2026, 12, 23);
    BillItem item(String id) => BillItem(
      id: id,
      billId: '7',
      productId: id,
      productName: 'Rice',
      sellingPrice: 500,
      quantity: 1,
      subtotal: 500,
    );
    final bytes = await BillReportPdfGenerator.generate(
      bills: [
        Bill(
          id: '7',
          localId: 7,
          items: [item('p1'), item('p2')],
          totalQuantity: 2,
          totalAmount: 1000,
          finalAmount: 1000,
          billDate: now,
          createdAt: now,
          updatedAt: now,
          paidAmount: 400,
          pendingAmount: 600,
          paymentStatus: PaymentStatus.partiallyPaid,
        ),
      ],
    );
    expect(bytes.length, greaterThan(1000));
    const out = String.fromEnvironment('REPORT_OUT');
    if (out.isNotEmpty) await File(out).writeAsBytes(bytes);
  });
}
