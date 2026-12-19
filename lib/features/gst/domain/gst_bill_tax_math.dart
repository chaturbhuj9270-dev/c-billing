/// Pure helpers for GST report taxable value from a bill snapshot.
///
/// Taxable is always the **goods** base that matches Include vs Exclude GST
/// at bill generation — never `finalAmount − tax` (that inflates taxable by
/// labour / extra charges and rounding).
abstract final class GstBillTaxMath {
  /// Goods taxable value for GSTR-1 / Tally / HSN allocation.
  ///
  /// - Exclude GST: [totalAmount] is pre-tax goods; taxable = total − discount.
  /// - Include GST: [totalAmount] is tax-inclusive goods; strip stored tax
  ///   (and discount) to recover the exclusive base stamped on the bill.
  static double taxableValue({
    required bool isTaxInclusive,
    required double totalAmount,
    required double discountAmount,
    required double totalTaxAmount,
    double cgstAmount = 0,
    double sgstAmount = 0,
    double igstAmount = 0,
    double otherTaxAmount = 0,
  }) {
    final totalTax = totalTaxAmount > 0
        ? totalTaxAmount
        : (cgstAmount + sgstAmount + igstAmount + otherTaxAmount);
    if (isTaxInclusive) {
      return (totalAmount - totalTax - discountAmount).clamp(
        0.0,
        double.infinity,
      );
    }
    return (totalAmount - discountAmount).clamp(0.0, double.infinity);
  }
}
