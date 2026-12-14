import '../../../core/utils/money_paise.dart';
import '../../billing/domain/sale_return_math.dart';
import 'gst_monthly_rollup.dart';
import 'gst_tally_models.dart';

/// Pure-Dart Tally-style GST report builder (paise math, Section 49 set-off steps).
/// Does not write Drift/Firestore/ledger.
class GstTallyReportEngine {
  GstTallyReportEngine._();

  static const List<double> allowedRates = [0, 5, 18, 40];
  static const List<double> legacyRates = [12, 28];

  static bool isKnownRate(num rate) {
    final r = rate.toDouble();
    return allowedRates.contains(r) || legacyRates.contains(r);
  }

  /// Builds tax heads for one sale line from taxable + rate + interstate flag.
  static (int cgst, int sgst, int igst) taxSplit({
    required int taxablePaise,
    required double ratePercent,
    required bool isInterstate,
  }) {
    final total = gstPaise(taxablePaise, ratePercent);
    if (isInterstate) return (0, 0, total);
    final split = splitIntraGstPaise(total);
    return (split.$1, split.$2, 0);
  }

  /// Share of a sale bill still outstanding after sales returns (0..1), using
  /// the same [SaleReturnMath] ratio as [GstSummaryEngine] and the dashboard,
  /// so tally output tax is net of credit notes.
  static double saleNetFraction({
    required double totalAmount,
    required double finalAmount,
    double extraChargesTotal = 0,
    bool returnStatus = false,
    Iterable<({double sellingPrice, double returnedQuantity})> lines =
        const [],
  }) {
    if (returnStatus) return 0.0;
    final ratio = SaleReturnMath.chargeRatio(
      totalAmount: totalAmount,
      finalAmount: (finalAmount - extraChargesTotal).clamp(0.0, double.infinity),
    );
    final result = SaleReturnMath.billReturnedAndNet(
      finalAmount: finalAmount,
      chargeRatio: ratio,
      lines: lines,
    );
    if (finalAmount <= 0) return 1.0;
    final returnedFraction = (result.returned / finalAmount).clamp(0.0, 1.0);
    return (1.0 - returnedFraction).clamp(0.0, 1.0);
  }

