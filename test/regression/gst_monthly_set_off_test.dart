import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/core/utils/money_paise.dart';
import 'package:c_billing/features/gst/data/services/gst_tally_pdf_builder.dart';
import 'package:c_billing/features/gst/domain/gst_home_figures.dart';
import 'package:c_billing/features/gst/domain/gst_models.dart';
import 'package:c_billing/features/gst/domain/gst_monthly_rollup.dart';
import 'package:c_billing/features/gst/domain/gst_summary_engine.dart';
import 'package:c_billing/features/gst/domain/gst_tally_models.dart';
import 'package:c_billing/features/gst/domain/gst_tally_report_engine.dart';

/// Month A (Nov 2026): output 900+900, ITC 180+180 -> cash 1,440, CF 0.
/// Month B (Dec 2026): output 90+90, ITC 1,800+1,800 -> cash 0, CF 3,420.
/// One set-off on the summed totals would wrongly give cash 0, CF 1,980.
void main() {
  group('GstMonthlyRollup', () {
    test('month keys, labels and single-month detection', () {
      final k = GstMonthlyRollup.monthKey(DateTime(2026, 12, 31, 23, 59));
      expect(GstMonthlyRollup.monthStart(k), DateTime(2026, 12, 1));
      expect(GstMonthlyRollup.monthLabel(k), 'Dec 2026');
      expect(
        GstMonthlyRollup.monthKey(DateTime(2027, 1, 1)),
        k + 1,
      );
      expect(
        GstMonthlyRollup.spansSingleMonth(
          DateTime(2026, 12, 1),
          DateTime(2026, 12, 31, 23, 59, 59, 999),
        ),
        isTrue,
      );
      expect(
        GstMonthlyRollup.spansSingleMonth(
          DateTime(2026, 11, 15),
          DateTime(2026, 12, 15),
        ),
        isFalse,
      );
      expect(GstMonthlyRollup.sortedMonthKeys([k + 1, k, k + 1]), [k, k + 1]);
    });
  });

  group('GstTallyReportEngine monthly set-off', () {
    final q3 = GstPeriod.fromPreset(
      GstPeriodPreset.thisQuarter,
      now: DateTime(2026, 12, 12),
    );

    test('two months: cash is the sum of monthly cash, CF is the last month',
        () {
      final r = _tally(q3.start, q3.end, _twoMonthSales, _twoMonthPurchases);

      expect(r.netPayable.cgstPaise, toPaise(720));
      expect(r.netPayable.sgstPaise, toPaise(720));
      expect(r.netPayable.totalGstPaise, toPaise(1440));
      expect(r.carryForward.cgstPaise, toPaise(1710));
      expect(r.carryForward.sgstPaise, toPaise(1710));
      expect(r.carryForward.totalGstPaise, toPaise(3420));

      // Period totals stay the sum of heads.
      expect(r.outputTax.totalGstPaise, toPaise(1980));
      expect(r.totalItc.totalGstPaise, toPaise(3960));
      expect(
        r.itcUsed.totalGstPaise,
        r.totalItc.totalGstPaise - r.carryForward.totalGstPaise,
      );
      // PDF/CSV section 3 "Less: ITC used" stays output minus cash payable.
      expect(
        GstTallyPdfBuilder.itcUsedAgainstOutput(r).totalGstPaise,
        r.itcUsed.totalGstPaise,
      );

      expect(r.monthlySetOff.map((m) => m.label), ['Nov 2026', 'Dec 2026']);
      expect(r.monthlySetOff[0].netPayable.totalGstPaise, toPaise(1440));
      expect(r.monthlySetOff[0].carryForward.totalGstPaise, 0);
      expect(r.monthlySetOff[1].netPayable.totalGstPaise, 0);
      expect(r.monthlySetOff[1].carryForward.totalGstPaise, toPaise(3420));

      expect(r.setOffSteps, isNotEmpty);
      for (final s in r.setOffSteps) {
        expect(s.amountPaise, greaterThan(0));
        expect(s.label, anyOf(startsWith('Nov 2026: '), startsWith('Dec 2026: ')));
      }
    });

    test('aggregated single set-off differs from the monthly chain', () {
      final monthly =
          _tally(q3.start, q3.end, _twoMonthSales, _twoMonthPurchases);
      final aggregated = _tally(
        DateTime(2026, 12, 1),
        DateTime(2026, 12, 31),
        _twoMonthSales.map(_toDec).toList(),
        _twoMonthPurchases.map(_toDecPurchase).toList(),
      );
      expect(aggregated.netPayable.totalGstPaise, 0);
      expect(aggregated.carryForward.totalGstPaise, toPaise(1980));
      expect(
        monthly.netPayable.totalGstPaise,
        isNot(aggregated.netPayable.totalGstPaise),
      );
      expect(
        monthly.carryForward.totalGstPaise,
        isNot(aggregated.carryForward.totalGstPaise),
      );
    });

    test('carry-forward chains into the next month in range', () {
      final r = _tally(
        DateTime(2026, 11, 1),
        DateTime(2027, 1, 31),
        [
          ..._twoMonthSales,
          _sale(DateTime(2027, 1, 10), 'S-JAN', 30000),
        ],
        _twoMonthPurchases,
      );
      // Jan output 2,700+2,700 less Dec CF 1,710+1,710 -> cash 1,980.
      expect(r.monthlySetOff.length, 3);
      expect(
        r.monthlySetOff[2].openingCredit.totalGstPaise,
        r.monthlySetOff[1].carryForward.totalGstPaise,
      );
      expect(r.monthlySetOff[2].netPayable.totalGstPaise, toPaise(1980));
      expect(r.netPayable.totalGstPaise, toPaise(3420));
      expect(r.carryForward.totalGstPaise, 0);
    });

    test('single month period keeps the one set-off path (7 steps)', () {
      final r = _tally(
        DateTime(2026, 12, 1),
        DateTime(2026, 12, 31),
        _twoMonthSales,
        _twoMonthPurchases,
      );
      expect(r.sales.length, 1);
      expect(r.netPayable.totalGstPaise, 0);
      expect(r.carryForward.totalGstPaise, toPaise(3420));
      expect(r.setOffSteps.length, 7);
      expect(r.setOffSteps.first.label, 'IGST credit used against IGST');
      expect(r.monthlySetOff.length, 1);
      expect(r.monthlySetOff.single.label, 'Dec 2026');
    });

    test('data in one month: Month / Quarter / FY give the same cash and CF',
        () {
      final sales = [_sale(DateTime(2026, 12, 2), 'S-1', 10000)];
      final purchases = [_purchase(DateTime(2026, 12, 3), 'P-1', 2000)];
      final now = DateTime(2026, 12, 12);
      final results = [
        GstPeriodPreset.thisMonth,
        GstPeriodPreset.thisQuarter,
        GstPeriodPreset.thisFy,
      ].map((p) {
        final period = GstPeriod.fromPreset(p, now: now);
        return _tally(period.start, period.end, sales, purchases);
      }).toList();
      for (final r in results) {
        expect(r.netPayable.totalGstPaise, toPaise(1440));
        expect(r.carryForward.totalGstPaise, 0);
      }
    });

    test('composition dealer still skips set-off on multi-month ranges', () {
      final r = GstTallyReportEngine.build(
        from: q3.start,
        to: q3.end,
        shopName: 'My Shop',
        registrationType: GstRegistrationType.composition,
        sales: _twoMonthSales,
        purchases: _twoMonthPurchases,
        expenses: const [],
        salaries: const [],
      );
      expect(r.netPayable.totalGstPaise, 0);
      expect(r.setOffSteps, isEmpty);
      expect(r.monthlySetOff, isEmpty);
    });

    test('multi-month and empty multi-month reports render the PDF', () async {
      final withData =
          _tally(q3.start, q3.end, _twoMonthSales, _twoMonthPurchases);
      final empty = _tally(q3.start, q3.end, const [], const []);
      expect(empty.setOffSteps, isEmpty);
      expect(empty.netPayable.totalGstPaise, 0);
      for (final r in [withData, empty]) {
        final bytes = await GstTallyPdfBuilder.build(r);
        expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      }
    });

    test('expense ITC is bucketed into its own month', () {
      final r = GstTallyReportEngine.build(
        from: DateTime(2026, 11, 1),
        to: DateTime(2026, 12, 31),
        shopName: 'My Shop',
        sales: [_sale(DateTime(2026, 11, 5), 'S-1', 10000)],
        purchases: const [],
        expenses: [
          GstTallyExpenseLine(
            date: DateTime(2026, 12, 1),
            category: 'Rent',
            description: 'Rent',
            amountPaise: toPaise(10000),
            ratePercent: 18,
            gstPaise: gstPaise(toPaise(10000), 18),
            claimItc: true,
          ),
        ],
        salaries: const [],
      );
      // Nov pays full 1,800; Dec rent ITC 1,800 carries forward.
      expect(r.netPayable.totalGstPaise, toPaise(1800));
      expect(r.carryForward.totalGstPaise, toPaise(1800));
    });
  });

  group('GstTallyReportEngine.saleNetFraction (sales returns)', () {
    test('no return keeps the full bill', () {
      expect(
        GstTallyReportEngine.saleNetFraction(
          totalAmount: 1000,
          finalAmount: 1180,
          lines: const [(sellingPrice: 100.0, returnedQuantity: 0.0)],
        ),
        1.0,
      );
    });

    test('partial return nets the same share as GstSummaryEngine', () {
      final f = GstTallyReportEngine.saleNetFraction(
        totalAmount: 1000,
        finalAmount: 1180,
        lines: const [(sellingPrice: 100.0, returnedQuantity: 2.0)],
      );
      expect(f, closeTo(0.8, 1e-9));
    });

    test('fully returned bill contributes nothing', () {
      expect(
        GstTallyReportEngine.saleNetFraction(
          totalAmount: 1000,
          finalAmount: 1180,
          returnStatus: true,
        ),
        0.0,
      );
    });
  });

  group('GstSummaryEngine monthly set-off and Claim ITC', () {
    final q3 = GstPeriod.fromPreset(
      GstPeriodPreset.thisQuarter,
      now: DateTime(2026, 12, 12),
    );

    test('two months: cash is the sum of monthly cash, CF is the last month',
        () {
      final report = GstSummaryEngine.build(
        period: q3,
        shopName: 'Shop',
        shopGstin: '27AAACR5055K1Z5',
        sales: _summarySales,
        purchases: _summaryPurchases,
      );
      expect(report.netPayable.cgstPayable, closeTo(720, 0.01));
      expect(report.netPayable.sgstPayable, closeTo(720, 0.01));
      expect(report.netPayable.totalPayable, closeTo(1440, 0.01));
      expect(report.netPayable.totalCreditCarryForward, closeTo(3420, 0.01));
      // Period totals stay the sum of heads.
      expect(report.netPayable.output.totalTax, closeTo(1980, 0.01));
      expect(report.netPayable.itc.totalTax, closeTo(3960, 0.01));

      final aggregated = GstSummaryEngine.computeNetPayable(
        output: report.outputTotals,
        itc: report.itcTotals,
      );
      expect(aggregated.totalPayable, closeTo(0, 0.01));
      expect(aggregated.totalCreditCarryForward, closeTo(1980, 0.01));
    });

    test('single month period is unchanged (one set-off)', () {
      final dec = GstPeriod.fromPreset(
        GstPeriodPreset.thisMonth,
        now: DateTime(2026, 12, 12),
      );
      final decSales =
          _summarySales.where((s) => s.billDate.month == 12).toList();
      final decPurchases =
          _summaryPurchases.where((p) => p.purchaseDate.month == 12).toList();
      final report = GstSummaryEngine.build(
        period: dec,
        shopName: 'Shop',
        sales: decSales,
        purchases: decPurchases,
      );
      final direct = GstSummaryEngine.computeNetPayable(
        output: report.outputTotals,
        itc: report.itcTotals,
      );
      expect(report.netPayable.totalPayable, direct.totalPayable);
      expect(
        report.netPayable.totalCreditCarryForward,
        direct.totalCreditCarryForward,
      );
      expect(report.netPayable.totalCreditCarryForward, closeTo(3420, 0.01));
    });

    test('computeMonthlyNetPayable chains credit between months', () {
      const nov = (
        output: TaxHeadTotals(
          taxable: 10000,
          cgst: 900,
          sgst: 900,
          igst: 0,
          invoiceTotal: 11800,
        ),
        itc: TaxHeadTotals.zero,
      );
      const dec = (
        output: TaxHeadTotals.zero,
        itc: TaxHeadTotals(
          taxable: 1000,
          cgst: 90,
          sgst: 90,
          igst: 0,
          invoiceTotal: 1180,
        ),
      );
      const jan = (
        output: TaxHeadTotals(
          taxable: 500,
          cgst: 45,
          sgst: 45,
          igst: 0,
          invoiceTotal: 590,
        ),
        itc: TaxHeadTotals.zero,
      );
      final net = GstSummaryEngine.computeMonthlyNetPayable(
        months: const [nov, dec, jan],
      );
      expect(net.totalPayable, closeTo(1800, 0.01));
      expect(net.totalCreditCarryForward, closeTo(90, 0.01));
    });

    test('claimItc=false purchase is listed but excluded from ITC totals', () {
      final report = GstSummaryEngine.build(
        period: GstPeriod.fromPreset(
          GstPeriodPreset.thisMonth,
          now: DateTime(2026, 12, 12),
        ),
        shopName: 'Shop',
        sales: const [],
        purchases: [
          _summaryPurchase('claim', DateTime(2026, 12, 3), 1000),
          _summaryPurchase(
            'blocked',
            DateTime(2026, 12, 4),
            500,
            claimItc: false,
          ),
        ],
      );
      expect(report.itcTotals.totalTax, closeTo(180, 0.01));
      expect(report.itcTotals.invoiceTotal, closeTo(1180, 0.01));
      expect(report.purchaseRows.length, 2);
      expect(report.gstPurchaseEntries, 2);
    });

    test('GstPurchaseInput defaults to claiming ITC', () {
      expect(_summaryPurchase('p', DateTime(2026, 12, 1), 100).claimItc, isTrue);
    });
  });

  group('GstHomeFigures', () {
    final q3 = GstPeriod.fromPreset(
      GstPeriodPreset.thisQuarter,
      now: DateTime(2026, 12, 12),
    );

    test('uses tally numbers for regular dealers (monthly cash + CF)', () {
      final tally = _tally(q3.start, q3.end, _twoMonthSales, [
        ..._twoMonthPurchases,
        _purchase(DateTime(2026, 12, 9), 'P-BLOCK', 1000, claimItc: false),
      ]);
      final summary = GstSummaryEngine.build(
        period: q3,
        shopName: 'Shop',
        sales: _summarySales,
        purchases: _summaryPurchases,
      );
      final f = GstHomeFigures.resolve(summary, tally);
      expect(f.cashPayable, closeTo(1440, 0.001));
      expect(f.hasCashPayable, isTrue);
      expect(f.carryForward, closeTo(3420, 0.001));
      expect(f.gstCollected, closeTo(1980, 0.001));
      expect(f.itcAvailable, closeTo(3960, 0.001));
      expect(f.itcUsed, closeTo(540, 0.001));
      expect(f.salesValue, closeTo(11800 + 1180, 0.001));
      expect(f.salesCount, 2);
      // All GST purchase invoices, including Claim ITC = No.
      expect(f.purchasesValue, closeTo(2360 + 23600 + 1180, 0.001));
      expect(f.purchasesCount, 3);
    });

    test('falls back to summary for composition or missing tally', () {
      final summary = GstSummaryEngine.build(
        period: q3,
        shopName: 'Shop',
        sales: _summarySales,
        purchases: [
          ..._summaryPurchases,
          _summaryPurchase(
            'blocked',
            DateTime(2026, 12, 9),
            1000,
            claimItc: false,
          ),
        ],
      );
      final comp = GstTallyReportEngine.build(
        from: q3.start,
        to: q3.end,
        shopName: 'Shop',
        registrationType: GstRegistrationType.composition,
        sales: const [],
        purchases: const [],
        expenses: const [],
        salaries: const [],
      );
      for (final f in [
        GstHomeFigures.resolve(summary, null),
        GstHomeFigures.resolve(summary, comp),
      ]) {
        expect(f.cashPayable, closeTo(1440, 0.01));
        expect(f.carryForward, closeTo(3420, 0.01));
        expect(f.salesValue, closeTo(summary.outputTotals.invoiceTotal, 0.01));
        expect(f.purchasesValue, closeTo(2360 + 23600 + 1180, 0.01));
        expect(f.purchasesCount, 3);
      }
    });
  });
}

