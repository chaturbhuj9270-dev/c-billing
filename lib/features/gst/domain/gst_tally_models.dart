/// Domain models for the Tally-style shop GST report (CA PDF / fixture).
library;

enum GstRegistrationType { regular, composition }

enum GstSetOffFrom { igst, cgst, sgst }

enum GstSetOffTo { igst, cgst, sgst }

class MoneyHeads {
  final int taxablePaise;
  final int cgstPaise;
  final int sgstPaise;
  final int igstPaise;

  const MoneyHeads({
    this.taxablePaise = 0,
    this.cgstPaise = 0,
    this.sgstPaise = 0,
    this.igstPaise = 0,
  });

  int get totalGstPaise => cgstPaise + sgstPaise + igstPaise;

  MoneyHeads operator +(MoneyHeads o) => MoneyHeads(
        taxablePaise: taxablePaise + o.taxablePaise,
        cgstPaise: cgstPaise + o.cgstPaise,
        sgstPaise: sgstPaise + o.sgstPaise,
        igstPaise: igstPaise + o.igstPaise,
      );

  double get taxable => taxablePaise / 100.0;
  double get cgst => cgstPaise / 100.0;
  double get sgst => sgstPaise / 100.0;
  double get igst => igstPaise / 100.0;
  double get totalGst => totalGstPaise / 100.0;
}

class GstSetOffStep {
  final GstSetOffFrom from;
  final GstSetOffTo to;
  final int amountPaise;
  final String label;

  const GstSetOffStep({
    required this.from,
    required this.to,
    required this.amountPaise,
    required this.label,
  });

  double get amount => amountPaise / 100.0;
}

/// One calendar month's GSTR-3B set-off inside the report period.
/// [openingCredit] is the ITC carried in from the previous month in range.
class GstMonthlySetOff {
  final DateTime month;
  final String label;
  final MoneyHeads outputTax;
  final MoneyHeads itc;
  final MoneyHeads openingCredit;
  final MoneyHeads itcUsed;
  final MoneyHeads netPayable;
  final MoneyHeads carryForward;
  final List<GstSetOffStep> steps;

  const GstMonthlySetOff({
    required this.month,
    required this.label,
    required this.outputTax,
    required this.itc,
    required this.openingCredit,
    required this.itcUsed,
    required this.netPayable,
    required this.carryForward,
    required this.steps,
  });
}

/// Part of a sale bill at one GST rate (one item line). The parts of a bill
/// always add up to the bill's own taxable value and tax.
class GstTallyTaxPart {
  final double ratePercent;
  final String hsnCode;
  final String description;
  final String unit;
  final double quantity;
  final MoneyHeads heads;

  const GstTallyTaxPart({
    required this.ratePercent,
    this.hsnCode = '',
    this.description = '',
    this.unit = '',
    this.quantity = 0,
    required this.heads,
  });
}

class GstTallySaleLine {
  final DateTime date;
  final String invoiceNumber;
  final String customerName;
  final bool isInterstate;
  final int taxablePaise;
  final double ratePercent;
  final int cgstPaise;
  final int sgstPaise;
  final int igstPaise;
  final int cessPaise;

  /// Bill value after returns, including labour / delivery charges and round
  /// off. Null when the bill is only taxable value plus tax.
  final int? invoicePaise;
  final String? customerGstin;

  /// False for a bill saved without GST: listed, but never taxed here.
  final bool gstCharged;
  final List<GstTallyTaxPart> parts;

  const GstTallySaleLine({
    required this.date,
    required this.invoiceNumber,
    required this.customerName,
    required this.isInterstate,
    required this.taxablePaise,
    required this.ratePercent,
    required this.cgstPaise,
    required this.sgstPaise,
    required this.igstPaise,
    this.cessPaise = 0,
    this.invoicePaise,
    this.customerGstin,
    this.gstCharged = true,
    this.parts = const [],
  });

  int get totalPaise => taxablePaise + cgstPaise + sgstPaise + igstPaise;

  /// What the customer was billed, net of returns.
  int get billPaise => invoicePaise ?? (totalPaise + cessPaise);

  /// Labour, delivery, other charges and round off (no GST calculated on it).
  int get otherChargesPaise => billPaise - totalPaise - cessPaise;

