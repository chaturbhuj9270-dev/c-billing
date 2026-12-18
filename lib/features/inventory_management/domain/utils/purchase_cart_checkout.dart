/// Documents and tests the checkout order for a purchase cart session.
///
/// Real commit: (1) [processPurchase] for every line (each posts supplier
/// payable) (2) optional [addPaymentTransaction] against the updated pending.
abstract final class PurchaseCartCheckout {
  /// Steps in order — used by regression tests so UI cannot reverse them.
  static const List<String> orderedSteps = [
    'processPurchaseLines',
    'addPaymentTransaction',
  ];

  static bool paymentAfterPurchases(List<String> executedSteps) {
    final purchaseIdx = executedSteps.indexOf('processPurchaseLines');
    final payIdx = executedSteps.indexOf('addPaymentTransaction');
    if (purchaseIdx < 0) return false;
    if (payIdx < 0) return true; // save on credit
    return purchaseIdx < payIdx;
  }
}
