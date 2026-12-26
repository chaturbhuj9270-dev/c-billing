// A returned bill must keep the customer's balance right, also after the bill
// and the ledger came back from the cloud. Features: customer-ledger,
// billing-checkout.
import 'dart:io';

import 'package:c_billing/core/database/local_store.dart';
import 'package:c_billing/core/printing/models/print_bill_data.dart';
import 'package:c_billing/core/services/inventory_integration_service.dart';
import 'package:c_billing/core/services/local_database.dart';
import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/offline/controllers/bill_offline_controller.dart';
import 'package:c_billing/features/billing/offline/entities/bill_entity.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_offline_controller.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_transaction_offline_controller.dart';
import 'package:c_billing/features/supplier/offline/controllers/supplier_offline_controller.dart';
import 'package:c_billing/features/supplier/offline/controllers/supplier_transaction_offline_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

BillOfflineController get bills => BillOfflineController.instance;
CustomerTransactionOfflineController get ledger =>
    CustomerTransactionOfflineController.instance;
CustomerOfflineController get customers => CustomerOfflineController.instance;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  var next = 0;

  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('return_balance');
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

  /// A customer who bought [quantity] items for [total] and paid [paid].
  Future<({int customer, int bill, String customerId})> sell({
    double total = 5000,
    double paid = 3000,
    double quantity = 1,
  }) async {
    final customer = await customers.addCustomer(
      name: 'Asha',
      mobile: '9${(++next).toString().padLeft(9, '0')}',
    );
    final customerId = 'local_${customer.id}';
    final bill = await bills.addBill(
      customerId: customerId,
      customerName: 'Asha',
      items: [
        BillItemEmbedded(
          itemId: 'line1',
          productId: 'p$next',
          productName: 'Fan',
          sellingPrice: total / quantity,
          quantity: quantity,
          subtotal: total,
        ),
      ],
      totalQuantity: quantity,
      totalAmount: total,
      finalAmount: total,
      paymentStatus: BillPaymentStatus.pending,
      pendingAmount: total,
    );
    final key = 'local_${bill.id}';
    await ledger.addBillTransaction(
      customerId: customerId,
      customerName: 'Asha',
      amount: total,
      billId: key,
      description: 'Bill #$key',
    );
    if (paid > 0) {
      await bills.updatePayment(
        id: bill.id,
        paidAmount: paid,
        paymentStatus: BillPaymentStatus.partiallyPaid,
      );
      await ledger.addPaymentTransaction(
        customerId: customerId,
        customerName: 'Asha',
        amount: paid,
        billId: key,
        description: 'Payment for $key (Partial)',
      );
    }
    return (customer: customer.id, bill: bill.id, customerId: customerId);
  }

  Future<void> giveBack(int billId, double quantity) async {
    final bill = (await bills.getBillById(billId))!;
    final result = await InventoryIntegrationService.instance.processReturn(
      billId: bill.serverId ?? '${bill.id}',
      billLocalId: bill.id,
      returnItems: [
        ReturnItemDetail(
          productId: bill.items.first.productId!,
          productName: 'Fan',
          returnQuantity: quantity,
          costPrice: 0,
          sellingPrice: bill.items.first.sellingPrice,
          batchId: '',
          itemId: 'line1',
        ),
      ],
    );
    expect(result.success, isTrue, reason: result.errorMessage);
  }

  /// Uploads the bill and downloads it again, as every sync does.
  Future<void> roundTrip(int billId) async {
    final bill = (await bills.getBillById(billId))!;
    final serverId = bill.serverId ?? 'srv_bill_$billId';
    final payload = bill.toSyncPayload();
    await bills.markAsSynced(billId, serverId, sent: bill);
    await bills.importFromServer([
      {
        ...payload,
        'id': serverId,
        'updatedAt': DateTime.now()
            .add(const Duration(seconds: 1))
            .toIso8601String(),
      },
    ]);
  }

  Future<void> expectBalance(
    ({int customer, int bill, String customerId}) sale, {
    required double customer,
    required double billPaid,
    required double billPending,
  }) async {
    await ledger.repairAndRecomputePending(sale.customerId);
    final bill = (await bills.getBillById(sale.bill))!;
    expect(bill.paidAmount, closeTo(billPaid, 0.01), reason: 'bill paid');
    expect(bill.pendingAmount, closeTo(billPending, 0.01),
        reason: 'bill pending');
    final row = await customers.getCustomerById(sale.customer);
    expect(row!.currentPendingAmount, closeTo(customer, 0.01),
        reason: 'customer balance');
  }

  test('5000 sold, 3000 paid, returned: nothing is pending', () async {
    final sale = await sell();
    await giveBack(sale.bill, 1);
    await expectBalance(sale, customer: 0, billPaid: 0, billPending: 0);
  });

  test('it stays 0 after the bill was uploaded and downloaded', () async {
    final sale = await sell();
    await roundTrip(sale.bill);
    await giveBack(sale.bill, 1);
    await roundTrip(sale.bill);
    await expectBalance(sale, customer: 0, billPaid: 0, billPending: 0);
  });

  test('an unpaid returned bill is not due again after a download', () async {
    final sale = await sell(paid: 0);
    await giveBack(sale.bill, 1);
    await roundTrip(sale.bill);
    await expectBalance(sale, customer: 0, billPaid: 0, billPending: 0);
  });

  test('a return made on another phone clears the bill here too', () async {
    final sale = await sell();
    await roundTrip(sale.bill);
    final bill = (await bills.getBillById(sale.bill))!;
    // The other phone sends the returned bill: nothing paid, nothing pending.
    await bills.importFromServer([
      {
        ...bill.toSyncPayload(),
        'id': bill.serverId,
        'items': [
          {...bill.items.first.toJson(), 'returnedQuantity': 1.0},
        ],
        'returnStatus': true,
        'paidAmount': 0,
        'pendingAmount': 0,
        'paymentStatus': 'paid',
        'updatedAt': DateTime.now()
            .add(const Duration(seconds: 1))
            .toIso8601String(),
      },
    ]);
    final here = (await bills.getBillById(sale.bill))!;
    expect(here.pendingAmount, 0);
    expect(here.paidAmount, 0);
  });

  test('a bill already saved wrong is repaired when the customer opens',
      () async {
    final sale = await sell();
    await giveBack(sale.bill, 1);
    await bills.updateBill(
      id: sale.bill,
      paidAmount: 3000,
      pendingAmount: 2000,
      paymentStatus: BillPaymentStatus.partiallyPaid,
    );
    await expectBalance(sale, customer: 0, billPaid: 0, billPending: 0);
  });

  test('part of the goods returned: only the rest stays pending', () async {
    final sale = await sell(quantity: 5);
    await giveBack(sale.bill, 1);
    await roundTrip(sale.bill);
    await expectBalance(sale, customer: 1000, billPaid: 3000,
        billPending: 1000);
    // Two more: 1000 comes off the pending, 1000 is paid back in cash.
    await giveBack(sale.bill, 2);
    await roundTrip(sale.bill);
    await expectBalance(sale, customer: 0, billPaid: 2000, billPending: 0);
    await giveBack(sale.bill, 2);
    await roundTrip(sale.bill);
    await expectBalance(sale, customer: 0, billPaid: 0, billPending: 0);
  });

  group('after a new sign-in the phone numbers its bills again', () {
    /// Moves the bill to another local number, as a new download does.
    Future<int> renumber(int billId) async {
      await roundTrip(billId);
      final bill = (await bills.getBillById(billId))!;
      final payload = bill.toSyncPayload();
      await LocalDatabase.instance.db.deleteBillById(billId);
      await bills.importFromServer([
        {...payload, 'id': bill.serverId},
      ]);
      return (await bills.getBillByServerId(bill.serverId!))!.id;
    }

    test('payments stay with their bill when it is returned', () async {
      final sale = await sell(quantity: 5);
      final id = await renumber(sale.bill);
      expect(id, isNot(sale.bill));
      final moved = (
        customer: sale.customer,
        bill: id,
        customerId: sale.customerId,
      );
      await giveBack(id, 3);
      await expectBalance(moved, customer: 0, billPaid: 2000, billPending: 0);
      await giveBack(id, 2);
      await expectBalance(moved, customer: 0, billPaid: 0, billPending: 0);
    });

    test('deleting a bill never touches the ledger of another customer',
        () async {
      final first = await sell();
      final second = await sell(total: 800, paid: 0);
      // The second bill now carries the number the first bill had.
      final firstNew = await renumber(first.bill);
      final db = LocalDatabase.instance.db;
      final row = (await bills.getBillById(second.bill))!;
      await db.deleteBillById(second.bill);
      row
        ..id = first.bill
        ..serverId = 'srv_second'
        ..syncStatus = BillSyncStatus.synced;
      await db.saveBill(row);
      expect((await bills.getBillById(first.bill))!.customerId,
          second.customerId);

      expect(await bills.deleteBill(first.bill), isTrue);
      final one = await customers.getCustomerById(first.customer);
      expect(one!.currentPendingAmount, 2000);
      final two = await customers.getCustomerById(second.customer);
      expect(two!.currentPendingAmount, 0);
      expect((await bills.getBillById(firstNew))!.pendingAmount, 2000);
    });
  });

  test('a fully returned bill prints nothing as due', () async {
    final sale = await sell(paid: 0);
    await giveBack(sale.bill, 1);
    final data = PrintBillData.fromBill(
      Bill.fromBillEntity((await bills.getBillById(sale.bill))!),
    );
    expect(data.pendingAmount, 0);
  });

  test('two returns and a bill of another customer keep their own rows',
      () async {
    final one = await sell(total: 1200, paid: 1000);
    final two = await sell(total: 1200, paid: 0);
    await giveBack(one.bill, 1);
    await expectBalance(one, customer: 0, billPaid: 0, billPending: 0);
    await expectBalance(two, customer: 1200, billPaid: 0, billPending: 1200);
    final bill = (await bills.getBillById(one.bill))!;
    expect(await ledger.cashRefundForBill(bill), closeTo(1000, 0.01));
  });

  group('supplier', () {
    SupplierTransactionOfflineController payables() =>
        SupplierTransactionOfflineController.instance;

    Future<String> supplier() async {
      final row = await SupplierOfflineController.instance.addSupplier(
        firstName: 'Ravi',
        lastName: 'Traders',
        supplierCode: 'S$next',
        contact: '8${(++next).toString().padLeft(9, '0')}',
      );
      return 'local_${row.id}';
    }

    test('a purchase number used again after a new sign-in is still owed',
        () async {
      final id = await supplier();
      Future<Object?> buy(double amount, DateTime at) =>
          payables().addPurchaseTransaction(
            supplierId: id,
            supplierName: 'Ravi',
            amount: amount,
            invoiceReferenceId: 'local_3',
            transactionDate: at,
          );
      final now = DateTime.now();
      final before = now.subtract(const Duration(days: 9));
      expect(await buy(400, before), isNotNull);
      expect(await buy(400, before), isNull, reason: 'same purchase twice');
      expect(await buy(1000, now), isNotNull);
      expect(await payables().getPendingPayable(id), 1400);
      expect(await payables().recomputePendingPayable(id), 1400);
    });

    test('a payment dated the same day never shows a negative balance',
        () async {
      final id = await supplier();
      final now = DateTime.now();
      await payables().addPurchaseTransaction(
        supplierId: id,
        supplierName: 'Ravi',
        amount: 1000,
        invoiceReferenceId: 'local_9',
        transactionDate: now,
      );
      await payables().addPaymentTransaction(
        supplierId: id,
        supplierName: 'Ravi',
        amount: 600,
        transactionDate: DateTime(now.year, now.month, now.day),
      );
      expect(await payables().recomputePendingPayable(id), 400);
      final rows = await payables().getTransactionsBySupplierId(id);
      expect([for (final r in rows) r.balanceAfter], [400, 1000]);
    });
  });
}
