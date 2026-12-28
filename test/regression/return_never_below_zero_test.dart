// Returning a whole bill must bring the customer back to the balance they had
// before that bill, whatever the bill is made of. Features: customer-ledger,
// billing-checkout.
import 'dart:io';

import 'package:c_billing/core/services/inventory_integration_service.dart';
import 'package:c_billing/core/services/local_database.dart';
import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/domain/entities/bill_extra_charge.dart';
import 'package:c_billing/features/billing/domain/entities/bill_service_charge.dart';
import 'package:c_billing/features/billing/offline/controllers/bill_offline_controller.dart';
import 'package:c_billing/features/billing/offline/entities/bill_entity.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_offline_controller.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_transaction_offline_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

BillOfflineController get bills => BillOfflineController.instance;
CustomerTransactionOfflineController get ledger =>
    CustomerTransactionOfflineController.instance;
CustomerOfflineController get customers => CustomerOfflineController.instance;

typedef Sale = ({int bill, int customer, String customerId});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  var next = 0;

  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('return_below_zero');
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

  /// Same steps as checkout: unpaid bill, ledger debit, then the payment.
  Future<Sale> sell({
    double price = 200,
    double quantity = 1,
    double service = 0,
    double extra = 0,
    double discount = 0,
    double tax = 0,
    double paid = 160,
    double older = 0,
  }) async {
    final customer = await customers.addCustomer(
      name: 'Asha',
      mobile: '9${(++next).toString().padLeft(9, '0')}',
    );
    final customerId = 'local_${customer.id}';
    if (older != 0) {
      await ledger.addAdjustmentTransaction(
        customerId: customerId,
        customerName: 'Asha',
        amount: older,
      );
    }
    final list = price * quantity;
    final total = (list - discount + tax + service + extra).roundToDouble();
    final bill = await bills.addBill(
      customerId: customerId,
      customerName: 'Asha',
      items: [
        BillItemEmbedded(
          itemId: 'line1',
          productId: 'p$next',
          productName: 'Fan',
          sellingPrice: price,
          quantity: quantity,
          subtotal: list,
        ),
        if (service > 0)
          BillItemEmbedded(
            itemId: 'svc1',
            productId: BillServiceCharge.sentinelProductId,
            productName: 'Fitting',
            sellingPrice: service,
            quantity: 1,
            subtotal: service,
          ),
      ],
      totalQuantity: quantity,
      totalAmount: list,
      discountAmount: discount,
      finalAmount: total,
      extraCharges: [
        if (extra > 0) BillExtraCharge(id: 'x1', label: 'Labour', amount: extra),
      ],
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
    final received = paid > total ? total : paid;
    if (received > 0) {
      await bills.updatePayment(
        id: bill.id,
        paidAmount: received,
        paymentStatus: received < total
            ? BillPaymentStatus.partiallyPaid
            : BillPaymentStatus.paid,
      );
      await ledger.addPaymentTransaction(
        customerId: customerId,
        customerName: 'Asha',
        amount: received,
        billId: key,
        description: 'Payment for $key',
      );
    }
    return (bill: bill.id, customer: customer.id, customerId: customerId);
  }

  Future<IntegratedReturnResult> giveBack(
    Sale sale, {
    List<String>? lines,
    double? quantity,
  }) async {
    final bill = (await bills.getBillById(sale.bill))!;
    final result = await InventoryIntegrationService.instance.processReturn(
      billId: '${bill.id}',
      billLocalId: bill.id,
      returnItems: [
        for (final item in bill.items)
          if ((lines == null || lines.contains(item.itemId)) &&
              item.quantity - item.returnedQuantity > 0.001)
            ReturnItemDetail(
              productId: item.productId!,
              productName: item.productName ?? '',
              returnQuantity: quantity ?? item.quantity - item.returnedQuantity,
              costPrice: 0,
              sellingPrice: item.sellingPrice,
              batchId: '',
              itemId: item.itemId,
            ),
      ],
    );
    expect(result.success, isTrue, reason: result.errorMessage);
    return result;
  }

  Future<double> balance(Sale sale) =>
      ledger.repairAndRecomputePending(sale.customerId);

  test('200 sold, 160 paid, returned: 160 handed back, 40 cleared', () async {
    final sale = await sell();
    expect(await balance(sale), closeTo(40, 0.01));
    final result = await giveBack(sale);
    expect(result.cashRefund, closeTo(160, 0.01));
    expect(result.clearedPending, closeTo(40, 0.01));
    expect(await balance(sale), closeTo(0, 0.01));
  });

  test('the same bill with a service charge and a discount', () async {
    // 200 + 25 service - 25 discount = 200. Was -25 after the return.
    final sale = await sell(service: 25, discount: 25);
    expect(await balance(sale), closeTo(40, 0.01));
    final result = await giveBack(sale);
    expect(result.refundAmount, closeTo(200, 0.01));
    expect(result.cashRefund, closeTo(160, 0.01));
    expect(result.clearedPending, closeTo(40, 0.01));
    expect(await balance(sale), closeTo(0, 0.01));
  });

  test('every kind of bill, paid in every way, ends at the older balance',
      () async {
    final wrong = <String>[];
    for (final older in [0.0, 500.0, -70.0]) {
      for (final service in [0.0, 25.0]) {
        for (final extra in [0.0, 30.0]) {
          for (final discount in [0.0, 25.0, 33.3]) {
            for (final tax in [0.0, 36.0]) {
              for (final paid in [0.0, 10.0, 160.0, 9999.0]) {
                for (final split in [false, true]) {
                  final sale = await sell(
                    quantity: 2,
                    price: 100,
                    service: service,
                    extra: extra,
                    discount: discount,
                    tax: tax,
                    paid: paid,
                    older: older,
                  );
                  final total = (await bills.getBillById(sale.bill))!
                      .finalAmount;
                  final received = paid > total ? total : paid;
                  var cash = 0.0;
                  if (split) {
                    cash += (await giveBack(sale, lines: ['line1'],
                            quantity: 1))
                        .cashRefund;
                  }
                  cash += (await giveBack(sale)).cashRefund;
                  final now = await balance(sale);
                  // Labour is not given back: what is left of it stays due.
                  final kept = extra > received ? extra - received : 0.0;
                  final back = received > extra ? received - extra : 0.0;
                  if ((now - older - kept).abs() > 0.02 ||
                      (cash - back).abs() > 0.02) {
                    wrong.add('older $older service $service extra $extra '
                        'discount $discount tax $tax paid $received '
                        'split $split: balance $now, cash $cash');
                  }
                }
              }
            }
          }
        }
      }
    }
    expect(wrong, isEmpty);
  });

  test('a bill that stored too little is corrected from its payments',
      () async {
    final sale = await sell();
    await bills.updateBill(id: sale.bill, paidAmount: 135, pendingAmount: 0);
    final result = await giveBack(sale);
    expect(result.cashRefund, closeTo(160, 0.01));
    expect(await balance(sale), closeTo(0, 0.01));
  });

  test('returning only the product keeps the service charge due', () async {
    final sale = await sell(service: 50, paid: 0);
    final shown = Bill.fromBillEntity((await bills.getBillById(sale.bill))!);
    expect(shown.refundFor(shown.items.first, 1), closeTo(200, 0.01));
    await giveBack(sale, lines: ['line1']);
    expect(await balance(sale), closeTo(50, 0.01));
    await giveBack(sale);
    expect(await balance(sale), closeTo(0, 0.01));
  });
}
