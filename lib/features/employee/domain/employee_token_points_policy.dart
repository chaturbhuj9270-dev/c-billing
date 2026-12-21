/// Employee token points from attributed bill sales.
///
/// Bill Settings stores the sale amount that earns [tokenQty] points.
/// Defaults match the previous fixed rule: ₹1000 of sales = 1 point.
/// Points are proportional, so ₹3000 at that rate is 3 points.
/// This math never writes the customer ledger.
abstract final class EmployeeTokenPointsPolicy {
  static const double defaultAmount = 1000;
  static const double defaultTokenQty = 1;

  static double resolveAmount(Object? raw) {
    final parsed = raw is num ? raw.toDouble() : double.tryParse('$raw');
    if (parsed == null || parsed <= 0) return defaultAmount;
    return parsed;
  }

  static double resolveTokenQty(Object? raw) {
    final parsed = raw is num ? raw.toDouble() : double.tryParse('$raw');
    if (parsed == null || parsed <= 0) return defaultTokenQty;
    return parsed;
  }

  static double pointsForSale({
    required double salesAmount,
    Object? amount,
    Object? tokenQty,
  }) {
    if (salesAmount <= 0) return 0;
    final unitAmount = resolveAmount(amount);
    final qty = resolveTokenQty(tokenQty);
    final points = (salesAmount / unitAmount) * qty;
    if (points <= 0) return 0;
    return double.parse(points.toStringAsFixed(4));
  }
}