final _twoMonthSales = <GstTallySaleLine>[
  _sale(DateTime(2026, 11, 10), 'S-NOV', 10000),
  _sale(DateTime(2026, 12, 10), 'S-DEC', 1000),
];

final _twoMonthPurchases = <GstTallyPurchaseLine>[
  _purchase(DateTime(2026, 11, 5), 'P-NOV', 2000),
  _purchase(DateTime(2026, 12, 5), 'P-DEC', 20000),
];

GstTallyReport _tally(
  DateTime from,
  DateTime to,
  List<GstTallySaleLine> sales,
  List<GstTallyPurchaseLine> purchases,
) => GstTallyReportEngine.build(
  from: from,
  to: to,
  shopName: 'My Shop',
  sales: sales,
  purchases: purchases,
  expenses: const [],
  salaries: const [],
);

GstTallySaleLine _sale(DateTime date, String no, num taxable) {
  final t = toPaise(taxable);
  final split = GstTallyReportEngine.taxSplit(
    taxablePaise: t,
    ratePercent: 18,
    isInterstate: false,
  );
  return GstTallySaleLine(
    date: date,
    invoiceNumber: no,
    customerName: 'Customer',
    isInterstate: false,
    taxablePaise: t,
    ratePercent: 18,
    cgstPaise: split.$1,
    sgstPaise: split.$2,
    igstPaise: split.$3,
  );
}

