import 'gst_models.dart';
import 'gst_tally_models.dart';

/// Figures shown on the My GST home hero, "How we got this" bars and the
/// Sales / Purchases cards. Built from the [GstTallyReport] (same numbers as
/// the shop-summary PDF: Claim ITC filter, expense ITC, monthly set-off) when
/// it is loaded for a regular dealer, else from the [GstSummaryReport].
class GstHomeFigures {
  final double gstCollected;
  final double itcAvailable;
  final double itcUsed;
  final double cashPayable;
  final double carryForward;
  final double salesValue;
  final int salesCount;
  final double purchasesValue;
  final int purchasesCount;

  const GstHomeFigures({
    required this.gstCollected,
    required this.itcAvailable,
    required this.itcUsed,
    required this.cashPayable,
    required this.carryForward,
    required this.salesValue,
    required this.salesCount,
    required this.purchasesValue,
    required this.purchasesCount,
  });

  bool get hasCashPayable => cashPayable > 0.005;

  static GstHomeFigures resolve(
    GstSummaryReport report,
    GstTallyReport? tally,
  ) => tally != null && !tally.isComposition
      ? GstHomeFigures.fromTally(tally)
      : GstHomeFigures.fromSummary(report);

  factory GstHomeFigures.fromTally(GstTallyReport t) {
    var sales = 0;
    for (final s in t.sales) {
      sales += s.totalPaise;
    }
    var purchases = 0;
    for (final p in t.purchases) {
      purchases += p.invoiceTotalPaise;
    }
    return GstHomeFigures(
      gstCollected: t.outputTax.totalGst,
      itcAvailable: t.totalItc.totalGst,
      itcUsed: t.itcUsed.totalGst,
      cashPayable: t.netPayable.totalGst,
      carryForward: t.carryForward.totalGst,
      salesValue: sales / 100.0,
      salesCount: t.sales.length,
      purchasesValue: purchases / 100.0,
      purchasesCount: t.purchases.length,
    );
  }

  factory GstHomeFigures.fromSummary(GstSummaryReport r) {
    final net = r.netPayable;
    final cashPayable = net.hasNetPayable ? net.totalPayable : 0.0;
    // ITC used ≈ output GST minus cash still payable (same idea as Tally).
    final itcUsed = (r.outputTotals.totalTax - cashPayable).clamp(
      0.0,
      double.infinity,
    );
    var purchases = 0.0;
    for (final row in r.purchaseRows) {
      purchases += row.invoiceValue;
    }
    return GstHomeFigures(
      gstCollected: r.outputTotals.totalTax,
      itcAvailable: r.itcTotals.totalTax,
      itcUsed: itcUsed,
      cashPayable: cashPayable,
      carryForward: net.totalCreditCarryForward,
      salesValue: r.outputTotals.invoiceTotal,
      salesCount: r.gstSalesInvoices,
      purchasesValue: purchases,
      purchasesCount: r.gstPurchaseEntries,
    );
  }
}
