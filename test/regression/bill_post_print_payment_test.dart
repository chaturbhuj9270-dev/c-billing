import 'dart:io';

import 'package:c_billing/features/billing/domain/utils/bill_post_print_payment.dart';
import 'package:c_billing/features/billing/offline/entities/bill_entity.dart';
import 'package:c_billing/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart';
import 'package:c_billing/features/customer/domain/entities/customer_transaction.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BillPostPrintPayment math', () {
    test('full payment clamps to chargeable', () {
      expect(
        BillPostPrintPayment.clampPaid(
          isFullPayment: true,
          receivedAmount: 50,
          chargeable: 250,
        ),
        250,
      );
    });

    test('partial clamps received to chargeable', () {
      expect(
        BillPostPrintPayment.clampPaid(
          isFullPayment: false,
          receivedAmount: 999,
          chargeable: 250,
        ),
        250,
      );
      expect(
        BillPostPrintPayment.clampPaid(
          isFullPayment: false,
          receivedAmount: 100,
          chargeable: 250,
        ),
        100,
      );
    });

    test('status: paid / partiallyPaid / pending', () {
      expect(
        BillPostPrintPayment.statusFor(paidAmount: 250, chargeable: 250),
        BillPaymentStatus.paid,
      );
      expect(
        BillPostPrintPayment.statusFor(paidAmount: 100, chargeable: 250),
        BillPaymentStatus.partiallyPaid,
      );
      expect(
        BillPostPrintPayment.statusFor(paidAmount: 0, chargeable: 250),
        BillPaymentStatus.pending,
      );
    });

    test('later payment credits remaining due, not absolute paid', () {
      expect(
        BillPostPrintPayment.paymentCredit(
          requestedPayment: 150,
          previousPaid: 100,
          pendingAmount: 150,
        ),
        150,
      );
      expect(
        BillPostPrintPayment.absolutePaidAfterCredit(
          previousPaid: 100,
          credit: 150,
          chargeable: 250,
        ),
        250,
      );
      expect(
        BillPostPrintPayment.paymentCredit(
          requestedPayment: 40,
          previousPaid: 100,
          pendingAmount: 150,
        ),
        40,
      );
    });

    test('walk-in cannot leave pending', () {
      expect(
        BillPostPrintPayment.validate(
          hasCustomer: false,
          paidAmount: 0,
          chargeable: 250,
        ),
        isNotNull,
      );
      expect(
        BillPostPrintPayment.validate(
          hasCustomer: false,
          paidAmount: 250,
          chargeable: 250,
        ),
        isNull,
      );
      expect(
        BillPostPrintPayment.validate(
          hasCustomer: true,
          paidAmount: 0,
          chargeable: 250,
        ),
        isNull,
      );
    });
  });

  group('billing_page post-print payment wiring', () {
    test('save does not write payment ledger; post-print sheet does', () {
      final page = File(
        'lib/features/billing/presentation/pages/billing_page.dart',
      ).readAsStringSync();
      expect(page.contains('showBillPostPrintPaymentSheet'), isTrue);
      expect(page.contains('paymentStatus: BillPaymentStatus.pending'), isTrue);
      expect(page.contains('paidAmount: 0'), isTrue);
      expect(page.contains('addBillTransaction'), isTrue);
      // Payment credit must not run at save time anymore.
      expect(page.contains('addPaymentTransaction'), isFalse);

      final sheet = File(
        'lib/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart',
      ).readAsStringSync();
      expect(sheet.contains('addPaymentTransaction'), isTrue);
      expect(sheet.contains('updatePayment'), isTrue);
      expect(sheet.contains('amount: credit'), isTrue);
      expect(page.contains('rollbackBillAfterFailedLedger'), isTrue);
      expect(
        page.contains('Transaction entry error (non-blocking)'),
        isFalse,
      );
      final integration = File(
        'lib/core/services/inventory_integration_service.dart',
      ).readAsStringSync();
      final rollback = integration.substring(
        integration.indexOf('rollbackBillAfterFailedLedger'),
        integration.indexOf('RETURN INTEGRATION'),
      );
      expect(rollback.contains('deleteBill'), isTrue);
      expect(rollback.contains('removeAfterServerDelete'), isFalse);
      expect(rollback.contains('CustomerTransactionOfflineController'), isFalse);
    });

    test('a bill without a customer name is paid in full without asking', () {
      final page = File(
        'lib/features/billing/presentation/pages/billing_page.dart',
      ).readAsStringSync();
      expect(
        page.contains(
          'final payment = _selectedCustomer == null && !hasName\n'
          '          ? BillPostPrintPaymentSheetResult.paidInFull(',
        ),
        isTrue,
      );
      // A phone-only bill finishes its customer lookup before that decision.
      final lookup = page.indexOf('await _searchCustomerByPhone(');
      expect(lookup, greaterThan(page.indexOf('Future<void> _saveBill()')));
      expect(lookup, lessThan(page.indexOf('paidInFull(')));
      // A late lookup answer is dropped, never attached to another bill.
      expect(page.contains('searchId != _customerSearchId'), isTrue);
      expect(
        page.contains('_customerContactController.text.trim() != phoneNumber'),
        isTrue,
      );
      const paid = BillPostPrintPaymentSheetResult.paidInFull(
        amount: 250,
        mode: PaymentMode.upi,
      );
      expect(paid.paymentStatus, BillPaymentStatus.paid);
      expect(paid.paidAmount, 250);
      expect(paid.pendingAmount, 0);
      expect(paid.mode, PaymentMode.upi);
    });

    test('payment is chosen before save and recorded before print', () {
      final page = File(
        'lib/features/billing/presentation/pages/billing_page.dart',
      ).readAsStringSync();
      final save = page.substring(
        page.indexOf('Future<void> _saveBill() async'),
        page.indexOf('void _updateLocalStock('),
      );
      final order = [
        'showBillPostPrintPaymentSheet(',
        'if (payment == null || !mounted) return;',
        '.processBill(',
        'addBillTransaction(',
        'applyBillPostPrintPayment(',
        '_clearBill();',
        '_showBillPdfPreview(createdBill)',
      ].map(save.indexOf).toList();
      expect(order.contains(-1), isFalse);
      expect(order, [...order]..sort());
    });

    test('post-print apply reverts bill when ledger write fails', () {
      final src = File(
        'lib/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart',
      ).readAsStringSync();
      expect(src.contains('previousPaid'), isTrue);
      expect(src.contains('previousStatus'), isTrue);
      expect(src.contains('rethrow'), isTrue);
      expect(
        src.contains('Ledger failed after updatePayment — reverting'),
        isTrue,
      );
      // A saved bill cannot be closed without a payment status.
      expect(src.contains('isDismissible: billLocalId == null'), isTrue);
      expect(src.contains('enableDrag: billLocalId == null'), isTrue);
    });
  });
}