GstTallyPurchaseLine _purchase(
  DateTime date,
  String no,
  num taxable, {
  bool claimItc = true,
}) {
  final t = toPaise(taxable);
  final split = GstTallyReportEngine.taxSplit(
    taxablePaise: t,
    ratePercent: 18,
    isInterstate: false,
  );
  return GstTallyPurchaseLine(
    date: date,
    billNumber: no,
    supplierName: 'Supplier',
    isInterstate: false,
    taxablePaise: t,
    ratePercent: 18,
    cgstPaise: split.$1,
    sgstPaise: split.$2,
    igstPaise: split.$3,
    claimItc: claimItc,
  );
}

GstTallySaleLine _toDec(GstTallySaleLine s) => GstTallySaleLine(
  date: DateTime(2026, 12, 15),
  invoiceNumber: s.invoiceNumber,
  customerName: s.customerName,
  isInterstate: s.isInterstate,
  taxablePaise: s.taxablePaise,
  ratePercent: s.ratePercent,
  cgstPaise: s.cgstPaise,
  sgstPaise: s.sgstPaise,
  igstPaise: s.igstPaise,
);

GstTallyPurchaseLine _toDecPurchase(GstTallyPurchaseLine p) =>
    GstTallyPurchaseLine(
      date: DateTime(2026, 12, 15),
      billNumber: p.billNumber,
      supplierName: p.supplierName,
      isInterstate: p.isInterstate,
      taxablePaise: p.taxablePaise,
      ratePercent: p.ratePercent,
      cgstPaise: p.cgstPaise,
      sgstPaise: p.sgstPaise,
      igstPaise: p.igstPaise,
      claimItc: p.claimItc,
    );

