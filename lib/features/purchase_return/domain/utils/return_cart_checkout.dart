/// Documents and tests the checkout order for a return cart session.
///
/// Real commit: (1) [processReturn] (stock + return doc) (2) optional
/// [addPurchaseReturnCreditTransaction] against pending payable.
abstract final class ReturnCartCheckout {
  static const List<String> orderedSteps = [
    'processReturn',
    'addPurchaseReturnCreditTransaction',
  ];

  static bool creditAfterProcessReturn(List<String> executedSteps) {
    final returnIdx = executedSteps.indexOf('processReturn');
    final creditIdx =
        executedSteps.indexOf('addPurchaseReturnCreditTransaction');
    if (returnIdx < 0) return false;
    if (creditIdx < 0) return true; // return only
    return returnIdx < creditIdx;
  }
}
