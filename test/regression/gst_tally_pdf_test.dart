import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:c_billing/core/utils/money_paise.dart';
import 'package:c_billing/features/gst/data/services/gst_export_service.dart';
import 'package:c_billing/features/gst/data/services/gst_tally_pdf_builder.dart';
import 'package:c_billing/features/gst/domain/gst_tally_models.dart';
import 'package:c_billing/features/gst/domain/gst_tally_report_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late GstTallyReport report;

  setUp(() {
    report = _dec2026Fixture();
  });

  group('GstTallyPdfBuilder formatting', () {
    test('Indian grouping with 2 decimals', () {
      expect(GstTallyPdfBuilder.formatPaise(0), '0.00');
      expect(GstTallyPdfBuilder.formatPaise(454000), '4,540.00');
      expect(GstTallyPdfBuilder.formatPaise(20700000), '2,07,000.00');
      expect(GstTallyPdfBuilder.formatPaise(22801000), '2,28,010.00');
      expect(GstTallyPdfBuilder.formatPaise(5085750), '50,857.50');
      expect(GstTallyPdfBuilder.formatPaise(1234567890), '1,23,45,678.90');
      expect(GstTallyPdfBuilder.formatPaise(-614250), '-6,142.50');
    });

    test('dates and rates match the shop summary layout', () {
      expect(
        GstTallyPdfBuilder.formatDate(DateTime(2027, 1, 20)),
        '20-Jan-2027',
      );
      expect(
        GstTallyPdfBuilder.formatShortDate(DateTime(2026, 12, 2)),
        '02-Dec-26',
      );
      expect(GstTallyPdfBuilder.formatRate(18), '18%');
      expect(GstTallyPdfBuilder.formatRate(0), '0%');
    });
  });

  group('GstTallyPdfBuilder Dec-2026 shop summary', () {
    test('section 3 ITC used is shown against each output head', () {
      final used = GstTallyPdfBuilder.itcUsedAgainstOutput(report);
      expect(used.cgstPaise, toPaise(6485));
      expect(used.sgstPaise, toPaise(5985));
      expect(used.igstPaise, toPaise(4000));
      expect(used.totalGstPaise, report.totalItc.totalGstPaise);
      expect(report.netPayable.totalGstPaise, toPaise(4540));
    });

    test('return label distinguishes regular and composition dealers', () {
      expect(GstTallyPdfBuilder.returnLabel(report), contains('GSTR-3B'));
      final comp = GstTallyReportEngine.build(
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 31),
        shopName: 'My Shop',
        registrationType: GstRegistrationType.composition,
        sales: const [],
        purchases: const [],
        expenses: const [],
        salaries: const [],
      );
      expect(GstTallyPdfBuilder.returnLabel(comp), contains('CMP-08'));
    });

    test(
      'buildTallyShopSummaryPdf returns valid PDF bytes (Rs. fallback)',
      () async {
        final bytes = await GstExportService.buildTallyShopSummaryPdf(report);
        expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
        expect(bytes.length, greaterThan(4000));
      },
    );

    test('buildTallyShopSummaryPdf renders with bundled rupee font', () async {
      final font = pw.Font.ttf(
        File(
          'assets/fonts/poppins/poppins/Poppins-Regular.ttf',
        ).readAsBytesSync().buffer.asByteData(),
      );
      final bytes = await GstExportService.buildTallyShopSummaryPdf(
        report,
        rupeeFont: font,
      );
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      final out = Platform.environment['GST_TALLY_PDF_OUT'];
      if (out != null && out.isNotEmpty) {
        File(out).writeAsBytesSync(bytes);
      }
    });

    test('composition and empty periods still render', () async {
      final comp = GstTallyReportEngine.build(
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 31),
        shopName: '',
        registrationType: GstRegistrationType.composition,
        sales: report.sales,
        purchases: const [],
        expenses: const [],
        salaries: const [],
      );
      final empty = GstTallyReportEngine.build(
        from: DateTime(2026, 1, 1),
        to: DateTime(2026, 1, 31),
        shopName: 'My Shop',
        sales: const [],
        purchases: const [],
        expenses: const [],
        salaries: const [],
      );
      for (final r in [comp, empty]) {
        final bytes = await GstTallyPdfBuilder.build(r);
        expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      }
    });
  });

  group('GstTallyCsvBuilder Dec-2026 shop summary', () {
    test('CSV includes sales/purchase/expense/salary sections and figures', () {
      final csv = GstExportService.buildTallyShopSummaryCsv(report);
      expect(csv.startsWith('\uFEFF'), isTrue);
      expect(csv, contains('GST Report - Shop Summary'));
      expect(csv, contains('1. OUTPUT TAX'));
      expect(csv, contains('Sales (outward supplies)'));
      expect(csv, contains('2. INPUT TAX CREDIT'));
      expect(csv, contains('Purchases (Claim ITC = Yes)'));
      expect(csv, contains('A. Sales register'));
      expect(csv, contains('B. Purchase register'));
      expect(csv, contains('C. Expenses register'));
      expect(csv, contains('D. Salary register'));
      expect(csv, contains('4,540.00'));
      expect(csv, contains('2,07,000.00'));
      expect(csv, contains('50,857.50'));
      expect(csv, contains('Kulkarni Stores'));
      expect(csv, contains('Gupta Distributors'));
      expect(csv, contains('Ravi (Salesman)'));
    });
  });
}

