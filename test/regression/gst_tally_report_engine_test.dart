import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/core/utils/money_paise.dart';
import 'package:c_billing/features/gst/domain/gst_tally_models.dart';
import 'package:c_billing/features/gst/domain/gst_tally_report_engine.dart';

void main() {
  group('money_paise', () {
    test('rounds half-up to paise', () {
      expect(toPaise(18.005), 1801);
      expect(toPaise(82.50), 8250);
      expect(fromPaise(454000), 4540.0);
    });
  });

  group('GstTallyReportEngine Dec-2026 fixture', () {
    late GstTallyReport report;

    setUp(() {
      final sales = <GstTallySaleLine>[
        _sale(
          DateTime(2026, 12, 2),
          'S-005',
          'Kulkarni Stores',
          false,
          52000,
          18,
        ),
        _sale(
          DateTime(2026, 12, 6),
          'S-006',
          'Mehta and Co',
          true,
          80000,
          5,
        ),
        _sale(
          DateTime(2026, 12, 9),
          'S-007',
          'Walk-in customer',
          false,
          30000,
          18,
        ),
        _sale(
          DateTime(2026, 12, 11),
          'S-008',
          'Joshi Agencies',
          false,
          45000,
          5,
        ),
      ];

      final purchases = <GstTallyPurchaseLine>[
        _purchase(
          DateTime(2026, 12, 1),
          'P-104',
          'Gupta Distributors',
          false,
          35000,
          18,
          claimItc: true,
        ),
        _purchase(
          DateTime(2026, 12, 5),
          'P-105',
          'Chennai Imports',
          true,
          25000,
          18,
          claimItc: true,
        ),
        _purchase(
          DateTime(2026, 12, 8),
          'P-106',
          'Staff snacks supplier',
          false,
          6000,
          5,
          claimItc: false,
        ),
      ];

      final expenses = <GstTallyExpenseLine>[
        GstTallyExpenseLine(
          date: DateTime(2026, 12, 1),
          category: 'Rent',
          description: 'Shop rent December',
          amountPaise: toPaise(30000),
          ratePercent: 18,
          gstPaise: gstPaise(toPaise(30000), 18),
          claimItc: true,
        ),
        GstTallyExpenseLine(
          date: DateTime(2026, 12, 5),
          category: 'Electricity',
          description: 'Electricity bill',
          amountPaise: toPaise(7200),
          ratePercent: 0,
          gstPaise: 0,
          claimItc: false,
        ),
        GstTallyExpenseLine(
          date: DateTime(2026, 12, 10),
          category: 'Telephone and Internet',
          description: 'Broadband',
          amountPaise: toPaise(1500),
          ratePercent: 18,
          gstPaise: gstPaise(toPaise(1500), 18),
          claimItc: true,
        ),
      ];

      final salaries = <GstTallySalaryLine>[
        const GstTallySalaryLine(
          monthLabel: 'Dec 2026',
          employeeName: 'Ravi (Salesman)',
          grossPaise: 1800000,
          employeePfPaise: 180000,
          employeeEsiPaise: 13500,
          tdsPaise: 0,
          employerPfPaise: 180000,
          employerEsiPaise: 58500,
          paymentDone: true,
          paymentMethod: 'cash',
        ),
        const GstTallySalaryLine(
          monthLabel: 'Dec 2026',
          employeeName: 'Sunita (Cashier)',
          grossPaise: 1600000,
          employeePfPaise: 168000,
          employeeEsiPaise: 12000,
          tdsPaise: 0,
          employerPfPaise: 168000,
          employerEsiPaise: 52000,
          paymentDone: true,
          paymentMethod: 'online',
        ),
        const GstTallySalaryLine(
          monthLabel: 'Dec 2026',
          employeeName: 'Amit (Helper)',
          grossPaise: 1100000,
          employeePfPaise: 120000,
          employeeEsiPaise: 8250,
          tdsPaise: 0,
          employerPfPaise: 120000,
          employerEsiPaise: 35750,
          paymentDone: false,
          paymentMethod: 'cash',
        ),
      ];

      report = GstTallyReportEngine.build(
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 31),
        shopName: 'My Shop',
        shopGstin: null,
        sales: sales,
        purchases: purchases,
        expenses: expenses,
        salaries: salaries,
      );
    });

    test('output tax matches fixture', () {
      expect(report.outputTax.taxablePaise, toPaise(207000));
      expect(report.outputTax.cgstPaise, toPaise(8505));
      expect(report.outputTax.sgstPaise, toPaise(8505));
      expect(report.outputTax.igstPaise, toPaise(4000));
      expect(report.outputTax.totalGstPaise, toPaise(21010));
    });

    test('ITC matches fixture (purchases + expenses with claim ITC)', () {
      expect(report.totalItc.cgstPaise, toPaise(5985));
      expect(report.totalItc.sgstPaise, toPaise(5985));
      expect(report.totalItc.igstPaise, toPaise(4500));
      expect(report.totalItc.totalGstPaise, toPaise(16470));
    });

    test('net GST payable and set-off steps match fixture', () {
      expect(report.netPayable.cgstPaise, toPaise(2020));
      expect(report.netPayable.sgstPaise, toPaise(2520));
      expect(report.netPayable.igstPaise, 0);
      expect(
        report.netPayable.cgstPaise +
            report.netPayable.sgstPaise +
            report.netPayable.igstPaise,
        toPaise(4540),
      );
      expect(report.carryForward.totalGstPaise, 0);

      final igstToIgst = report.setOffSteps.firstWhere(
        (s) =>
            s.from == GstSetOffFrom.igst && s.to == GstSetOffTo.igst,
      );
      final igstToCgst = report.setOffSteps.firstWhere(
        (s) =>
            s.from == GstSetOffFrom.igst && s.to == GstSetOffTo.cgst,
      );
      expect(igstToIgst.amountPaise, toPaise(4000));
      expect(igstToCgst.amountPaise, toPaise(500));
    });

    test('profit snapshot and salary summary match fixture', () {
      expect(report.purchaseCostPaise, toPaise(66300));
      expect(report.expenseCostPaise, toPaise(38700));
      expect(report.grossSalaryPaise, toPaise(45000));
      expect(report.employerPfEsiPaise, toPaise(6142.50));
      expect(report.netProfitPaise, toPaise(50857.50));
      expect(report.employeeDeductionsPaise, toPaise(5017.50));
      expect(report.netPayPaise, toPaise(39982.50));
      expect(report.salaryCostToShopPaise, toPaise(51142.50));
      expect(report.salaryEntryCount, 3);
      expect(report.gstr3bDueDate, DateTime(2027, 1, 20));
    });

    test('blocked ITC purchase is excluded from ITC but included in cost', () {
      final blocked = report.purchases.where((p) => !p.claimItc).toList();
      expect(blocked.length, 1);
      expect(blocked.first.costPaise, toPaise(6300));
    });

    test('IGST excess credit carries forward', () {
      final r = GstTallyReportEngine.build(
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 31),
        shopName: 'My Shop',
        sales: [
          _sale(DateTime(2026, 12, 2), 'S-1', 'A', true, 10000, 5),
        ],
        purchases: [
          _purchase(
            DateTime(2026, 12, 1),
            'P-1',
            'B',
            true,
            100000,
            18,
            claimItc: true,
          ),
        ],
        expenses: const [],
        salaries: const [],
      );
      // Output IGST 500; ITC IGST 18000 → payable 0, CF IGST 17500
      expect(r.netPayable.totalGstPaise, 0);
      expect(r.carryForward.igstPaise, toPaise(17500));
    });

    test('empty period returns zeros', () {
      final r = GstTallyReportEngine.build(
        from: DateTime(2026, 1, 1),
        to: DateTime(2026, 1, 31),
        shopName: 'My Shop',
        sales: const [],
        purchases: const [],
        expenses: const [],
        salaries: const [],
      );
      expect(r.outputTax.totalGstPaise, 0);
      expect(r.netPayable.totalGstPaise, 0);
      expect(r.netProfitPaise, 0);
    });

    test('composition dealer returns CMP-08 note', () {
      final r = GstTallyReportEngine.build(
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 31),
        shopName: 'My Shop',
        registrationType: GstRegistrationType.composition,
        sales: [
          _sale(DateTime(2026, 12, 2), 'S-1', 'A', false, 1000, 18),
        ],
        purchases: const [],
        expenses: const [],
        salaries: const [],
      );
      expect(r.isComposition, isTrue);
      expect(r.compositionNote, contains('CMP-08'));
      expect(r.netPayable.totalGstPaise, 0);
    });

    test('period spanning two months only includes in-range dates', () {
      final r = GstTallyReportEngine.build(
        from: DateTime(2026, 11, 15),
        to: DateTime(2026, 12, 15),
        shopName: 'My Shop',
        sales: [
          _sale(DateTime(2026, 11, 10), 'OUT', 'X', false, 10000, 18),
          _sale(DateTime(2026, 11, 20), 'IN1', 'Y', false, 10000, 18),
          _sale(DateTime(2026, 12, 10), 'IN2', 'Z', false, 10000, 18),
          _sale(DateTime(2026, 12, 20), 'OUT2', 'W', false, 10000, 18),
        ],
        purchases: const [],
        expenses: const [],
        salaries: const [],
      );
      expect(r.sales.length, 2);
      expect(r.outputTax.taxablePaise, toPaise(20000));
    });
  });
}

