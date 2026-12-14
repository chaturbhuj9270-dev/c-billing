/// Pure ordering helpers for batch consumption. No database access.
class FifoBatchOrder {
  FifoBatchOrder._();

  /// Order already-sorted (FIFO / FEFO) [batches] for a sale.
  ///
  /// When [preferredLocalId] matches a batch, that batch moves to the front so
  /// the batch the cashier picked is deducted first; any remainder spills to
  /// the rest in their original order. When [preferredLocalId] is null or not
  /// found, the original order is returned unchanged.
  static List<T> orderForSale<T>(
    List<T> batches, {
    required int Function(T batch) localIdOf,
    int? preferredLocalId,
  }) {
    if (preferredLocalId == null) return List<T>.from(batches);
    final index = batches.indexWhere((b) => localIdOf(b) == preferredLocalId);
    if (index <= 0) return List<T>.from(batches);
    return [batches[index], ...batches.sublist(0, index), ...batches.sublist(index + 1)];
  }

  /// Purchase returns: newest purchase first (today's behaviour). With
  /// [expiryFirst], the earliest-expiring batch goes back first (no expiry
  /// last), ties broken newest-first.
  static List<T> orderForPurchaseReturn<T>(
    Iterable<T> batches, {
    required DateTime Function(T batch) purchaseDateOf,
    required DateTime? Function(T batch) expiryOf,
    bool expiryFirst = false,
  }) {
    final list = List<T>.from(batches);
    int newestFirst(T a, T b) => purchaseDateOf(b).compareTo(purchaseDateOf(a));
    if (!expiryFirst) {
      list.sort(newestFirst);
      return list;
    }
    list.sort((a, b) {
      final ea = expiryOf(a);
      final eb = expiryOf(b);
      if (ea != null && eb != null) {
        final c = ea.compareTo(eb);
        if (c != 0) return c;
      } else if (ea != null) {
        return -1;
      } else if (eb != null) {
        return 1;
      }
      return newestFirst(a, b);
    });
    return list;
  }
}
