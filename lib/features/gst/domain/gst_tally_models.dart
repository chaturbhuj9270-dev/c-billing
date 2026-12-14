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
  });

  int get totalPaise => taxablePaise + cgstPaise + sgstPaise + igstPaise;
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
  });

  bool get isComposition => registrationType == GstRegistrationType.composition;

  /// True when the period has any GST sales, purchases, expenses or salary lines.
  /// Used so My GST can show an empty-period state instead of a misleading ₹0 PDF.
  bool get hasActivity =>
      sales.isNotEmpty ||
      purchases.isNotEmpty ||
      expenses.isNotEmpty ||
      salaries.isNotEmpty;

  double get profitPercentOfSales => outputTax.taxablePaise == 0
      ? 0
      : (netProfitPaise * 10000 / outputTax.taxablePaise) / 100.0;
}
