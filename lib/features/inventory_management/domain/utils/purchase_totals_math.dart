/// Canonical purchase aggregates for Purchase list TOTAL VALUE, day headers,
/// reports, and Dashboard purchase totals.
///
/// **Definition:** one batch line total is the stock-cost line shown on
/// Purchase cards: `quantityPurchased × purchasePrice` (base units × base unit
/// price stored on the batch). This matches invoice pre-tax / exclusive cost
/// for simple lines and pack buys after base conversion. It intentionally does
/// **not** use [PurchaseEntity.totalAmount] (which may include GST) so list
/// card totals, day headers, TOTAL VALUE, and Dashboard purchases stay aligned.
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

  /// Sum of batch line totals (TOTAL VALUE / day header / dashboard period).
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