GstTallyReport _dec2026Fixture() {
  GstTallySaleLine sale(
    DateTime d,
    String no,
    String name,
    bool inter,
    num taxable,
    double rate,
  ) {
    final t = toPaise(taxable);
    final s = GstTallyReportEngine.taxSplit(
      taxablePaise: t,
      ratePercent: rate,
      isInterstate: inter,
    );
    return GstTallySaleLine(
      date: d,
      invoiceNumber: no,
      customerName: name,
      isInterstate: inter,
      taxablePaise: t,
      ratePercent: rate,
      cgstPaise: s.$1,
      sgstPaise: s.$2,
      igstPaise: s.$3,
    );
  }

  GstTallyPurchaseLine purchase(
    DateTime d,
    String no,
    String name,
    bool inter,
    num taxable,
    double rate,
    bool claimItc,
  ) {
    final t = toPaise(taxable);
    final s = GstTallyReportEngine.taxSplit(
      taxablePaise: t,
      ratePercent: rate,
      isInterstate: inter,
    );
    return GstTallyPurchaseLine(
      date: d,
      billNumber: no,
      supplierName: name,
      isInterstate: inter,
      taxablePaise: t,
      ratePercent: rate,
      cgstPaise: s.$1,
      sgstPaise: s.$2,
      igstPaise: s.$3,
      claimItc: claimItc,
    );
  }

  GstTallyExpenseLine expense(
    DateTime d,
    String cat,
    String desc,
    num amount,
    double rate,
    bool claimItc,
  ) => GstTallyExpenseLine(
    date: d,
    category: cat,
    description: desc,
    amountPaise: toPaise(amount),
    ratePercent: rate,
    gstPaise: gstPaise(toPaise(amount), rate),
    claimItc: claimItc,
  );

  return GstTallyReportEngine.build(
    from: DateTime(2026, 12, 1),
    to: DateTime(2026, 12, 31),
    shopName: 'My Shop',
    sales: [
      sale(DateTime(2026, 12, 2), 'S-005', 'Kulkarni Stores', false, 52000, 18),
      sale(DateTime(2026, 12, 6), 'S-006', 'Mehta and Co', true, 80000, 5),
      sale(
        DateTime(2026, 12, 9),
        'S-007',
        'Walk-in customer',
        false,
        30000,
        18,
      ),
      sale(DateTime(2026, 12, 11), 'S-008', 'Joshi Agencies', false, 45000, 5),
    ],
    purchases: [
      purchase(
        DateTime(2026, 12, 1),
        'P-104',
        'Gupta Distributors',
        false,
        35000,
        18,
        true,
      ),
      purchase(
        DateTime(2026, 12, 5),
        'P-105',
        'Chennai Imports',
        true,
        25000,
        18,
        true,
      ),
      purchase(
        DateTime(2026, 12, 8),
        'P-106',
        'Staff snacks supplier',
        false,
        6000,
        5,
        false,
      ),
    ],
    expenses: [
      expense(
        DateTime(2026, 12, 1),
        'Rent',
        'Shop rent December',
        30000,
        18,
        true,
      ),
      expense(
        DateTime(2026, 12, 5),
        'Electricity',
        'Electricity bill',
        7200,
        0,
        false,
      ),
      expense(
        DateTime(2026, 12, 10),
        'Telephone and Internet',
        'Broadband',
        1500,
        18,
        true,
      ),
    ],
    salaries: const [
      GstTallySalaryLine(
        monthLabel: 'Dec 2026',
        employeeName: 'Ravi (Salesman)',
        grossPaise: 1800000,
        employeePfPaise: 180000,
        employeeEsiPaise: 13500,
        tdsPaise: 0,
        employerPfPaise: 180000,
        employerEsiPaise: 58500,
      ),
      GstTallySalaryLine(
        monthLabel: 'Dec 2026',
        employeeName: 'Sunita (Cashier)',
        grossPaise: 1600000,
        employeePfPaise: 168000,
        employeeEsiPaise: 12000,
        tdsPaise: 0,
        employerPfPaise: 168000,
        employerEsiPaise: 52000,
      ),
      GstTallySalaryLine(
        monthLabel: 'Dec 2026',
        employeeName: 'Amit (Helper)',
        grossPaise: 1100000,
        employeePfPaise: 120000,
        employeeEsiPaise: 8250,
        tdsPaise: 0,
        employerPfPaise: 120000,
        employerEsiPaise: 35750,
      ),
    ],
  );
}
