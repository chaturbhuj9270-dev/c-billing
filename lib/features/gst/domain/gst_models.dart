/// Pure-Dart domain models for the GST module (GSTR-1, GSTR-2 ITC, GSTR-3B,
/// HSN Summary, IGST-first net payable set-off, and filing readiness checks).
library;

enum GstPeriodPreset { thisMonth, lastMonth, thisQuarter, thisFy, custom }

class GstPeriod {
  final DateTime start;
  final DateTime end;
  final GstPeriodPreset preset;
  final String label;

  const GstPeriod({
    required this.start,
    required this.end,
    required this.preset,
    required this.label,
  });

  /// Official GST Portal filing period string (`MMYYYY`), based on [end].
  String get fp =>
      '${end.month.toString().padLeft(2, '0')}${end.year.toString().padLeft(4, '0')}';

  /// Monthly GSTR-3B due date (20th of the month after [end]).
  DateTime get gstr3bDueDate {
    final next = DateTime(end.year, end.month + 1, 20);
    return DateTime(next.year, next.month, 20);
  }

  /// GSTR-1 is due on the 11th of the month after the period.
  DateTime get gstr1DueDate => DateTime(end.year, end.month + 1, 11);

  /// CMP-08 (composition) is due on the 18th after the quarter ends.
  DateTime get cmp08DueDate =>
      DateTime(end.year, ((end.month - 1) ~/ 3) * 3 + 4, 18);

  int get daysUntilGstr3bDue => daysUntil(gstr3bDueDate);

  static int daysUntil(DateTime due) {
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day);
    return due.difference(start).inDays;
  }

  /// True when [other] covers the same calendar days (time-of-day ignored).
  /// Used so exports never leave with a stale Month report after the user
  /// taps Quarter / Full year / Custom.
  bool sameCalendarRange(GstPeriod other) =>
      _sameDay(start, other.start) && _sameDay(end, other.end);

  /// File-name tag: `MMYYYY` for a single calendar month, else `YYYYMMDD_YYYYMMDD`
  /// so multi-month CA exports are not mislabelled as one filing period.
  String get exportFileTag {
    if (start.year == end.year && start.month == end.month) return fp;
    String ymd(DateTime d) =>
        '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';
    return '${ymd(start)}_${ymd(end)}';
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Builds a [GstPeriod] for an Indian GST filing preset.
  /// Indian Financial Year runs April 1 to March 31; QRMP quarters are
  /// Q1 (Apr-Jun), Q2 (Jul-Sep), Q3 (Oct-Dec), Q4 (Jan-Mar).
  factory GstPeriod.fromPreset(
    GstPeriodPreset preset, {
    DateTime? now,
    DateTime? customStart,
    DateTime? customEnd,
  }) {
    final ref = now ?? DateTime.now();
    DateTime startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);
    DateTime endOfDay(DateTime d) =>
        DateTime(d.year, d.month, d.day, 23, 59, 59, 999);

    switch (preset) {
      case GstPeriodPreset.thisMonth:
        final s = DateTime(ref.year, ref.month, 1);
        final e = endOfDay(DateTime(ref.year, ref.month + 1, 0));
        return GstPeriod(
          start: s,
          end: e,
          preset: preset,
          label: '${_monthShort(ref.month)} ${ref.year}',
        );

      case GstPeriodPreset.lastMonth:
        final prev = DateTime(ref.year, ref.month - 1, 1);
        final e = endOfDay(DateTime(prev.year, prev.month + 1, 0));
        return GstPeriod(
          start: prev,
          end: e,
          preset: preset,
          label: '${_monthShort(prev.month)} ${prev.year}',
        );

      case GstPeriodPreset.thisQuarter:
        // Indian FY quarters: Apr-Jun (Q1), Jul-Sep (Q2), Oct-Dec (Q3), Jan-Mar (Q4)
        final int qStartMonth;
        final int qNumber;
        if (ref.month >= 4 && ref.month <= 6) {
          qStartMonth = 4;
          qNumber = 1;
        } else if (ref.month >= 7 && ref.month <= 9) {
          qStartMonth = 7;
          qNumber = 2;
        } else if (ref.month >= 10 && ref.month <= 12) {
          qStartMonth = 10;
          qNumber = 3;
        } else {
          qStartMonth = 1;
          qNumber = 4;
        }
        final s = DateTime(ref.year, qStartMonth, 1);
        final e = endOfDay(DateTime(ref.year, qStartMonth + 3, 0));
        final fyStartYear = ref.month >= 4 ? ref.year : ref.year - 1;
        return GstPeriod(
          start: s,
          end: e,
          preset: preset,
          label:
              'Q$qNumber FY $fyStartYear-${((fyStartYear + 1) % 100).toString().padLeft(2, '0')}',
        );

      case GstPeriodPreset.thisFy:
        final fyStartYear = ref.month >= 4 ? ref.year : ref.year - 1;
        final s = DateTime(fyStartYear, 4, 1);
        final e = endOfDay(DateTime(fyStartYear + 1, 3, 31));
        return GstPeriod(
          start: s,
          end: e,
          preset: preset,
          label:
              'FY $fyStartYear-${((fyStartYear + 1) % 100).toString().padLeft(2, '0')}',
        );

      case GstPeriodPreset.custom:
        final s = startOfDay(customStart ?? DateTime(ref.year, ref.month, 1));
        final e = endOfDay(customEnd ?? ref);
        final safeStart = s.isAfter(e) ? startOfDay(e) : s;
        final safeEnd = e.isBefore(safeStart) ? endOfDay(safeStart) : e;
        return GstPeriod(
          start: safeStart,
          end: safeEnd,
          preset: preset,
          label:
              '${safeStart.day.toString().padLeft(2, '0')} ${_monthShort(safeStart.month)} - '
              '${safeEnd.day.toString().padLeft(2, '0')} ${_monthShort(safeEnd.month)} ${safeEnd.year}',
        );
    }
  }

  static String _monthShort(int m) {
    const names = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return names[(m - 1).clamp(0, 11)];
  }
}

