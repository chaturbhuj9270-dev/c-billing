import 'package:flutter_test/flutter_test.dart';

import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/presentation/widgets/bill_payment_qr_sheet.dart';

void main() {
  group('buildDraftBillForPaymentQr', () {
    test('QR amount helper uses finalAmount (same as post-save)', () {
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
      expect(billAmountToPay(draft), 1250);
      expect(draft.pendingAmount, 750);
      expect(draft.isSynced, isFalse);
    });

    test('full-payment draft reports zero pending for display fields', () {
      final draft = buildDraftBillForPaymentQr(
        finalAmount: 999,
        totalAmount: 999,
        totalQuantity: 1,
        paidAmount: 999,
        pendingAmount: 0,
        paymentStatus: PaymentStatus.paid,
        billDate: DateTime(2026, 3, 15),
      );

      expect(billAmountToPay(draft), 999);
      expect(draft.pendingAmount, 0);
    });
  });
}
