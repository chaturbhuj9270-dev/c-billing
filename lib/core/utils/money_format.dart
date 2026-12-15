/// Display-only money formatting (always 2 decimal places).
///
/// Does **not** change FIFO / tax / pack invoice math — use full `double`
/// precision for calculations; call these only when showing or seeding
/// TextField text for prices / rates / amounts.
class MoneyFormat {
  MoneyFormat._();

  /// Always two decimal places. Null / empty → `'0.00'`.
  static String amount(num? value) {
    if (value == null) return '0.00';
    return value.toDouble().toStringAsFixed(2);
  }

  /// Rupee prefix + [amount]. Null → `'₹0.00'`.
  static String rupee(num? value) => '₹${amount(value)}';
}
