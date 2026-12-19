import 'package:c_billing/core/utils/qty.dart';

/// Purchase-tab return badge state for a FIFO batch.
enum PurchaseBatchReturnBadge {
  none,
  partial,
  fullyReturned,
}

/// Pure helpers for purchase-return qty on a batch (no Firebase / Drift).
abstract final class PurchaseBatchReturnMath {
  static PurchaseBatchReturnBadge badge({
    required double quantityReturned,
    required double quantityPurchased,
  }) {
    if (quantityPurchased <= Qty.epsilon) return PurchaseBatchReturnBadge.none;
    if (quantityReturned <= Qty.epsilon) return PurchaseBatchReturnBadge.none;
    if (quantityReturned + Qty.epsilon >= quantityPurchased) {
      return PurchaseBatchReturnBadge.fullyReturned;
    }
    return PurchaseBatchReturnBadge.partial;
  }

  /// Units consumed by sales (not supplier returns).
  static double quantitySoldExcludingReturns({
    required double quantityPurchased,
    required double quantityRemaining,
    required double quantityReturned,
  }) {
    final consumed = quantityPurchased - quantityRemaining;
    final sold = consumed - quantityReturned;
    return Qty.clampNonNegative(sold);
  }
}