class TaxHeadTotals {
  final double taxable;
  final double cgst;
  final double sgst;
  final double igst;
  final double cessOrOther;
  final double invoiceTotal;

  const TaxHeadTotals({
    required this.taxable,
    required this.cgst,
    required this.sgst,
    required this.igst,
    this.cessOrOther = 0.0,
    required this.invoiceTotal,
  });

  static const TaxHeadTotals zero = TaxHeadTotals(
    taxable: 0,
    cgst: 0,
    sgst: 0,
    igst: 0,
    cessOrOther: 0,
    invoiceTotal: 0,
  );

  double get totalTax => cgst + sgst + igst + cessOrOther;

  TaxHeadTotals operator +(TaxHeadTotals other) => TaxHeadTotals(
    taxable: taxable + other.taxable,
    cgst: cgst + other.cgst,
    sgst: sgst + other.sgst,
    igst: igst + other.igst,
    cessOrOther: cessOrOther + other.cessOrOther,
    invoiceTotal: invoiceTotal + other.invoiceTotal,
  );
}

/// Net GST payable / carry-forward credit after applying Indian GST set-off
/// rules (IGST ITC offsets IGST first, then CGST/SGST; CGST ITC offsets CGST
/// then IGST; SGST ITC offsets SGST then IGST; CGST and SGST never cross-offset).
class GstNetPayable {
  final TaxHeadTotals output;
  final TaxHeadTotals itc;
  final double igstPayable;
  final double cgstPayable;
  final double sgstPayable;
  final double cessPayable;
  final double igstCreditCarryForward;
  final double cgstCreditCarryForward;
  final double sgstCreditCarryForward;

  const GstNetPayable({
    required this.output,
    required this.itc,
    required this.igstPayable,
    required this.cgstPayable,
    required this.sgstPayable,
    required this.cessPayable,
    required this.igstCreditCarryForward,
    required this.cgstCreditCarryForward,
    required this.sgstCreditCarryForward,
  });

  double get totalPayable =>
      igstPayable + cgstPayable + sgstPayable + cessPayable;

  double get totalCreditCarryForward =>
      igstCreditCarryForward + cgstCreditCarryForward + sgstCreditCarryForward;

  bool get hasNetPayable => totalPayable > 0.005;
}

class Gstr1B2bRow {
  final String billId;
  final String invoiceNumber;
  final DateTime billDate;
  final String customerName;
  final String customerGstin;
  final String placeOfSupply;
  final bool isInterstate;
  final bool isTaxInclusive;
  final double effectiveRate;
  final double taxableValue;
  final double cgst;
  final double sgst;
  final double igst;
  final double cessOrOther;
  final double invoiceValue;

  const Gstr1B2bRow({
    required this.billId,
    required this.invoiceNumber,
    required this.billDate,
    required this.customerName,
    required this.customerGstin,
    required this.placeOfSupply,
    required this.isInterstate,
    required this.isTaxInclusive,
    required this.effectiveRate,
    required this.taxableValue,
    required this.cgst,
    required this.sgst,
    required this.igst,
    this.cessOrOther = 0.0,
    required this.invoiceValue,
  });

  double get totalTax => cgst + sgst + igst + cessOrOther;
}

class Gstr1B2csRow {
  final String placeOfSupply;
  final bool isInterstate;
  final bool isB2cl;
  final double rate;
  final int invoiceCount;
  final double taxableValue;
  final double cgst;
  final double sgst;
  final double igst;
  final double cessOrOther;
  final double invoiceValue;