final _summarySales = <GstSaleInput>[
  _summarySale('S-NOV', DateTime(2026, 11, 10), 10000),
  _summarySale('S-DEC', DateTime(2026, 12, 10), 1000),
];

final _summaryPurchases = <GstPurchaseInput>[
  _summaryPurchase('P-NOV', DateTime(2026, 11, 5), 2000),
  _summaryPurchase('P-DEC', DateTime(2026, 12, 5), 20000),
];

GstSaleInput _summarySale(String no, DateTime date, double taxable) {
  final half = taxable * 0.09;
  return GstSaleInput(
    id: no,
    invoiceNumber: no,
    billDate: date,
    customerName: 'Customer',
    isGstApplied: true,
    isTaxInclusive: false,
    isInterstate: false,
    totalAmount: taxable,
    finalAmount: taxable + 2 * half,
    cgstPercent: 9,
    sgstPercent: 9,
    cgstAmount: half,
    sgstAmount: half,
    totalTaxAmount: 2 * half,
  );
}

GstPurchaseInput _summaryPurchase(
  String id,
  DateTime date,
  double taxable, {
  bool claimItc = true,
}) {
  final half = taxable * 0.09;
  return GstPurchaseInput(
    id: id,
    purchaseDate: date,
    supplierName: 'Supplier',
    supplierGstin: '27BBBBB1234F1Z5',
    productName: 'Item',
    isGstApplied: true,
    isTaxInclusive: false,
    isInterstate: false,
    taxableValue: taxable,
    cgstAmount: half,
    sgstAmount: half,
    totalTaxAmount: 2 * half,
    totalAmount: taxable + 2 * half,
    claimItc: claimItc,
  );
}