GstTallySaleLine _sale(
  DateTime date,
  String no,
  String name,
  bool interstate,
  num taxable,
  double rate,
) {
  final t = toPaise(taxable);
  final split = GstTallyReportEngine.taxSplit(
    taxablePaise: t,
    ratePercent: rate,
    isInterstate: interstate,
  );
  return GstTallySaleLine(
    date: date,
    invoiceNumber: no,
    customerName: name,
    isInterstate: interstate,
    taxablePaise: t,
    ratePercent: rate,
    cgstPaise: split.$1,
    sgstPaise: split.$2,
    igstPaise: split.$3,
  );
}

GstTallyPurchaseLine _purchase(
  DateTime date,
  String no,
  String name,
  bool interstate,
  num taxable,
  double rate, {
  required bool claimItc,
}) {
  final t = toPaise(taxable);
  final split = GstTallyReportEngine.taxSplit(
    taxablePaise: t,
    ratePercent: rate,
    isInterstate: interstate,
  );
  return GstTallyPurchaseLine(
    date: date,
    billNumber: no,
    supplierName: name,
    isInterstate: interstate,
    taxablePaise: t,
    ratePercent: rate,
    cgstPaise: split.$1,
    sgstPaise: split.$2,
    igstPaise: split.$3,
    claimItc: claimItc,
  );
}