  const Gstr1B2csRow({
    required this.placeOfSupply,
    required this.isInterstate,
    this.isB2cl = false,
    required this.rate,
    required this.invoiceCount,
    required this.taxableValue,
    required this.cgst,
    required this.sgst,
    required this.igst,
    this.cessOrOther = 0.0,
    required this.invoiceValue,
  });

  double get totalTax => cgst + sgst + igst + cessOrOther;
  String get supplyType => isInterstate ? 'INTER' : 'INTRA';
}

class Gstr1CdnRow {
  final String billId;
  final String invoiceNumber;
  final DateTime noteDate;
  final String customerName;
  final String? customerGstin;
  final bool isRegistered;
  final String placeOfSupply;
  final bool isInterstate;
  final double effectiveRate;
  final double taxableValue;
  final double cgst;
  final double sgst;
  final double igst;
  final double cessOrOther;
  final double noteValue;

  const Gstr1CdnRow({
    required this.billId,
    required this.invoiceNumber,
    required this.noteDate,
    required this.customerName,
    this.customerGstin,
    required this.isRegistered,
    required this.placeOfSupply,
    required this.isInterstate,
    required this.effectiveRate,
    required this.taxableValue,
    required this.cgst,
    required this.sgst,
    required this.igst,
    this.cessOrOther = 0.0,
    required this.noteValue,
  });

  double get totalTax => cgst + sgst + igst + cessOrOther;
}

class GstHsnRow {
  final String hsnCode;
  final String description;
  final String uqc;
  final double totalQuantity;
  final double taxableValue;
  final double cgst;
  final double sgst;
  final double igst;
  final double cessOrOther;
  final double totalValue;

  const GstHsnRow({
    required this.hsnCode,
    required this.description,
    required this.uqc,
    required this.totalQuantity,
    required this.taxableValue,
    required this.cgst,
    required this.sgst,
    required this.igst,
    this.cessOrOther = 0.0,
    required this.totalValue,
  });

  double get totalTax => cgst + sgst + igst + cessOrOther;
}

class Gstr2PurchaseRow {
  final String purchaseId;
  final DateTime purchaseDate;
  final String supplierName;
  final String? supplierGstin;
  final String productName;
  final String? hsnCode;
  final bool isTaxInclusive;
  final bool isInterstate;
  final double taxableValue;
  final double cgst;
  final double sgst;
  final double igst;
  final double cessOrOther;
  final double invoiceValue;

  /// When false, listed in GSTR-2 register but excluded from Eligible ITC exports.
  final bool claimItc;

  const Gstr2PurchaseRow({
    required this.purchaseId,
    required this.purchaseDate,
    required this.supplierName,
    this.supplierGstin,
    required this.productName,
    this.hsnCode,
    required this.isTaxInclusive,
    required this.isInterstate,
    required this.taxableValue,
    required this.cgst,
    required this.sgst,
    required this.igst,
    this.cessOrOther = 0.0,
    required this.invoiceValue,
    this.claimItc = true,
  });

  double get totalTax => cgst + sgst + igst + cessOrOther;
}

enum GstAuditSeverity { error, warning, info }

class GstAuditIssue {
  final String code;
  final GstAuditSeverity severity;
  final String title;
  final String detail;
  final int count;

  const GstAuditIssue({
    required this.code,
    required this.severity,
    required this.title,
    required this.detail,
    this.count = 1,
  });
}

/// Pure-Dart sale line input for [GstSummaryEngine].
class GstSaleLineInput {
  final String productName;
  final String? hsnCode;
  final String? unit;
  final double quantity;
  final double returnedQuantity;
  final double sellingPrice;
  final double subtotal;
  final double cgstPercent;
  final double sgstPercent;

  const GstSaleLineInput({
    required this.productName,
    this.hsnCode,
    this.unit,
    required this.quantity,
    this.returnedQuantity = 0.0,
    required this.sellingPrice,
    required this.subtotal,
    this.cgstPercent = 0.0,
    this.sgstPercent = 0.0,
  });
}

/// Pure-Dart sale bill input for [GstSummaryEngine].
class GstSaleInput {
  final String id;
  final String invoiceNumber;
  final DateTime billDate;
  final String customerName;
  final String? customerGstin;
  final String? placeOfSupply;
  final bool isGstApplied;
  final bool isTaxInclusive;
  final bool isInterstate;
  final bool returnStatus;
  final DateTime? returnDate;
  final double totalAmount;
  final double discountAmount;
  final double extraChargesTotal;
  final double finalAmount;
  final double cgstPercent;
  final double sgstPercent;
  final double igstPercent;
  final double cgstAmount;
  final double sgstAmount;
  final double igstAmount;
  final double otherTaxAmount;
  final double totalTaxAmount;
  final List<GstSaleLineInput> items;

