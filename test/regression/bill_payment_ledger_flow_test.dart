// Bill debit + payment credit on a real local database: the bill and the
// customer's pending amount must always agree. Feature: billing-checkout.
import 'dart:io';

import 'package:c_billing/core/database/local_store.dart';
import 'package:c_billing/core/services/local_database.dart';
import 'package:c_billing/features/billing/offline/controllers/bill_offline_controller.dart';
import 'package:c_billing/features/billing/offline/entities/bill_entity.dart';
import 'package:c_billing/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart';
import 'package:c_billing/features/customer/domain/entities/customer_transaction.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_offline_controller.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_transaction_offline_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;

  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('bill_ledger_flow');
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

  /// Same steps as BillingPage._saveBill for a 1000 bill on top of [oldDue].
  Future<({int customer, int bill, String customerId})> saveBill(
    double oldDue,
  ) async {
    final customer = await CustomerOfflineController.instance.addCustomer(
      name: 'Asha',
      mobile: '9${oldDue.toInt().toString().padLeft(9, '0')}',
    );
    final customerId = 'local_${customer.id}';
    final ledger = CustomerTransactionOfflineController.instance;
    if (oldDue > 0) {
      await ledger.addBillTransaction(
        customerId: customerId,
        customerName: 'Asha',
        amount: oldDue,
        billId: 'local_older',
      );
    }
    final bill = await BillOfflineController.instance.addBill(
      customerId: customerId,
      customerName: 'Asha',
      items: const [],
      totalQuantity: 1,
      totalAmount: 1000,
      finalAmount: 1000,
      paymentStatus: BillPaymentStatus.pending,
      pendingAmount: 1000,
    );
    await ledger.addBillTransaction(
      customerId: customerId,
      customerName: 'Asha',
      amount: 1000,
      billId: 'local_${bill.id}',
    );
    return (customer: customer.id, bill: bill.id, customerId: customerId);
  }

  Future<void> pay(int billId, String customerId, double amount) async {
    try {
      await applyBillPostPrintPayment(
        billLocalId: billId,
        paidAmount: amount,
        paymentMode: PaymentMode.cash,
        customerId: customerId,
        customerName: 'Asha',
      );
    } catch (e) {
      // Only the cloud push after the local writes needs Firebase.
      expect('$e', contains('Firebase'));
    }
  }

  for (final (paid, billPending, status) in [
    (1000.0, 0.0, BillPaymentStatus.paid),
    (400.0, 600.0, BillPaymentStatus.partiallyPaid),
    (0.0, 1000.0, BillPaymentStatus.pending),
  ]) {
    test('paying $paid of 1000 leaves bill and ledger in step', () async {
      final oldDue = 300 + paid;
      final s = await saveBill(oldDue);
      await pay(s.bill, s.customerId, paid);

      final bill = await BillOfflineController.instance.getBillById(s.bill);
      expect(bill!.paidAmount, paid);
      expect(bill.pendingAmount, billPending);
      expect(bill.paymentStatus, status);
      final customer = await CustomerOfflineController.instance.getCustomerById(
        s.customer,
      );
      expect(customer!.currentPendingAmount, oldDue + billPending);
    });
  }

  test('a bill without a customer is stored as paid, with no ledger row',
      () async {
    final bill = await BillOfflineController.instance.addBill(
      items: const [],
      totalQuantity: 1,
      totalAmount: 1000,
      finalAmount: 1000,
      paymentStatus: BillPaymentStatus.pending,
      pendingAmount: 1000,
    );
    await pay(bill.id, '', 1000);
    final saved = await BillOfflineController.instance.getBillById(bill.id);
    expect(saved!.paidAmount, 1000);
    expect(saved.pendingAmount, 0);
    expect(saved.paymentStatus, BillPaymentStatus.paid);
    expect(
      await LocalDatabase.instance.db.loadTransactionsByReferenceIds({
        'local_${bill.id}',
      }),
      isEmpty,
    );
  });

  test('recording a full payment twice credits the ledger once', () async {
    final s = await saveBill(50);
    await pay(s.bill, s.customerId, 1000);
    await pay(s.bill, s.customerId, 1000);
    final customer = await CustomerOfflineController.instance.getCustomerById(
      s.customer,
    );
    expect(customer!.currentPendingAmount, 50);
  });
}
