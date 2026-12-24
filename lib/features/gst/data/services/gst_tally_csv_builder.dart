import '../../domain/gst_ca_workings.dart';
import '../../domain/gst_tally_models.dart';
import 'gst_tally_pdf_builder.dart';

/// UTF-8 BOM CSV with the same shop-summary sections as [GstTallyPdfBuilder]
/// (output/ITC/net/profit/salary/set-off + sales/purchase/expense/salary registers).
class GstTallyCsvBuilder {
  GstTallyCsvBuilder._();

  static String build(GstTallyReport report) {
    final buf = StringBuffer('\uFEFF');
    final n = GstTallyPdfBuilder.formatPaise;
    final period =
        '${GstTallyPdfBuilder.formatDate(report.from)} to ${GstTallyPdfBuilder.formatDate(report.to)}';
    final gstin = (report.shopGstin?.trim().isNotEmpty ?? false)
        ? report.shopGstin!.trim()
        : '(enter your GSTIN)';

    void row(List<Object?> cells) => buf.writeln(_csvRow(cells));
    void blank() => buf.writeln();

    row([GstTallyPdfBuilder.title]);
    row([GstTallyPdfBuilder.subtitle]);
    blank();
    row(['Shop name', report.shopName.isEmpty ? 'My Shop' : report.shopName]);
    row(['Period', period]);
    row(['GSTIN', gstin]);
    row(['Return', GstTallyPdfBuilder.returnLabel(report)]);
    blank();

    if (report.isComposition) {
      row(['COMPOSITION DEALER']);
      row([
        report.compositionNote ??
            'Composition dealers file CMP-08 quarterly and do not use this GSTR-3B style report.',
      ]);
      blank();
    } else {
      row(['GST TO PAY IN CASH', n(report.netPayable.totalGstPaise)]);
      row([
        'File GSTR-3B and pay by',
        GstTallyPdfBuilder.formatDate(report.gstr3bDueDate),
      ]);
      row([
        'File GSTR-1 by',
        GstTallyPdfBuilder.formatDate(GstTallyPdfBuilder.gstr1DueDate(report)),
      ]);
      row(['Total sales in this period', n(report.totalSalesPaise)]);
      row(['GST collected on sales', n(report.outputTax.totalGstPaise)]);
      row([
        'ITC balance carried forward',
        n(report.carryForward.totalGstPaise),
      ]);
      blank();

      final points = GstCaWorkings.points(report, money: (p) => 'Rs. ${n(p)}');
      if (points.isNotEmpty) {
        row([GstCaWorkings.pointsTitle]);
        for (final p in points) {
          row([p]);
        }
        blank();
      }

      final o = report.outputTax;
      final used = GstTallyPdfBuilder.itcUsedAgainstOutput(report);
      final pay = report.netPayable;
      final cf = report.carryForward;

      row([GstTallyPdfBuilder.section1]);
      row([
        'Particulars',
        'Taxable Value (Rs)',
        'CGST',
        'SGST',
        'IGST',
        'Total GST',
      ]);
      for (final (label, m) in GstTallyPdfBuilder.outputRows(report)) {
        row([
          label,
          n(m.taxablePaise),
          n(m.cgstPaise),
          n(m.sgstPaise),
          n(m.igstPaise),
          n(m.totalGstPaise),
        ]);
      }
      blank();

      row([GstTallyPdfBuilder.section2]);
      row([
        'Particulars',
        'Taxable Value (Rs)',
        'CGST',
        'SGST',
        'IGST',
        'Total GST',
      ]);
      row([
        'Purchases (Claim ITC = Yes)',
        n(report.purchaseItc.taxablePaise),
        n(report.purchaseItc.cgstPaise),
        n(report.purchaseItc.sgstPaise),
        n(report.purchaseItc.igstPaise),
        n(report.purchaseItc.totalGstPaise),
      ]);
      row([
        'Expenses (Claim ITC = Yes)',
        n(report.expenseItc.taxablePaise),
        n(report.expenseItc.cgstPaise),
        n(report.expenseItc.sgstPaise),
        n(report.expenseItc.igstPaise),
        n(report.expenseItc.totalGstPaise),
      ]);
      row([
        'Total ITC available',
        n(report.totalItc.taxablePaise),
        n(report.totalItc.cgstPaise),
        n(report.totalItc.sgstPaise),
        n(report.totalItc.igstPaise),
        n(report.totalItc.totalGstPaise),
      ]);
      blank();

      row([GstTallyPdfBuilder.section3]);
      row(['Particulars', 'CGST', 'SGST', 'IGST', 'Total GST']);
      row([
        'Output tax (from 1)',
        n(o.cgstPaise),
        n(o.sgstPaise),
        n(o.igstPaise),
        n(o.totalGstPaise),
      ]);
      row([
        'Less: ITC used',
        n(used.cgstPaise),
        n(used.sgstPaise),
        n(used.igstPaise),
        n(used.totalGstPaise),
      ]);
      row([
        'NET GST TO PAY IN CASH',
        n(pay.cgstPaise),
        n(pay.sgstPaise),
        n(pay.igstPaise),
        n(pay.totalGstPaise),
      ]);
      row([
        'ITC balance carried forward',
        n(cf.cgstPaise),
        n(cf.sgstPaise),
        n(cf.igstPaise),
        n(cf.totalGstPaise),
      ]);
      blank();

      row([GstTallyPdfBuilder.section4]);
      row(['Particulars', 'Amount (Rs)']);
      for (final (label, paise) in GstTallyPdfBuilder.incomeRows(report)) {
        row([label, n(paise)]);
      }
      row([
        'Less: Purchases (stock cost, incl. GST not claimed)',
        n(report.purchaseCostPaise),
      ]);
      row([
        'Less: Expenses - rent, electricity etc. (incl. GST not claimed)',
        n(report.expenseCostPaise),
      ]);
      row(['Less: Employee salary (gross)', n(report.grossSalaryPaise)]);
      row(['Less: Employer PF and ESI', n(report.employerPfEsiPaise)]);
      row(['NET PROFIT (before income tax)', n(report.netProfitPaise)]);
      row([
        'Profit % of sales',
        '${report.profitPercentOfSales.toStringAsFixed(1)}%',
      ]);
      blank();

      row([GstTallyPdfBuilder.section5]);
      row(['Particulars', 'Amount (Rs)']);
      row(['Gross salary', n(report.grossSalaryPaise)]);
      row([
        'Less: PF, ESI and TDS deducted from employees',
        n(report.employeeDeductionsPaise),
      ]);
      row(['Net pay to employees', n(report.netPayPaise)]);
      row(['Employer PF and ESI contribution', n(report.employerPfEsiPaise)]);
      row(['Total salary cost to shop', n(report.salaryCostToShopPaise)]);
      row(['Employee salary entries', report.salaryEntryCount]);
      blank();

      row([GstTallyPdfBuilder.section6]);
      row(['Step', 'Amount (Rs)']);
      for (final s in report.setOffSteps) {
        row([s.label, n(s.amountPaise)]);
      }
      blank();
    }

    for (final t in GstCaWorkings.tables(
      report,
      rate: GstTallyPdfBuilder.formatRate,
    )) {
      row([t.title]);
      row(t.headers);
      for (final cells in t.rows) {
        row([for (final c in cells) c is int ? n(c) : c]);
      }
      if (t.footnote != null) row([t.footnote]);
      blank();
    }

    row([GstTallyPdfBuilder.annexureTitle]);
    blank();

    // A. Sales register
    row([GstTallyPdfBuilder.registerSales]);
    row([
      'Date',
      'Invoice',
      'Customer',
      'Customer GSTIN',
      'Type',
      'Taxable (Rs)',
      'Rate (%)',
      'CGST',
      'SGST',
      'IGST',
      'Other charges (Rs)',
      'Total (Rs)',
    ]);
    for (final s in report.allSales) {
      row([
        GstTallyPdfBuilder.formatShortDate(s.date),
        s.invoiceNumber,
        s.customerName,
        s.customerGstin ?? '',
        s.isInterstate ? 'Other State' : 'Same State',
        n(s.taxablePaise),
        GstTallyPdfBuilder.saleRate(s),
        n(s.cgstPaise),
        n(s.sgstPaise),
        n(s.igstPaise),
        n(s.billPaise - s.totalPaise),
        n(s.billPaise),
      ]);
    }
    if (report.allSales.isNotEmpty) {
      for (final (label, l) in GstTallyPdfBuilder.saleTotals(report)) {
        String sum(int Function(GstTallySaleLine) f) =>
            n(l.fold(0, (t, s) => t + f(s)));
        row([
          label,
          '${l.length} bills',
          '',
          '',
          '',
          sum((s) => s.taxablePaise),
          '',
          sum((s) => s.cgstPaise),
          sum((s) => s.sgstPaise),
          sum((s) => s.igstPaise),
          sum((s) => s.billPaise - s.totalPaise),
          sum((s) => s.billPaise),
        ]);
      }
    } else {
      row(['No sales in this period.']);
    }
    blank();

    // B. Purchase register
    row([GstTallyPdfBuilder.registerPurchases]);
    row([
      'Date',
      'Bill',
      'Supplier',
      'Supplier GSTIN',
      'Type',
      'Taxable (Rs)',
      'Rate (%)',
      'CGST',
      'SGST',
      'IGST',
      'Total (Rs)',
      'ITC?',
    ]);
    var pTax = 0, pC = 0, pS = 0, pI = 0, pT = 0;
    for (final p in report.allPurchases) {
      pTax += p.taxablePaise;
      pC += p.cgstPaise;
      pS += p.sgstPaise;
      pI += p.igstPaise;
      pT += p.invoiceTotalPaise;
      row([
        GstTallyPdfBuilder.formatShortDate(p.date),
        p.billNumber,
        p.supplierName,
        p.supplierGstin ?? '',
        GstTallyPdfBuilder.purchaseType(p),
        n(p.taxablePaise),
        GstTallyPdfBuilder.purchaseRate(p),
        n(p.cgstPaise),
        n(p.sgstPaise),
        n(p.igstPaise),
        n(p.invoiceTotalPaise),
        p.claimItc ? 'Yes' : 'No',
      ]);
    }
    if (report.allPurchases.isNotEmpty) {
      row([
        'Total',
        '',
        '',
        '',
        '',
        n(pTax),
        '',
        n(pC),
        n(pS),
        n(pI),
        n(pT),
        '',
      ]);
    } else {
      row(['No purchases in this period.']);
    }
    blank();

    // C. Expenses register
    row([GstTallyPdfBuilder.registerExpenses]);
    row([
      'Date',
      'Category',
      'Description',
      'Amount (Rs)',
      'Rate (%)',
      'GST paid',
      'Total (Rs)',
      'ITC?',
    ]);
    var eAmt = 0, eGst = 0, eTot = 0;
    for (final e in report.expenses) {
      eAmt += e.amountPaise;
      eGst += e.gstPaise;
      eTot += e.totalPaidPaise;
      row([
        GstTallyPdfBuilder.formatShortDate(e.date),
        e.category,
        e.description,
        n(e.amountPaise),
        GstTallyPdfBuilder.formatRate(e.ratePercent),
        n(e.gstPaise),
        n(e.totalPaidPaise),
        e.claimItc ? 'Yes' : 'No',
      ]);
    }
    if (report.expenses.isNotEmpty) {
      row(['Total', '', '', n(eAmt), '', n(eGst), n(eTot), '']);
    } else {
      row(['No expenses in this period.']);
    }
    blank();

    // D. Salary register
    row([GstTallyPdfBuilder.registerSalary]);
    row([
      'Month',
      'Employee',
      'Gross (Rs)',
      'PF (emp)',
      'ESI (emp)',
      'TDS',
      'Net pay (Rs)',
      'Employer PF+ESI',
      'Cost to shop (Rs)',
    ]);
    var g = 0, pf = 0, esi = 0, tds = 0, net = 0, er = 0, cost = 0;
    for (final s in report.salaries) {
      g += s.grossPaise;
      pf += s.employeePfPaise;
      esi += s.employeeEsiPaise;
      tds += s.tdsPaise;
      net += s.netPayPaise;
      er += s.employerCostPaise;
      cost += s.costToShopPaise;
      row([
        s.monthLabel,
        s.employeeName,
        n(s.grossPaise),
        n(s.employeePfPaise),
        n(s.employeeEsiPaise),
        n(s.tdsPaise),
        n(s.netPayPaise),
        n(s.employerCostPaise),
        n(s.costToShopPaise),
      ]);
    }
    if (report.salaries.isNotEmpty) {
      row(['Total', '', n(g), n(pf), n(esi), n(tds), n(net), n(er), n(cost)]);
    } else {
      row(['No salary slips in this period.']);
    }
    blank();

    row(['Notes']);
    for (final note in GstTallyPdfBuilder.notes) {
      row([note]);
    }

    return buf.toString();
  }

  static String _csvRow(List<Object?> cells) {
    return cells
        .map((c) {
          final s = c?.toString() ?? '';
          if (s.contains(',') ||
              s.contains('"') ||
              s.contains('\n') ||
              s.contains('\r')) {
            return '"${s.replaceAll('"', '""')}"';
          }
          return s;
        })
        .join(',');
  }
}
