/// Canonical purchase aggregates for Purchase list TOTAL VALUE, day headers,
/// reports, and Dashboard purchase totals.
///
/// **Stock-cost line:** `quantityPurchased × purchasePrice` on the FIFO batch.
/// Inclusive GST stores exclusive COGS on the batch, so this is the pre-tax
/// cost used by Dashboard purchases, stock value, and purchase returns.
///
/// **Purchase-page display line:** the linked invoice grand total
/// ([PurchaseEntity.totalAmount], GST included when applied) so the card
/// matches the amount shown on the purchase cart tile. Falls back to the
/// stock-cost line when no invoice snapshot is linked.
///
/// Pack sticky-footer / create-purchase GST invoice math stays in
/// [PurchaseLineTotal] / [PurchaseTaxCalculator]; this helper is display and
/// period aggregation only.
enum PurchaseTotalsPeriod { all, today, thisMonth, thisYear, custom }

abstract final class PurchaseTotalsMath {
  PurchaseTotalsMath._();

  /// Single batch / purchase card line total.
  static double batchLineTotal({
    required double quantityPurchased,
    required double purchasePrice,
  }) =>
      quantityPurchased * purchasePrice;

  /// Sum of batch line totals (dashboard period / exclusive stock cost).
  static double sumBatchLineTotals(
    Iterable<({double quantityPurchased, double purchasePrice})> lines,
  ) {
    var total = 0.0;
    for (final line in lines) {
      total += batchLineTotal(
        quantityPurchased: line.quantityPurchased,
        purchasePrice: line.purchasePrice,
      );
    }
    return total;
  }

  /// Purchase card / TOTAL VALUE / report line: invoice total incl. GST.
  ///
  /// [invoiceTotalAmount] is [PurchaseEntity.displayTotalAmount] when the
  /// batch is linked to its invoice. Legacy batches with no invoice keep
  /// `quantityPurchased × purchasePrice`.
  static double displayLineTotal({
    required double quantityPurchased,
    required double purchasePrice,
    double? invoiceTotalAmount,
  }) {
    if (invoiceTotalAmount != null && invoiceTotalAmount > 0) {
      return invoiceTotalAmount;
    }
    return batchLineTotal(
      quantityPurchased: quantityPurchased,
      purchasePrice: purchasePrice,
    );
  }

  /// Unit rate that multiplies back to [displayLineTotal].
  static double displayUnitPrice({
    required double quantityPurchased,
    required double purchasePrice,
    double? invoiceTotalAmount,
  }) {
    if (quantityPurchased <= 0) return purchasePrice;
    return displayLineTotal(
          quantityPurchased: quantityPurchased,
          purchasePrice: purchasePrice,
          invoiceTotalAmount: invoiceTotalAmount,
        ) /
        quantityPurchased;
  }

  /// Sum of already-resolved purchase-page display line totals.
  static double sumDisplayLineTotals(Iterable<double> lineTotals) {
    var total = 0.0;
    for (final line in lineTotals) {
      total += line;
    }
    return total;
  }

  /// Whether [purchaseDate] belongs in the Purchase page period filter.
  static bool matchesPeriod({
    required DateTime purchaseDate,
    required PurchaseTotalsPeriod period,
    DateTime? customStart,
    DateTime? customEnd,
    DateTime? now,
  }) {
    final clock = now ?? DateTime.now();
    switch (period) {
      case PurchaseTotalsPeriod.all:
        return true;
      case PurchaseTotalsPeriod.today:
        return purchaseDate.year == clock.year &&
            purchaseDate.month == clock.month &&
            purchaseDate.day == clock.day;
      case PurchaseTotalsPeriod.thisMonth:
        return purchaseDate.year == clock.year &&
            purchaseDate.month == clock.month;
      case PurchaseTotalsPeriod.thisYear:
        return purchaseDate.year == clock.year;
      case PurchaseTotalsPeriod.custom:
        if (customStart == null) return true;
        final start = DateTime(
          customStart.year,
          customStart.month,
          customStart.day,
        );
        final end = customEnd != null
            ? DateTime(
                customEnd.year,
                customEnd.month,
                customEnd.day,
                23,
                59,
                59,
              )
            : DateTime(start.year, start.month, start.day, 23, 59, 59);
        return !purchaseDate.isBefore(start) && !purchaseDate.isAfter(end);
    }
  }

  /// Filter items by [matchesPeriod] using each item's purchase date.
  static List<T> filterByPeriod<T>(
    Iterable<T> items, {
    required DateTime Function(T item) purchaseDateOf,
    required PurchaseTotalsPeriod period,
    DateTime? customStart,
    DateTime? customEnd,
    DateTime? now,
    bool Function(T item)? extraKeep,
  }) {
    return items.where((item) {
      if (extraKeep != null && !extraKeep(item)) return false;
      return matchesPeriod(
        purchaseDate: purchaseDateOf(item),
        period: period,
        customStart: customStart,
        customEnd: customEnd,
        now: now,
      );
    }).toList();
  }
}