  MoneyHeads get heads => MoneyHeads(
        taxablePaise: taxablePaise,
        cgstPaise: cgstPaise,
        sgstPaise: sgstPaise,
        igstPaise: igstPaise,
      );

  bool get isB2b => (customerGstin ?? '').trim().isNotEmpty;

  /// Item parts, or the whole bill as one part when items are unknown.
  List<GstTallyTaxPart> get taxParts => parts.isNotEmpty
      ? parts
      : [GstTallyTaxPart(ratePercent: ratePercent, heads: heads)];

  bool get hasMixedRates =>
      parts.map((p) => p.ratePercent).toSet().length > 1;
}

class GstTallyPurchaseLine {
  final DateTime date;
  final String billNumber;
  final String supplierName;
  final bool isInterstate;
  final int taxablePaise;
  final double ratePercent;
  final int cgstPaise;
  final int sgstPaise;
  final int igstPaise;
  final bool claimItc;
  final String? supplierGstin;

  /// False for a purchase entered without GST (no credit possible).
  final bool gstCharged;

  /// Goods sent back to the supplier: all amounts are negative.
  final bool isReturn;

  const GstTallyPurchaseLine({
    required this.date,
    required this.billNumber,
    required this.supplierName,
    required this.isInterstate,
    required this.taxablePaise,
    required this.ratePercent,
    required this.cgstPaise,
    required this.sgstPaise,
    required this.igstPaise,
    required this.claimItc,
    this.supplierGstin,
    this.gstCharged = true,
    this.isReturn = false,
  });

  int get invoiceTotalPaise => taxablePaise + cgstPaise + sgstPaise + igstPaise;
  int get itcPaise => claimItc ? (cgstPaise + sgstPaise + igstPaise) : 0;
  int get costPaise => invoiceTotalPaise - itcPaise;
}

class GstTallyExpenseLine {
  final DateTime date;
  final String category;
  final String description;
  final int amountPaise; // base / taxable when GST applied
  final double ratePercent;
  final int gstPaise;
  final bool claimItc;
  /// When true, expense GST is IGST (interstate); otherwise CGST+SGST split.
  final bool isInterstate;

  const GstTallyExpenseLine({
    required this.date,
    required this.category,
    required this.description,
    required this.amountPaise,
    required this.ratePercent,
    required this.gstPaise,
    required this.claimItc,
    this.isInterstate = false,
  });

  int get totalPaidPaise => amountPaise + gstPaise;
  int get itcPaise => claimItc ? gstPaise : 0;
  int get costPaise => totalPaidPaise - itcPaise;
}

class GstTallySalaryLine {
  final String monthLabel;
  final String employeeName;
  final int grossPaise;
  final int employeePfPaise;
  final int employeeEsiPaise;
  final int tdsPaise;
  final int employerPfPaise;
  final int employerEsiPaise;
  final bool paymentDone;
  final String paymentMethod; // cash | online

  const GstTallySalaryLine({
    required this.monthLabel,
    required this.employeeName,
    required this.grossPaise,
    required this.employeePfPaise,
    required this.employeeEsiPaise,
    required this.tdsPaise,
    required this.employerPfPaise,
    required this.employerEsiPaise,
    this.paymentDone = false,
    this.paymentMethod = 'cash',
  });

  int get netPayPaise =>
      grossPaise - employeePfPaise - employeeEsiPaise - tdsPaise;
  int get employerCostPaise => employerPfPaise + employerEsiPaise;
  int get costToShopPaise => grossPaise + employerCostPaise;
}

/// Money received for goods and services, before GST.
class GstTallyIncome {
  final int gstSalesPaise;
  final int nonGstSalesPaise;
  final int otherChargesPaise;

  const GstTallyIncome({
    this.gstSalesPaise = 0,
    this.nonGstSalesPaise = 0,
    this.otherChargesPaise = 0,
  });

  int get totalPaise => gstSalesPaise + nonGstSalesPaise + otherChargesPaise;
}

