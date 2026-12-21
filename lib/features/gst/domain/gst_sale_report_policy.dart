/// Which saved bills belong on the GST / CMP-08 sales register.
///
/// Regular dealers file GSTR-1 from invoices where GST was charged
/// ([billGstApplied]). Composition dealers do not charge GST on the bill, so
/// every sale in the period is turnover and must still appear — tax stays the
/// stored snapshot (normally zero). This never rewrites bills or invents tax.
abstract final class GstSaleReportPolicy {
  static bool includeSaleInReport({
    required bool billGstApplied,
    required bool compositionDealer,
  }) =>
      billGstApplied || compositionDealer;

  /// Report-only GST flag. Composition turnover bills stay tax-free; the flag
  /// only lets [GstSummaryEngine] list them. Stored bill rows are unchanged.
  static bool reportIsGstApplied({
    required bool billGstApplied,
    required bool compositionDealer,
  }) =>
      includeSaleInReport(
        billGstApplied: billGstApplied,
        compositionDealer: compositionDealer,
      );

  /// Tax details Sales tab opens on the first list that actually has rows,
  /// so walk-in B2CS invoices are not hidden behind an empty B2B filter.
  static int defaultSalesFilter({
    required int b2bCount,
    required int b2csCount,
    required int cdnCount,
  }) {
    if (b2bCount > 0) return 0;
    if (b2csCount > 0) return 1;
    if (cdnCount > 0) return 2;
    return 0;
  }
}
