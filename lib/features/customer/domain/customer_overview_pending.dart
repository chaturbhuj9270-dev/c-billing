/// Overview "Pending Amount" for the Customers page (and dashboard parity).
///
/// Per-customer [currentPendingAmount] on the list already includes ledger
/// balance + open event dues. The overview total is the sum of those balances
/// that are still owed to the shop (positive only). Credits / advances
/// (negative balances) are not netted in — otherwise the card can show a
/// misleading negative total while customers still owe money.
double sumCustomerOverviewPending(Iterable<Map<String, dynamic>> customers) {
  var total = 0.0;
  for (final c in customers) {
    final pending = (c['currentPendingAmount'] as num?)?.toDouble() ?? 0.0;
    if (pending > 0) total += pending;
  }
  return total;
}

/// Same rule as [sumCustomerOverviewPending] for raw amounts (tests / callers
/// that already extracted the field).
double sumPositivePendingAmounts(Iterable<double> amounts) {
  var total = 0.0;
  for (final pending in amounts) {
    if (pending > 0) total += pending;
  }
  return total;
}
