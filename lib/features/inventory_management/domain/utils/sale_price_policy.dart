import 'package:c_billing/core/services/pack_unit_conversion.dart';
import 'package:c_billing/core/services/unit_catalog_service.dart'
    show ProductUomConversion;

/// Sale must be **strictly greater** than purchase/cost (same unit).
///
/// Soft UX gate only — does not change pack math, GST, FIFO or ledger writers.
class SalePricePolicy {
  SalePricePolicy._();

  /// Same money epsilon as [SupplierLedgerMath] / pending checks.
  static const double epsilon = 0.009;

  /// True when [sale] is strictly above [cost] (values within [epsilon] count
  /// as not above — so sale ≤ purchase is invalid).
  static bool isAboveCost({
    required double sale,
    required double cost,
  }) {
    return sale > cost + epsilon;
  }

  /// Pack buy: Sale/master > Purchase/master and Sale/subunit > auto base cost.
  static bool isPackBuySalesAboveCost({
    required double packSale,
    required double packPurchase,
    required double unitSale,
    required double unitPurchase,
  }) {
    return isAboveCost(sale: packSale, cost: packPurchase) &&
        isAboveCost(sale: unitSale, cost: unitPurchase);
  }

  /// Every sale price set for a middle unit > that unit's own cost.
  static bool areLevelSalesAboveCost({
    required Iterable<ProductUomConversion> levels,
    required double unitPurchase,
  }) => levels.every(
    (l) =>
        l.salesPrice == null ||
        isAboveCost(sale: l.salesPrice!, cost: unitPurchase * l.factorToStock),
  );

  /// Flat / alternate buy: sale and purchase already in the same pricing unit.
  static bool isFlatSaleAboveCost({
    required double sale,
    required double purchase,
  }) {
    return isAboveCost(sale: sale, cost: purchase);
  }

  /// Billing cart price edit: compare per-sell-unit entry to product cost in
  /// **base** terms so 1 Strip sale is not compared naively to tablet cost.
  static bool isBillingSaleAboveCost({
    required double salePerSellUnit,
    required double purchasePricePerBase,
    required bool sellingAsPack,
    int? unitsPerPack,
  }) {
    final salePerBase = sellingAsPack
        ? PackUnitConversion.toBaseUnitPrice(
            salePerSellUnit,
            unitsPerPack ?? 1,
          )
        : salePerSellUnit;
    return isAboveCost(sale: salePerBase, cost: purchasePricePerBase);
  }

  /// Prefer product master cost; fall back to the line's FIFO cost.
  static double resolveBillingCostPerBase({
    required double productPurchasePrice,
    required double linePurchasePrice,
  }) {
    if (productPurchasePrice > epsilon) return productPurchasePrice;
    return linePurchasePrice;
  }
}
