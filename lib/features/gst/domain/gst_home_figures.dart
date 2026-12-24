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

  /// Cash payable by head. Adds up to [cashPayable].
  final double cgstPayable;
  final double sgstPayable;
  final double igstPayable;

  /// Part of [salesValue] billed without GST.
  final double nonGstSalesValue;
  final int nonGstSalesCount;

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
    this.cgstPayable = 0,
    this.sgstPayable = 0,
    this.igstPayable = 0,
    this.nonGstSalesValue = 0,
    this.nonGstSalesCount = 0,
  });

  bool get hasCashPayable => cashPayable > 0.005;

  double get gstSalesValue => salesValue - nonGstSalesValue;
  int get gstSalesCount => salesCount - nonGstSalesCount;

  static GstHomeFigures resolve(
    GstSummaryReport report,
    GstTallyReport? tally,
  ) => tally != null && !tally.isComposition
      ? GstHomeFigures.fromTally(tally)
      : GstHomeFigures.fromSummary(report);

  factory GstHomeFigures.fromTally(GstTallyReport t) {
    var purchases = 0;
    for (final p in t.allPurchases) {
      purchases += p.invoiceTotalPaise;
    }
    return GstHomeFigures(
      gstCollected: t.outputTax.totalGst,
      itcAvailable: t.totalItc.totalGst,
      itcUsed: t.itcUsed.totalGst,
      cashPayable: t.netPayable.totalGst,
      cgstPayable: t.netPayable.cgst,
      sgstPayable: t.netPayable.sgst,
      igstPayable: t.netPayable.igst,
      carryForward: t.carryForward.totalGst,
      salesValue: t.totalSalesPaise / 100.0,
      salesCount: t.sales.length + t.nonGstSales.length,
      nonGstSalesValue: t.nonGstSalesPaise / 100.0,
      nonGstSalesCount: t.nonGstSales.length,
      purchasesValue: purchases / 100.0,
      purchasesCount: t.allPurchases.where((p) => !p.isReturn).length,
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
      cgstPayable: net.hasNetPayable ? net.cgstPayable : 0,
      sgstPayable: net.hasNetPayable ? net.sgstPayable : 0,
      igstPayable: net.hasNetPayable ? net.igstPayable : 0,
      carryForward: net.totalCreditCarryForward,
      salesValue: r.outputTotals.invoiceTotal,
      salesCount: r.gstSalesInvoices,
      purchasesValue: purchases,
      purchasesCount: r.gstPurchaseEntries,
    );
  }
}