  static GstTallyReport build({
    required DateTime from,
    required DateTime to,
    required String shopName,
    String? shopGstin,
    GstRegistrationType registrationType = GstRegistrationType.regular,
    required List<GstTallySaleLine> sales,
    required List<GstTallyPurchaseLine> purchases,
    required List<GstTallyExpenseLine> expenses,
    required List<GstTallySalaryLine> salaries,
  }) {
    final periodStart = DateTime(from.year, from.month, from.day);
    final periodEnd = DateTime(to.year, to.month, to.day, 23, 59, 59, 999);

    bool inPeriod(DateTime d) {
      final day = DateTime(d.year, d.month, d.day);
      return !day.isBefore(periodStart) &&
          !day.isAfter(DateTime(to.year, to.month, to.day));
    }

    final salesIn = sales.where((s) => inPeriod(s.date)).toList();
    final purchasesIn = purchases.where((p) => inPeriod(p.date)).toList();
    final expensesIn = expenses.where((e) => inPeriod(e.date)).toList();
    // Salary slips use month label; include all provided for the period snapshot.
    final salariesIn = List<GstTallySalaryLine>.from(salaries);

    if (registrationType == GstRegistrationType.composition) {
      return GstTallyReport(
        from: periodStart,
        to: periodEnd,
        shopName: shopName,
        shopGstin: shopGstin,
        registrationType: registrationType,
        outputTax: const MoneyHeads(),
        purchaseItc: const MoneyHeads(),
        expenseItc: const MoneyHeads(),
        totalItc: const MoneyHeads(),
        itcUsed: const MoneyHeads(),
        netPayable: const MoneyHeads(),
        carryForward: const MoneyHeads(),
        setOffSteps: const [],
        purchaseCostPaise: 0,
        expenseCostPaise: 0,
        grossSalaryPaise: 0,
        employerPfEsiPaise: 0,
        netProfitPaise: 0,
        employeeDeductionsPaise: 0,
        netPayPaise: 0,
        salaryCostToShopPaise: 0,
        salaryEntryCount: 0,
        sales: salesIn,
        purchases: purchasesIn,
        expenses: expensesIn,
        salaries: salariesIn,
        gstr3bDueDate: _dueDate(periodEnd),
        compositionNote:
            'Composition dealers file CMP-08 quarterly and do not use this GSTR-3B style report.',
      );
    }

    final outputByMonth = <int, MoneyHeads>{};
    final itcByMonth = <int, MoneyHeads>{};
    void addTo(Map<int, MoneyHeads> map, DateTime date, MoneyHeads heads) {
      final key = GstMonthlyRollup.monthKey(date);
      map[key] = (map[key] ?? const MoneyHeads()) + heads;
    }

    var output = const MoneyHeads();
    for (final s in salesIn) {
      final heads = MoneyHeads(
        taxablePaise: s.taxablePaise,
        cgstPaise: s.cgstPaise,
        sgstPaise: s.sgstPaise,
        igstPaise: s.igstPaise,
      );
      output += heads;
      addTo(outputByMonth, s.date, heads);
    }

    var purchaseItc = const MoneyHeads();
    var purchaseCost = 0;
    for (final p in purchasesIn) {
      purchaseCost += p.costPaise;
      if (p.claimItc) {
        final heads = MoneyHeads(
          taxablePaise: p.taxablePaise,
          cgstPaise: p.cgstPaise,
          sgstPaise: p.sgstPaise,
          igstPaise: p.igstPaise,
        );
        purchaseItc += heads;
        addTo(itcByMonth, p.date, heads);
      }
    }

    var expenseItc = const MoneyHeads();
    var expenseCost = 0;
    for (final e in expensesIn) {
      expenseCost += e.costPaise;
      if (e.claimItc && e.gstPaise > 0) {
        final MoneyHeads heads;
        if (e.isInterstate) {
          heads = MoneyHeads(
            taxablePaise: e.amountPaise,
            igstPaise: e.gstPaise,
          );
        } else {
          final split = splitIntraGstPaise(e.gstPaise);
          heads = MoneyHeads(
            taxablePaise: e.amountPaise,
            cgstPaise: split.$1,
            sgstPaise: split.$2,
          );
        }
        expenseItc += heads;
        addTo(itcByMonth, e.date, heads);
      }
    }

    final totalItc = purchaseItc + expenseItc;
    final _SetOffResult setOff;
    final List<GstMonthlySetOff> monthly;
    if (GstMonthlyRollup.spansSingleMonth(periodStart, periodEnd)) {
      setOff = _computeSetOff(output: output, itc: totalItc);
      final key = GstMonthlyRollup.monthKey(periodStart);
      monthly = [
        GstMonthlySetOff(
          month: GstMonthlyRollup.monthStart(key),
          label: GstMonthlyRollup.monthLabel(key),
          outputTax: output,
          itc: totalItc,
          openingCredit: const MoneyHeads(),
          itcUsed: setOff.itcUsed,
          netPayable: setOff.payable,
          carryForward: setOff.carryForward,
          steps: setOff.steps,
        ),
      ];
    } else {
      monthly = _computeMonthlySetOff(
        outputByMonth: outputByMonth,
        itcByMonth: itcByMonth,
      );
      setOff = _rollUpMonthly(monthly);
    }

    var grossSalary = 0;
    var empDed = 0;
    var employer = 0;
    var netPay = 0;
    for (final s in salariesIn) {
      grossSalary += s.grossPaise;
      empDed += s.employeePfPaise + s.employeeEsiPaise + s.tdsPaise;
      employer += s.employerCostPaise;
      netPay += s.netPayPaise;
    }
    final salaryCost = grossSalary + employer;
    final profit =
        output.taxablePaise - purchaseCost - expenseCost - grossSalary - employer;

    return GstTallyReport(
      from: periodStart,
      to: periodEnd,
      shopName: shopName,
      shopGstin: shopGstin,
      registrationType: registrationType,
      outputTax: output,
      purchaseItc: purchaseItc,
      expenseItc: expenseItc,
      totalItc: totalItc,
      itcUsed: setOff.itcUsed,
      netPayable: setOff.payable,
      carryForward: setOff.carryForward,
      setOffSteps: setOff.steps,
      purchaseCostPaise: purchaseCost,
      expenseCostPaise: expenseCost,
      grossSalaryPaise: grossSalary,
      employerPfEsiPaise: employer,
      netProfitPaise: profit,
      employeeDeductionsPaise: empDed,
      netPayPaise: netPay,
      salaryCostToShopPaise: salaryCost,
      salaryEntryCount: salariesIn.length,
      sales: salesIn,
      purchases: purchasesIn,
      expenses: expensesIn,
      salaries: salariesIn,
      gstr3bDueDate: _dueDate(periodEnd),
      monthlySetOff: monthly,
    );
  }

  /// Runs the Section 49 set-off once per calendar month (GSTR-3B is
  /// monthly), adding each month's closing credit to the next month's ITC.
  static List<GstMonthlySetOff> _computeMonthlySetOff({
    required Map<int, MoneyHeads> outputByMonth,
    required Map<int, MoneyHeads> itcByMonth,
  }) {
    final keys = GstMonthlyRollup.sortedMonthKeys([
      ...outputByMonth.keys,
      ...itcByMonth.keys,
    ]);
    final months = <GstMonthlySetOff>[];
    var opening = const MoneyHeads();
    for (final key in keys) {
      final out = outputByMonth[key] ?? const MoneyHeads();
      final itc = itcByMonth[key] ?? const MoneyHeads();
      final available = MoneyHeads(
        cgstPaise: itc.cgstPaise + opening.cgstPaise,
        sgstPaise: itc.sgstPaise + opening.sgstPaise,
        igstPaise: itc.igstPaise + opening.igstPaise,
      );
      final r = _computeSetOff(output: out, itc: available);
      months.add(
        GstMonthlySetOff(
          month: GstMonthlyRollup.monthStart(key),
          label: GstMonthlyRollup.monthLabel(key),
          outputTax: out,
          itc: itc,
          openingCredit: opening,
          itcUsed: r.itcUsed,
          netPayable: r.payable,
          carryForward: r.carryForward,
          steps: r.steps,
        ),
      );
      opening = r.carryForward;
    }
    return months;
  }