class GstTallyReport {
  final DateTime from;
  final DateTime to;
  final String shopName;
  final String? shopGstin;
  final GstRegistrationType registrationType;
  final MoneyHeads outputTax;
  final MoneyHeads purchaseItc;
  final MoneyHeads expenseItc;
  final MoneyHeads totalItc;
  final MoneyHeads itcUsed;
  final MoneyHeads netPayable;
  final MoneyHeads carryForward;
  final List<GstSetOffStep> setOffSteps;
  final int purchaseCostPaise;
  final int expenseCostPaise;
  final int grossSalaryPaise;
  final int employerPfEsiPaise;
  final int netProfitPaise;
  final int employeeDeductionsPaise;
  final int netPayPaise;
  final int salaryCostToShopPaise;
  final int salaryEntryCount;
  final List<GstTallySaleLine> sales;
  final List<GstTallyPurchaseLine> purchases;

  /// Bills saved without GST by a regular dealer. They carry no tax and never
  /// change [outputTax], but the register and totals must show them.
  final List<GstTallySaleLine> nonGstSales;
  final List<GstTallyPurchaseLine> nonGstPurchases;

  /// Value of goods returned by customers, already taken out of the lines.
  final int salesReturnsPaise;

  /// Purchase returns whose purchase is not in this period, so the credit to
  /// reverse is not known.
  final int unmatchedPurchaseReturns;
  final GstTallyIncome income;
  final List<GstTallyExpenseLine> expenses;
  final List<GstTallySalaryLine> salaries;
  final DateTime gstr3bDueDate;
  final String? compositionNote;

  /// Per-month set-off chain; [netPayable] is the sum of each month's cash
  /// payable and [carryForward] is the credit left after the last month.
  final List<GstMonthlySetOff> monthlySetOff;

  const GstTallyReport({
    required this.from,
    required this.to,
    required this.shopName,
    this.shopGstin,
    required this.registrationType,
    required this.outputTax,
    required this.purchaseItc,
    required this.expenseItc,
    required this.totalItc,
    required this.itcUsed,
    required this.netPayable,
    required this.carryForward,
    required this.setOffSteps,
    required this.purchaseCostPaise,
    required this.expenseCostPaise,
    required this.grossSalaryPaise,
    required this.employerPfEsiPaise,
    required this.netProfitPaise,
    required this.employeeDeductionsPaise,
    required this.netPayPaise,
    required this.salaryCostToShopPaise,
    required this.salaryEntryCount,
    required this.sales,
    required this.purchases,
    required this.expenses,
    required this.salaries,
    required this.gstr3bDueDate,
    this.compositionNote,
    this.monthlySetOff = const [],
    this.nonGstSales = const [],
    this.nonGstPurchases = const [],
    this.salesReturnsPaise = 0,
    this.unmatchedPurchaseReturns = 0,
    this.income = const GstTallyIncome(),
  });

  bool get isComposition => registrationType == GstRegistrationType.composition;

  /// Every sale bill of the period, oldest first.
  List<GstTallySaleLine> get allSales => _byDate([
        ...sales,
        ...nonGstSales,
      ], (s) => s.date);

  List<GstTallyPurchaseLine> get allPurchases => _byDate([
        ...purchases,
        ...nonGstPurchases,
      ], (p) => p.date);

  int get totalSalesPaise =>
      allSales.fold(0, (sum, s) => sum + s.billPaise);

  int get nonGstSalesPaise =>
      nonGstSales.fold(0, (sum, s) => sum + s.billPaise);

  static List<T> _byDate<T>(List<T> list, DateTime Function(T) date) {
    final indexed = list.indexed.toList()
      ..sort((a, b) {
        final byDate = date(a.$2).compareTo(date(b.$2));
        return byDate != 0 ? byDate : a.$1.compareTo(b.$1);
      });
    return [for (final (_, item) in indexed) item];
  }

  /// True when the period has any sales, purchases, expenses or salary lines.
  /// Used so My GST can show an empty-period state instead of a misleading ₹0 PDF.
  bool get hasActivity =>
      sales.isNotEmpty ||
      nonGstSales.isNotEmpty ||
      purchases.isNotEmpty ||
      nonGstPurchases.isNotEmpty ||
      expenses.isNotEmpty ||
      salaries.isNotEmpty;

  double get profitPercentOfSales => income.totalPaise == 0
      ? 0
      : (netProfitPaise * 10000 / income.totalPaise) / 100.0;
}
