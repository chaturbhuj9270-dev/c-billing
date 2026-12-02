/// Shared maths for the value of goods returned from a bill.
///
/// A return never changes `Bill.finalAmount` (the original invoice stays as it
/// was); it only raises `returnedQuantity` on the items. Every report that
/// shows "sales" must therefore subtract the returned value itself, using the
/// SAME ratio the customer ledger refund uses
/// (`InventoryIntegrationService.processReturn` / `Bill.itemChargeRatio`:
/// `(finalAmount - extraCharges) / totalAmount`, which equals
/// `finalAmount / totalAmount` when there are no extras), so the dashboard,
/// invoice totals and customer ledger always agree.
class SaleReturnMath {
  SaleReturnMath._();

  /// Share of an item's selling price that the customer was actually charged
  /// (covers discount, exclusive tax; extras are excluded by the caller via
  /// [Bill.itemChargeRatio] / [BillEntity.itemChargeRatio]).
  static double chargeRatio({
    required double totalAmount,
    required double finalAmount,
  }) => totalAmount > 0 ? finalAmount / totalAmount : 1.0;

  /// Value refunded for [returnedQuantity] units at [sellingPrice].
  static double returnedValue({
    required double sellingPrice,
    required double returnedQuantity,
    required double chargeRatio,
  }) => sellingPrice * returnedQuantity * chargeRatio;

  /// Sales of one bill after returns, never below zero.
  static double netSales({
    required double finalAmount,
    required double returnedValue,
  }) {
    final net = finalAmount - returnedValue;
    return net < 0.005 ? 0.0 : net;
  }

  /// Returned value and net sales for one bill given its charge ratio and
  /// line-level returned quantities. Used by the dashboard so Net Sales drops
  /// as soon as `returnedQuantity` rises.
  static ({double returned, double net}) billReturnedAndNet({
    required double finalAmount,
    required double chargeRatio,
    required Iterable<({double sellingPrice, double returnedQuantity})> lines,
  }) {
    var returned = 0.0;
    for (final line in lines) {
      returned += returnedValue(
        sellingPrice: line.sellingPrice,
        returnedQuantity: line.returnedQuantity,
        chargeRatio: chargeRatio,
      );
    }
    return (
      returned: returned,
      net: netSales(finalAmount: finalAmount, returnedValue: returned),
    );
  }
}
