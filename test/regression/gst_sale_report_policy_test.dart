import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/features/gst/domain/gst_models.dart';
import 'package:c_billing/features/gst/domain/gst_sale_report_policy.dart';
import 'package:c_billing/features/gst/domain/gst_summary_engine.dart';
import 'package:c_billing/features/gst/domain/gst_tally_models.dart';
import 'package:c_billing/features/gst/domain/gst_tally_report_engine.dart';

void main() {
  group('GstSaleReportPolicy', () {
    test('regular dealer includes only bills where GST was charged', () {
      expect(
        GstSaleReportPolicy.includeSaleInReport(
          billGstApplied: true,
          compositionDealer: false,
        ),
        isTrue,
      );
      expect(
        GstSaleReportPolicy.includeSaleInReport(
          billGstApplied: false,
          compositionDealer: false,
        ),
        isFalse,
      );
    });

    test('composition dealer includes turnover bills even when GST was off', () {
      expect(
        GstSaleReportPolicy.includeSaleInReport(
          billGstApplied: false,
          compositionDealer: true,
        ),
        isTrue,
      );
      expect(
        GstSaleReportPolicy.reportIsGstApplied(
          billGstApplied: false,
          compositionDealer: true,
        ),
        isTrue,
      );
    });

    test('sales tab opens on B2CS when B2B is empty', () {
      expect(
        GstSaleReportPolicy.defaultSalesFilter(
          b2bCount: 0,
          b2csCount: 4,
          cdnCount: 0,
        ),
        1,
      );
      expect(
        GstSaleReportPolicy.defaultSalesFilter(
          b2bCount: 2,
          b2csCount: 4,
          cdnCount: 1,
        ),
        0,
      );
      expect(
        GstSaleReportPolicy.defaultSalesFilter(
          b2bCount: 0,
          b2csCount: 0,
          cdnCount: 1,
        ),
        2,
      );
    });
  });

  test('composition turnover sale appears with zero tax and unchanged invoice', () {
    final period = GstPeriod(
      preset: GstPeriodPreset.thisMonth,
      start: DateTime(2026, 12, 1),
      end: DateTime(2026, 12, 31, 23, 59, 59),
      label: 'Dec 2026',
    );
    final sale = GstSaleInput(
      id: 'b1',
      invoiceNumber: 'BILL-20261217-1',
      billDate: DateTime(2026, 12, 17),
      customerName: 'Walk-in Customer',
      isGstApplied: GstSaleReportPolicy.reportIsGstApplied(
        billGstApplied: false,
        compositionDealer: true,
      ),
      isTaxInclusive: false,
      isInterstate: false,
      totalAmount: 250,
      finalAmount: 250,
      items: const [
        GstSaleLineInput(
          productName: 'PLIER',
          quantity: 1,
          sellingPrice: 250,
          subtotal: 250,
        ),
      ],
    );

    final summary = GstSummaryEngine.build(
      period: period,
      shopName: 'YUVRAJ HARDWARE',
      sales: [sale],
      purchases: const [],
    );
    expect(summary.gstSalesInvoices, 1);
    expect(summary.outputTotals.invoiceTotal, closeTo(250, 0.001));
    expect(summary.outputTotals.totalTax, closeTo(0, 0.001));
    expect(summary.b2csRows, isNotEmpty);
    expect(summary.b2bRows, isEmpty);

    final tally = GstTallyReportEngine.build(
      from: period.start,
      to: period.end,
      shopName: 'YUVRAJ HARDWARE',
      registrationType: GstRegistrationType.composition,
      sales: [
        GstTallySaleLine(
          date: DateTime(2026, 12, 17),
          invoiceNumber: 'BILL-20261217-1',
          customerName: 'Walk-in Customer',
          isInterstate: false,
          taxablePaise: 25000,
          ratePercent: 0,
          cgstPaise: 0,
          sgstPaise: 0,
          igstPaise: 0,
        ),
      ],
      purchases: const [],
      expenses: const [],
      salaries: const [],
    );
    expect(tally.sales, hasLength(1));
    expect(tally.sales.first.taxablePaise, 25000);
    expect(tally.outputTax.totalGstPaise, 0);
    expect(tally.netPayable.totalGstPaise, 0);
  });

  test('regular non-GST bill stays out of the summary sales register', () {
    final period = GstPeriod(
      preset: GstPeriodPreset.thisMonth,
      start: DateTime(2026, 12, 1),
      end: DateTime(2026, 12, 31, 23, 59, 59),
      label: 'Dec 2026',
    );
    final summary = GstSummaryEngine.build(
      period: period,
      shopName: 'Regular Shop',
      sales: [
        GstSaleInput(
          id: 'b2',
          invoiceNumber: 'BILL-2',
          billDate: DateTime(2026, 12, 18),
          customerName: 'Walk-in Customer',
          isGstApplied: GstSaleReportPolicy.reportIsGstApplied(
            billGstApplied: false,
            compositionDealer: false,
          ),
          isTaxInclusive: false,
          isInterstate: false,
          totalAmount: 250,
          finalAmount: 250,
        ),
      ],
      purchases: const [],
    );
    expect(summary.gstSalesInvoices, 0);
    expect(summary.b2csRows, isEmpty);
    expect(summary.outputTotals.totalTax, 0);
  });
}
