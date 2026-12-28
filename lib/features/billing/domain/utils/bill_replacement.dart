import 'package:c_billing/core/services/inventory_integration_service.dart';
import 'package:c_billing/core/utils/money_format.dart';
import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/domain/entities/bill_item.dart';
import 'package:c_billing/features/billing/domain/utils/return_settlement.dart';
import 'package:c_billing/features/billing/offline/controllers/bill_offline_controller.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_transaction_offline_controller.dart';

/// Products of one bill that are given back while new products are taken.
///
/// It is a normal sale return plus a normal new bill. The paid money of the
/// return ([credit]) is not handed over in cash but pays the new bill first;
/// only the difference changes hands. Example: 200 bill, 160 paid, new
/// products 300 -> 40 comes off the pending, 160 pays the new bill and the
/// customer pays 140.
class BillReplacement {
  final Bill bill;
  final int billLocalId;

  /// Quantity given back per bill line id.
  final Map<String, double> quantities;

  const BillReplacement({
    required this.bill,
    required this.billLocalId,
    required this.quantities,
  });

  static const String _creditPrefix = 'Return credit from ';

  double _qty(BillItem item) => quantities[item.id] ?? 0.0;

  List<BillItem> get items =>
      bill.items.where((item) => _qty(item) > 0.001).toList();

  double quantityOf(BillItem item) => _qty(item);

  /// Same split the Return page shows and processReturn records.
  ReturnSettlement get settlement => ReturnSettlement.forBill(
    refund: items.fold(0.0, (sum, i) => sum + bill.refundFor(i, _qty(i))),
    paid: bill.paidAmount,
    pending: bill.pendingAmount,
    finalAmount: bill.finalAmount,
    priorReturned: bill.totalReturnedAmount,
    markedPaid: bill.paymentStatus == PaymentStatus.paid,
  );

  /// Paid money of the returned products, used for the new ones.
  double get credit => settlement.cashRefund;

  /// Part of a new bill of [newTotal] that [credit] pays.
  static double creditUsed(double credit, double newTotal) =>
      credit < newTotal ? credit : newTotal;

  /// What the customer still pays for a new bill of [newTotal].
  static double amountToReceive(double credit, double newTotal) {
    final due = newTotal - credit;
    return due > 0.009 ? due : 0.0;
  }

  /// What is handed back when the new products cost less.
  static double amountToPayBack(double credit, double newTotal) {
    final back = credit - newTotal;
    return back > 0.009 ? back : 0.0;
  }

  /// The bill as it is now, matched with the ledger. Null when the products
  /// can no longer be returned (returned meanwhile, bill deleted).
  Future<BillReplacement?> refreshed() async {
    final controller = BillOfflineController.instance;
    var entity = await controller.getBillById(billLocalId);
    final customerId = entity?.customerId?.trim() ?? '';
    if (customerId.isNotEmpty) {
      await CustomerTransactionOfflineController.instance
          .reconcileBillBalancesFromLedger(customerId);
      entity = await controller.getBillById(billLocalId);
    }
    if (entity == null) return null;
    final now = BillReplacement(
      bill: Bill.fromBillEntity(entity),
      billLocalId: billLocalId,
      quantities: quantities,
    );
    final wanted = quantities.values.where((q) => q > 0.001).length;
    if (now.items.isEmpty || now.items.length != wanted) return null;
    final possible = now.items.every(
      (i) => _qty(i) <= i.remainingQuantity + 0.001,
    );
    return possible ? now : null;
  }

  /// Records the return: stock back, bill and customer ledger updated.
  Future<IntegratedReturnResult> saveReturn() =>
      InventoryIntegrationService.instance.processReturn(
        billId: bill.id,
        billLocalId: billLocalId,
        notes: 'Replaced products of bill: ${bill.billNumber}',
        returnItems: [
          for (final item in items)
            ReturnItemDetail(
              productId: item.productId,
              productName: item.productName,
              returnQuantity: _qty(item),
              costPrice: item.purchasePrice,
              sellingPrice: item.sellingPrice,
              batchId: 'BILL_${bill.id}_${item.productId}',
              itemId: item.id,
            ),
        ],
      );

  /// Text of the ledger row that pays the new bill with [credit].
  String get creditDescription => '$_creditPrefix${bill.billNumber}';

  /// True for that row: it settles the new bill but no new money came in, so
  /// "collected" figures leave it out.
  static bool isCreditRow(String? description) =>
      description?.startsWith(_creditPrefix) ?? false;

  /// Note kept on (and printed with) the new bill.
  String noteFor(double credit, double newTotal) {
    final back = amountToPayBack(credit, newTotal);
    return [
      'Replacement for ${bill.billNumber}',
      'Returned ${items.map((i) => i.productName).join(', ')}',
      'Return credit ${MoneyFormat.rupee(credit)}',
      if (back > 0) 'Paid back ${MoneyFormat.rupee(back)}',
    ].join(' · ');
  }
}