  /// Period totals from a monthly chain: cash payable and ITC used are summed,
  /// carry-forward is the last month's closing credit. Steps keep only the
  /// non-zero set-offs, prefixed with the month label, so the PDF/CSV
  /// section 6 reads as the month-by-month chain.
  static _SetOffResult _rollUpMonthly(List<GstMonthlySetOff> months) {
    var payable = const MoneyHeads();
    var used = const MoneyHeads();
    final steps = <GstSetOffStep>[];
    for (final m in months) {
      payable += m.netPayable;
      used += m.itcUsed;
      for (final s in m.steps) {
        if (s.amountPaise == 0) continue;
        steps.add(
          GstSetOffStep(
            from: s.from,
            to: s.to,
            amountPaise: s.amountPaise,
            label: '${m.label}: ${s.label}',
          ),
        );
      }
    }
    return _SetOffResult(
      payable: payable,
      carryForward: months.isEmpty ? const MoneyHeads() : months.last.carryForward,
      itcUsed: used,
      steps: steps,
    );
  }

  static DateTime _dueDate(DateTime periodEnd) {
    final next = DateTime(periodEnd.year, periodEnd.month + 1, 20);
    return DateTime(next.year, next.month, 20);
  }

  static _SetOffResult _computeSetOff({
    required MoneyHeads output,
    required MoneyHeads itc,
  }) {
    var outI = output.igstPaise;
    var outC = output.cgstPaise;
    var outS = output.sgstPaise;
    var crI = itc.igstPaise;
    var crC = itc.cgstPaise;
    var crS = itc.sgstPaise;

    final steps = <GstSetOffStep>[];

    void step(GstSetOffFrom from, GstSetOffTo to, int amount, String label) {
      steps.add(
        GstSetOffStep(from: from, to: to, amountPaise: amount, label: label),
      );
    }

    // IGST credit -> IGST, CGST, SGST
    final i2i = _min(crI, outI);
    crI -= i2i;
    outI -= i2i;
    step(GstSetOffFrom.igst, GstSetOffTo.igst, i2i, 'IGST credit used against IGST');

    final i2c = _min(crI, outC);
    crI -= i2c;
    outC -= i2c;
    step(GstSetOffFrom.igst, GstSetOffTo.cgst, i2c, 'IGST credit used against CGST');

    final i2s = _min(crI, outS);
    crI -= i2s;
    outS -= i2s;
    step(GstSetOffFrom.igst, GstSetOffTo.sgst, i2s, 'IGST credit used against SGST');

    // CGST credit -> CGST, IGST (never SGST)
    final c2c = _min(crC, outC);
    crC -= c2c;
    outC -= c2c;
    step(GstSetOffFrom.cgst, GstSetOffTo.cgst, c2c, 'CGST credit used against CGST');

    final c2i = _min(crC, outI);
    crC -= c2i;
    outI -= c2i;
    step(GstSetOffFrom.cgst, GstSetOffTo.igst, c2i, 'CGST credit used against IGST');

    // SGST credit -> SGST, IGST (never CGST)
    final s2s = _min(crS, outS);
    crS -= s2s;
    outS -= s2s;
    step(GstSetOffFrom.sgst, GstSetOffTo.sgst, s2s, 'SGST credit used against SGST');

    final s2i = _min(crS, outI);
    crS -= s2i;
    outI -= s2i;
    step(GstSetOffFrom.sgst, GstSetOffTo.igst, s2i, 'SGST credit used against IGST');

    final used = MoneyHeads(
      cgstPaise: itc.cgstPaise - crC,
      sgstPaise: itc.sgstPaise - crS,
      igstPaise: itc.igstPaise - crI,
    );

    return _SetOffResult(
      payable: MoneyHeads(cgstPaise: outC, sgstPaise: outS, igstPaise: outI),
      carryForward: MoneyHeads(cgstPaise: crC, sgstPaise: crS, igstPaise: crI),
      itcUsed: used,
      steps: steps,
    );
  }

  static int _min(int a, int b) => a < b ? a : b;
}

class _SetOffResult {
  final MoneyHeads payable;
  final MoneyHeads carryForward;
  final MoneyHeads itcUsed;
  final List<GstSetOffStep> steps;

  const _SetOffResult({
    required this.payable,
    required this.carryForward,
    required this.itcUsed,
    required this.steps,
  });
}
