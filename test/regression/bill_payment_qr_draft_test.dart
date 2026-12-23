import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/presentation/widgets/bill_payment_qr_sheet.dart';

void main() {
  group('buildDraftBillForPaymentQr', () {
    test('QR amount helper uses pending when partially paid', () {
      final draft = buildDraftBillForPaymentQr(
        finalAmount: 1250,
        totalAmount: 1300,
        totalQuantity: 3,
        paidAmount: 500,
        pendingAmount: 750,
        paymentStatus: PaymentStatus.partiallyPaid,
        billDate: DateTime(2026, 3, 15),
      );

      expect(draft.id, kDraftBillPaymentQrId);
      expect(isDraftBillForPaymentQr(draft), isTrue);
      expect(int.tryParse(draft.id), isNull);
      expect(billAmountToPay(draft), 750);
      expect(draft.pendingAmount, 750);
      expect(draft.isSynced, isFalse);
    });

    test(
      'unpaid draft with pending falls back to net total when pending 0',
      () {
        final draft = buildDraftBillForPaymentQr(
          finalAmount: 999,
          totalAmount: 999,
          totalQuantity: 1,
          paidAmount: 0,
          pendingAmount: 0,
          paymentStatus: PaymentStatus.pending,
          billDate: DateTime(2026, 3, 15),
        );

        expect(billAmountToPay(draft), 999);
        expect(draft.pendingAmount, 0);
      },
    );

    test('full pending unpaid draft QR uses pending amount', () {
      final draft = buildDraftBillForPaymentQr(
        finalAmount: 999,
        totalAmount: 999,
        totalQuantity: 1,
        paidAmount: 0,
        pendingAmount: 999,
        paymentStatus: PaymentStatus.pending,
        billDate: DateTime(2026, 3, 15),
      );

      expect(billAmountToPay(draft), 999);
    });
  });

  group('prePrintPaymentQrAmounts', () {
    test('default Full Payment still QRs the unpaid bill total', () {
      final amounts = prePrintPaymentQrAmounts(
        isFullPayment: true,
        finalAmount: 250,
        receivedAmount: 250,
      );
      expect(amounts.paidAmount, 0);
      expect(amounts.pendingAmount, 250);
      expect(amounts.paymentStatus, PaymentStatus.pending);

      final draft = buildDraftBillForPaymentQr(
        finalAmount: 250,
        totalAmount: 250,
        totalQuantity: 1,
        paidAmount: amounts.paidAmount,
        pendingAmount: amounts.pendingAmount,
        paymentStatus: amounts.paymentStatus,
      );
      expect(billAmountToPay(draft), 250);
    });

    test('partial payment QRs only the remainder after received cash', () {
      final amounts = prePrintPaymentQrAmounts(
        isFullPayment: false,
        finalAmount: 250,
        receivedAmount: 200,
      );
      expect(amounts.paidAmount, 200);
      expect(amounts.pendingAmount, 50);
      expect(amounts.paymentStatus, PaymentStatus.partiallyPaid);

      final draft = buildDraftBillForPaymentQr(
        finalAmount: 250,
        totalAmount: 250,
        totalQuantity: 1,
        paidAmount: amounts.paidAmount,
        pendingAmount: amounts.pendingAmount,
        paymentStatus: amounts.paymentStatus,
      );
      expect(billAmountToPay(draft), 50);
    });

    test('partial with nothing received QRs the full unpaid total', () {
      final amounts = prePrintPaymentQrAmounts(
        isFullPayment: false,
        finalAmount: 250,
        receivedAmount: 0,
      );
      expect(amounts.paidAmount, 0);
      expect(amounts.pendingAmount, 250);
      expect(amounts.paymentStatus, PaymentStatus.pending);
    });

    test('paid-looking draft still QRs the unpaid bill total', () {
      final draft = buildDraftBillForPaymentQr(
        finalAmount: 250,
        totalAmount: 250,
        totalQuantity: 1,
        paidAmount: 250,
        pendingAmount: 0,
        paymentStatus: PaymentStatus.paid,
      );
      expect(isDraftBillForPaymentQr(draft), isTrue);
      expect(billAmountToPay(draft), 250);
    });

    test('billing page pre-print QR uses unpaid draft amounts', () {
      final page = File(
        'lib/features/billing/presentation/pages/billing_page.dart',
      ).readAsStringSync();
      expect(page.contains('prePrintPaymentQrAmounts('), isTrue);
      expect(
        page.contains(
          'final actualPaid = _isFullPayment\n        ? _finalAmount',
        ),
        isFalse,
      );
      expect(page.contains('addPaymentTransaction'), isFalse);
    });
  });
}
