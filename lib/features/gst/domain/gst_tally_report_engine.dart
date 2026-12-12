import '../../../core/utils/money_paise.dart';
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

    var output = const MoneyHeads();
    for (final s in salesIn) {
      output += MoneyHeads(
        taxablePaise: s.taxablePaise,
        cgstPaise: s.cgstPaise,
        sgstPaise: s.sgstPaise,
        igstPaise: s.igstPaise,
      );
    }

    var purchaseItc = const MoneyHeads();
    var purchaseCost = 0;
    for (final p in purchasesIn) {
      purchaseCost += p.costPaise;
      if (p.claimItc) {
        purchaseItc += MoneyHeads(
          taxablePaise: p.taxablePaise,
          cgstPaise: p.cgstPaise,
          sgstPaise: p.sgstPaise,
          igstPaise: p.igstPaise,
        );
      }
    }

    var expenseItc = const MoneyHeads();
    var expenseCost = 0;
    for (final e in expensesIn) {
      expenseCost += e.costPaise;
      if (e.claimItc && e.gstPaise > 0) {
        final split = splitIntraGstPaise(e.gstPaise);
        expenseItc += MoneyHeads(
          taxablePaise: e.amountPaise,
          cgstPaise: split.$1,
          sgstPaise: split.$2,
        );
      }
    }

    final totalItc = purchaseItc + expenseItc;
    final setOff = _computeSetOff(output: output, itc: totalItc);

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
