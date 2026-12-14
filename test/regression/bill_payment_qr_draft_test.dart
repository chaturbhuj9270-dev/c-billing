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

    test('unpaid draft with pending falls back to net total when pending 0', () {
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
    });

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
}