  const GstSaleInput({
    required this.id,
    required this.invoiceNumber,
    required this.billDate,
    required this.customerName,
    this.customerGstin,
    this.placeOfSupply,
    required this.isGstApplied,
    required this.isTaxInclusive,
    required this.isInterstate,
    this.returnStatus = false,
    this.returnDate,
    required this.totalAmount,
    this.discountAmount = 0.0,
    this.extraChargesTotal = 0.0,
    required this.finalAmount,
    this.cgstPercent = 0.0,
    this.sgstPercent = 0.0,
    this.igstPercent = 0.0,
    this.cgstAmount = 0.0,
    this.sgstAmount = 0.0,
    this.igstAmount = 0.0,
    this.otherTaxAmount = 0.0,
    this.totalTaxAmount = 0.0,
    this.items = const [],
  });
}

/// Pure-Dart purchase input for [GstSummaryEngine].
class GstPurchaseInput {
  final String id;
  final DateTime purchaseDate;
  final String supplierName;
  final String? supplierGstin;
  final String productName;
  final String? productId;
  final String? hsnCode;
  final bool isGstApplied;
  final bool isTaxInclusive;
  final bool isInterstate;
  final double quantity;
  final double taxableValue;
  final double cgstAmount;
  final double sgstAmount;
  final double igstAmount;
  final double otherTaxAmount;
  final double totalTaxAmount;
  final double totalAmount;

  /// Only purchases with Claim ITC = Yes count towards ITC totals; all GST
  /// purchases are still listed in the GSTR-2 register and audit checks.
  final bool claimItc;

  const GstPurchaseInput({
    required this.id,
    required this.purchaseDate,
    required this.supplierName,
    this.supplierGstin,
    required this.productName,
    this.productId,
    this.hsnCode,
    required this.isGstApplied,
    required this.isTaxInclusive,
    required this.isInterstate,
    this.quantity = 0.0,
    required this.taxableValue,
    this.cgstAmount = 0.0,
    this.sgstAmount = 0.0,
    this.igstAmount = 0.0,
    this.otherTaxAmount = 0.0,
    this.totalTaxAmount = 0.0,
    required this.totalAmount,
    this.claimItc = true,
  });
}

/// Purchase return used to reverse claimable ITC (debit-note style).
class GstPurchaseReturnInput {
  final String id;
  final DateTime returnDate;
  final String supplierName;
  final String? productId;
  final String productName;
  final double quantity;
  final double amount;

  const GstPurchaseReturnInput({
    required this.id,
    required this.returnDate,
    required this.supplierName,
    this.productId,
    required this.productName,
    required this.quantity,
    required this.amount,
  });
}

class GstSummaryReport {
  final GstPeriod period;
  final String shopName;
  final String? shopGstin;
  final String? shopStateCode;
  final TaxHeadTotals grossOutputTotals;
  final TaxHeadTotals returnsTotals;
  final TaxHeadTotals outputTotals;
  final TaxHeadTotals itcTotals;
  final GstNetPayable netPayable;
  final List<Gstr1B2bRow> b2bRows;
  final List<Gstr1B2csRow> b2csRows;
  final List<Gstr1CdnRow> cdnRows;
  final List<GstHsnRow> hsnRows;
  final List<Gstr2PurchaseRow> purchaseRows;
  final List<GstAuditIssue> auditIssues;
  final int totalSalesInvoices;
  final int gstSalesInvoices;
  final int totalPurchaseEntries;
  final int gstPurchaseEntries;

  const GstSummaryReport({
    required this.period,
    required this.shopName,
    this.shopGstin,
    this.shopStateCode,
    required this.grossOutputTotals,
    required this.returnsTotals,
    required this.outputTotals,
    required this.itcTotals,
    required this.netPayable,
    required this.b2bRows,
    required this.b2csRows,
    required this.cdnRows,
    required this.hsnRows,
    required this.purchaseRows,
    required this.auditIssues,
    required this.totalSalesInvoices,
    required this.gstSalesInvoices,
    required this.totalPurchaseEntries,
    required this.gstPurchaseEntries,
  });

  /// GST sales or purchase rows in this period (non-GST bills are excluded
  /// from GST totals and from the shop-summary PDF).
  bool get hasGstActivity => gstSalesInvoices > 0 || gstPurchaseEntries > 0;

  /// Bills exist in the period but GST was off — explain why the PDF is ₹0.
  bool get hasNonGstOnlySales =>
      totalSalesInvoices > 0 && gstSalesInvoices == 0;
}
