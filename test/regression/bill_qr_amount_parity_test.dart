import 'dart:io';

import 'package:c_billing/core/printing/upi_payment_uri.dart';
import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/presentation/widgets/bill_payment_qr_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

Bill _bill({
  required double finalAmount,
  required double paidAmount,
  required double pendingAmount,
}) {
  final now = DateTime(2026, 12, 17, 22, 12);
  return Bill(
    id: '1',
    items: const [],
    totalQuantity: 1,
    totalAmount: finalAmount,
    finalAmount: finalAmount,
    billDate: now,
    createdAt: now,
    updatedAt: now,
    paidAmount: paidAmount,
    pendingAmount: pendingAmount,
    paymentStatus: pendingAmount > 0.009
        ? (paidAmount > 0.009
              ? PaymentStatus.partiallyPaid
              : PaymentStatus.pending)
        : PaymentStatus.paid,
  );
}

void main() {
  test('partial bill QR asks for balance due, not grand total', () {
    // BILL-20261217-1: grand total 250, paid 200, balance due 50.
    expect(
      billQrAmountToPay(pendingAmount: 50, paidAmount: 200, grandTotal: 250),
      50,
    );
    expect(
      billAmountToPay(
        _bill(finalAmount: 250, paidAmount: 200, pendingAmount: 50),
      ),
      50,
    );
  });

  test('unpaid bill QR still asks for the net grand total', () {
    expect(
      billQrAmountToPay(pendingAmount: 250, paidAmount: 0, grandTotal: 250),
      250,
    );
    expect(
      billQrAmountToPay(pendingAmount: 0, paidAmount: 0, grandTotal: 250),
      250,
    );
  });

  test('pre-print draft never treats Full Payment as already collected', () {
    final draft = Bill(
      id: 'draft',
      items: const [],
      totalQuantity: 1,
      totalAmount: 250,
      finalAmount: 250,
      billDate: DateTime(2026, 12, 17, 22, 12),
      createdAt: DateTime(2026, 12, 17, 22, 12),
      updatedAt: DateTime(2026, 12, 17, 22, 12),
      paidAmount: 250,
      pendingAmount: 0,
      paymentStatus: PaymentStatus.paid,
    );
    expect(billAmountToPay(draft), 250);
  });

  test('fully paid bill QR asks for nothing', () {
    expect(
      billQrAmountToPay(pendingAmount: 0, paidAmount: 250, grandTotal: 250),
      0,
    );
    expect(
      billAmountToPay(
        _bill(finalAmount: 250, paidAmount: 250, pendingAmount: 0),
      ),
      0,
    );
  });

  test('printed QR: amount while money is owed, none once paid', () {
    String? uri(double amount, {double? override, String? upi = 'shop@upi'}) =>
        printedBillUpiUri(
          upiId: upi,
          payeeName: 'Shop',
          billNumber: 'BILL-1',
          amountToPay: amount,
          qrAmountOverride: override,
        );
    expect(
      uri(60),
      'upi://pay?pa=shop@upi&pn=Shop&am=60.00&cu=INR&tn=Bill%20BILL-1&tr=BILLBILL1',
    );
    expect(uri(0), 'upi://pay?pa=shop@upi&pn=Shop&cu=INR&tn=Bill%20BILL-1');
    // A cleared event / sales order and a shop without a UPI ID print no QR.
    expect(uri(0, override: 0), isNull);
    expect(uri(60, upi: null), isNull);
  });

  test('event override still wins over bill pending', () {
    expect(
      billQrAmountToPay(
        qrAmountOverride: 600,
        pendingAmount: 600,
        paidAmount: 400,
        grandTotal: 1000,
      ),
      600,
    );
    expect(
      billQrAmountToPay(
        qrAmountOverride: 0,
        pendingAmount: 0,
        paidAmount: 500,
        grandTotal: 500,
      ),
      0,
    );
  });

  test('returns reduce the unpaid net total used when pending is unset', () {
    expect(
      billQrAmountToPay(
        pendingAmount: 0,
        paidAmount: 0,
        grandTotal: 250,
        returnedAmount: 50,
      ),
      200,
    );
  });

  test('print QR builders use the shared payable amount', () {
    final pdf = File(
      'lib/core/printing/services/pdf_bill_service.dart',
    ).readAsStringSync();
    final thermal = File(
      'lib/core/printing/formatters/esc_pos_bill_formatter.dart',
    ).readAsStringSync();
    expect(pdf.contains('billQrAmountToPay('), isTrue);
    expect(thermal.contains('billQrAmountToPay('), isTrue);
    expect(pdf.contains('billPrintAmountToPay('), isFalse);
  });
}
