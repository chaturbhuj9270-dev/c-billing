/// Matching helpers for bill ↔ ledger links.
///
/// [reverseTransactionsForBill] must not use bare [String.contains] on
/// descriptions: `Bill #local_1` would also match `Bill #local_10`.
class BillLedgerReference {
  BillLedgerReference._();

  /// True when [description] names exactly this bill key (e.g. `local_5`),
  /// not a longer key that shares a prefix (`local_50`).
  static bool descriptionMentionsBill(String? description, String billKey) {
    if (description == null || description.isEmpty || billKey.isEmpty) {
      return false;
    }
    final escaped = RegExp.escape(billKey);
    // "Bill #local_5" / "Payment for Bill #local_5" / "bill local_5"
    // Next char must not be another id character (digit / letter / _).
    final pattern = RegExp(
      '(?:Bill\\s*#|bill\\s+)$escaped(?![0-9A-Za-z_])',
      caseSensitive: false,
    );
    return pattern.hasMatch(description);
  }

  /// Expand `local_5` ↔ `5` so both reference forms match.
  static Set<String> referenceKeysFor(String billId) {
    if (billId.isEmpty) return const {};
    final keys = <String>{billId};
    if (billId.startsWith('local_')) {
      keys.add(billId.substring(6));
    } else {
      keys.add('local_$billId');
    }
    return keys;
  }
}
