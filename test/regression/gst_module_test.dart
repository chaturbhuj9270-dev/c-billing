import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/core/utils/money_paise.dart';
import 'package:c_billing/features/gst/data/services/gst_export_service.dart';
import 'package:c_billing/features/gst/domain/gst_models.dart';
import 'package:c_billing/features/gst/domain/gst_summary_engine.dart';
import 'package:c_billing/features/gst/domain/gst_tally_models.dart';
import 'package:c_billing/features/gst/domain/gst_tally_report_engine.dart';

GstSummaryReport _emptySummary(GstPeriod period) => GstSummaryEngine.build(
      period: period,
      shopName: 'Test Shop',
      shopGstin: null,
      sales: const [],
      purchases: const [],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('GstPeriod presets', () {
    test('Indian financial year and quarterly presets compute exact dates', () {
      final feb2026 = DateTime(2026, 2, 15);
      final fy = GstPeriod.fromPreset(GstPeriodPreset.thisFy, now: feb2026);
      expect(fy.start, DateTime(2025, 4, 1));
      expect(fy.end.year, 2026);
      expect(fy.end.month, 3);
      expect(fy.end.day, 31);

      final q4 = GstPeriod.fromPreset(GstPeriodPreset.thisQuarter, now: feb2026);
      expect(q4.start, DateTime(2026, 1, 1));
      expect(q4.end.month, 3);
      expect(q4.end.day, 31);
      expect(q4.fp, '032026');
    });

    test('GSTR-3B due date is 20th of next month after period end', () {
      final dec = GstPeriod.fromPreset(
        GstPeriodPreset.thisMonth,
        now: DateTime(2026, 12, 15),
      );
      expect(dec.gstr3bDueDate, DateTime(2027, 1, 20));
      expect(dec.fp, '122026');
    });

    test('sameCalendarRange distinguishes Month from Quarter / Full year', () {
      final now = DateTime(2026, 12, 12);
      final month = GstPeriod.fromPreset(GstPeriodPreset.thisMonth, now: now);
      final quarter = GstPeriod.fromPreset(GstPeriodPreset.thisQuarter, now: now);
      final fy = GstPeriod.fromPreset(GstPeriodPreset.thisFy, now: now);
      expect(month.sameCalendarRange(month), isTrue);
      expect(month.sameCalendarRange(quarter), isFalse);
      expect(month.sameCalendarRange(fy), isFalse);
      expect(quarter.sameCalendarRange(fy), isFalse);
    });

    test('exportFileTag uses FP for one month and from_to for multi-month', () {
      final now = DateTime(2026, 12, 12);
      final month = GstPeriod.fromPreset(GstPeriodPreset.thisMonth, now: now);
      final fy = GstPeriod.fromPreset(GstPeriodPreset.thisFy, now: now);
      expect(month.exportFileTag, '122026');
      expect(fy.exportFileTag, '20260401_20270331');
      expect(
        GstExportService.suggestedFileName(
          _emptySummary(month),
          GstExportFormat.pdf,
        ),
        'GST_Summary_122026.pdf',
      );
      expect(
        GstExportService.suggestedFileName(
          _emptySummary(fy),
          GstExportFormat.pdf,
        ),
        'GST_Summary_20260401_20270331.pdf',
      );
    });

    test('lastMonth and custom October cover full calendar months', () {
      final now = DateTime(2026, 12, 12);
      final last = GstPeriod.fromPreset(GstPeriodPreset.lastMonth, now: now);
      expect(last.start, DateTime(2026, 11, 1));
      expect(last.end.month, 11);
      expect(last.end.day, 30);
      expect(last.fp, '112026');

      final oct = GstPeriod.fromPreset(
        GstPeriodPreset.custom,
        customStart: DateTime(2026, 10, 1),
        customEnd: DateTime(2026, 10, 31),
      );
      expect(oct.start, DateTime(2026, 10, 1));
      expect(oct.end.day, 31);
      expect(oct.end.hour, 23);
      expect(oct.exportFileTag, '102026');
      expect(_emptySummary(oct).hasGstActivity, isFalse);
      expect(_emptySummary(oct).hasNonGstOnlySales, isFalse);
    });

    test('custom October keeps Oct bills and excludes December', () {
      final oct = GstPeriod.fromPreset(
        GstPeriodPreset.custom,
        customStart: DateTime(2026, 10, 1),
        customEnd: DateTime(2026, 10, 31),
      );
      final r = GstTallyReportEngine.build(
        from: oct.start,
        to: oct.end,
        shopName: 'Test',
        sales: [
          GstTallySaleLine(
            date: DateTime(2026, 10, 1, 0, 5),
            invoiceNumber: 'O1',
            customerName: 'A',
            isInterstate: false,
            taxablePaise: toPaise(1000),
            ratePercent: 18,
            cgstPaise: toPaise(90),
            sgstPaise: toPaise(90),
            igstPaise: 0,
          ),
          GstTallySaleLine(
            date: DateTime(2026, 10, 31, 23, 55),
            invoiceNumber: 'O2',
            customerName: 'B',
            isInterstate: false,
            taxablePaise: toPaise(2000),
            ratePercent: 18,
            cgstPaise: toPaise(180),
            sgstPaise: toPaise(180),
            igstPaise: 0,
          ),
          GstTallySaleLine(
            date: DateTime(2026, 12, 5),
            invoiceNumber: 'D1',
            customerName: 'C',
            isInterstate: false,
            taxablePaise: toPaise(5000),
            ratePercent: 18,
            cgstPaise: toPaise(450),
            sgstPaise: toPaise(450),
            igstPaise: 0,
          ),
        ],
        purchases: const [],
        expenses: const [],
        salaries: const [],
      );
      expect(r.hasActivity, isTrue);
      expect(r.sales.map((s) => s.invoiceNumber), ['O1', 'O2']);
      expect(r.outputTax.totalGstPaise, toPaise(540));
    });
  });

  group('GstSummaryEngine', () {
    final period = GstPeriod(
      preset: GstPeriodPreset.thisMonth,
      start: DateTime(2026, 3, 1),
      end: DateTime(2026, 3, 31, 23, 59, 59),
      label: 'Mar 2026',
    );

    test(
      'computes Output GST (inclusive & exclusive) minus sales returns, Input ITC, B2B/B2CS/CDNR/HSN',
      () {
        // 1. B2B intra-state exclusive sale: 1000 taxable + 90 CGST + 90 SGST = 1180
        //    with 2 out of 10 returned -> 20% credit note (200 taxable, 18 CGST, 18 SGST)
        final b2bSale = GstSaleInput(
          id: 'b1',
          invoiceNumber: 'INV-001',
          billDate: DateTime(2026, 3, 5),
          customerName: 'Alpha Traders & Co',
          customerGstin: '27ABCDE1234F1Z5',
          placeOfSupply: '27-Maharashtra',
          isGstApplied: true,
          isTaxInclusive: false,
          isInterstate: false,
          totalAmount: 1000,
          finalAmount: 1180,
          cgstPercent: 9,
          sgstPercent: 9,
          cgstAmount: 90,
          sgstAmount: 90,
          totalTaxAmount: 180,
          items: const [
            GstSaleLineInput(
              productName: 'LED Bulb',
              hsnCode: '8539',
              unit: 'PCS',
              quantity: 10,
              returnedQuantity: 2,
              sellingPrice: 100,
              subtotal: 1000,
              cgstPercent: 9,
              sgstPercent: 9,
            ),
          ],
        );

        // 2. B2CS intra-state inclusive sale: gross 590 -> 500 taxable + 45 CGST + 45 SGST
        final b2csSale = GstSaleInput(
          id: 'b2',
          invoiceNumber: 'INV-002',
          billDate: DateTime(2026, 3, 10),
          customerName: 'Walk-in Buyer',
          placeOfSupply: '27-Maharashtra',
          isGstApplied: true,
          isTaxInclusive: true,
          isInterstate: false,
          totalAmount: 590,
          finalAmount: 590,
          cgstPercent: 9,
          sgstPercent: 9,
          cgstAmount: 45,
          sgstAmount: 45,
          totalTaxAmount: 90,
          items: const [
            GstSaleLineInput(
              productName: 'Wire Roll',
              hsnCode: '8544',
              unit: 'PCS',
              quantity: 1,
              sellingPrice: 590,
              subtotal: 590,
              cgstPercent: 9,
              sgstPercent: 9,
            ),
          ],
        );

        // 3. Input Purchase ITC (interstate inclusive): gross 1180 -> 1000 taxable + 180 IGST
        final purchase = GstPurchaseInput(
          id: 'pur-1',
          purchaseDate: DateTime(2026, 3, 3),
          supplierName: 'Gujarat Wholesalers',
          supplierGstin: '24ABCDE1234F1Z9',
          productName: 'LED Bulb',
          hsnCode: '8539',
          isGstApplied: true,
          isTaxInclusive: true,
          isInterstate: true,
          taxableValue: 1000,
          igstAmount: 180,
          totalTaxAmount: 180,
          totalAmount: 1180,
        );

        final report = GstSummaryEngine.build(
          period: period,
          shopName: 'Sunrise Electronics',
          shopGstin: '27AAACR5055K1Z5',
          sales: [b2bSale, b2csSale],
          purchases: [purchase],
        );

        // Gross Output: taxable 1500, cgst 135, sgst 135, totalTax 270
        expect(report.grossOutputTotals.taxable, closeTo(1500, 0.01));
        expect(report.grossOutputTotals.totalTax, closeTo(270, 0.01));

        // Sales Return: 2/10 of INV-001 -> taxable 200, cgst 18, sgst 18, totalTax 36
        expect(report.returnsTotals.taxable, closeTo(200, 0.01));
        expect(report.returnsTotals.totalTax, closeTo(36, 0.01));
        expect(report.cdnRows.length, 1);
        expect(report.cdnRows.first.isRegistered, isTrue);

        // Net Output: taxable 1300, cgst 117, sgst 117, totalTax 234
        expect(report.outputTotals.taxable, closeTo(1300, 0.01));
        expect(report.outputTotals.cgst, closeTo(117, 0.01));
        expect(report.outputTotals.sgst, closeTo(117, 0.01));
        expect(report.outputTotals.totalTax, closeTo(234, 0.01));

        // Input ITC: 180 IGST
        expect(report.itcTotals.igst, closeTo(180, 0.01));
        expect(report.itcTotals.totalTax, closeTo(180, 0.01));

        // IGST-first set-off: 180 IGST credit offsets 117 CGST + 63 SGST -> 54 SGST payable!
        expect(report.netPayable.igstPayable, closeTo(0, 0.01));
        expect(report.netPayable.cgstPayable, closeTo(0, 0.01));
        expect(report.netPayable.sgstPayable, closeTo(54, 0.01));
        expect(report.netPayable.totalPayable, closeTo(54, 0.01));
        expect(report.netPayable.totalCreditCarryForward, closeTo(0, 0.01));

        // Registers
        expect(report.b2bRows.length, 1);
        expect(report.b2csRows.length, 1);
        expect(report.hsnRows.length, 2);
        expect(report.purchaseRows.length, 1);
        expect(report.auditIssues, isEmpty);
      },
    );

    test('computes ITC carry-forward credit when Input ITC exceeds Output GST', () {
      const output = TaxHeadTotals(
        taxable: 1000,
        cgst: 90,
        sgst: 90,
        igst: 0,
        invoiceTotal: 1180,
      );
      const itc = TaxHeadTotals(
        taxable: 2000,
        cgst: 180,
        sgst: 180,
        igst: 0,
        invoiceTotal: 2360,
      );

      final net = GstSummaryEngine.computeNetPayable(output: output, itc: itc);
      expect(net.totalPayable, closeTo(0, 0.01));
      expect(net.cgstCreditCarryForward, closeTo(90, 0.01));
      expect(net.sgstCreditCarryForward, closeTo(90, 0.01));
      expect(net.totalCreditCarryForward, closeTo(180, 0.01));
    });

    test('flags pre-filing audit warnings for missing shop GSTIN, bad party GSTIN, missing HSN', () {
      final sale = GstSaleInput(
        id: 'b-warn',
        invoiceNumber: 'INV-WARN',
        billDate: DateTime(2026, 3, 12),
        customerName: 'Bad GSTIN Buyer',
        customerGstin: 'INVALID123',
        isGstApplied: true,
        isTaxInclusive: false,
        isInterstate: false,
        totalAmount: 100,
        finalAmount: 118,
        cgstPercent: 9,
        sgstPercent: 9,
        cgstAmount: 9,
        sgstAmount: 9,
        totalTaxAmount: 18,
        items: const [
          GstSaleLineInput(
            productName: 'No HSN Item',
            quantity: 1,
            sellingPrice: 100,
            subtotal: 100,
            cgstPercent: 9,
            sgstPercent: 9,
          ),
        ],
      );

      final report = GstSummaryEngine.build(
        period: period,
        shopName: 'Demo Shop',
        shopGstin: '',
        sales: [sale],
        purchases: const [],
      );

      final codes = report.auditIssues.map((e) => e.code).toSet();
      expect(codes, contains('MISSING_SHOP_GSTIN'));
      expect(codes, contains('INVALID_CUSTOMER_GSTIN'));
      expect(codes, contains('MISSING_HSN'));
    });
  });

  group('GstExportService (Tally XML, Tally CSV, CA CSV, GSTR-1 JSON)', () {
    final period = GstPeriod(
      preset: GstPeriodPreset.thisMonth,
      start: DateTime(2026, 3, 1),
      end: DateTime(2026, 3, 31, 23, 59, 59),
      label: 'Mar 2026',
    );

    final report = GstSummaryEngine.build(
      period: period,
      shopName: 'Sunrise & Sons',
      shopGstin: '27AAACR5055K1Z5',
      sales: [
        GstSaleInput(
          id: 'b1',
          invoiceNumber: 'INV-101',
          billDate: DateTime(2026, 3, 15),
          customerName: 'Ramesh & Co',
          customerGstin: '27ABCDE1234F1Z5',
          placeOfSupply: '27-Maharashtra',
          isGstApplied: true,
          isTaxInclusive: false,
          isInterstate: false,
          totalAmount: 1000,
          finalAmount: 1180,
          cgstPercent: 9,
          sgstPercent: 9,
          cgstAmount: 90,
          sgstAmount: 90,
          totalTaxAmount: 180,
          items: const [
            GstSaleLineInput(
              productName: 'Bulb',
              hsnCode: '8539',
              unit: 'PCS',
              quantity: 5,
              sellingPrice: 200,
              subtotal: 1000,
              cgstPercent: 9,
              sgstPercent: 9,
            ),
          ],
        ),
      ],
      purchases: [
        GstPurchaseInput(
          id: 'p1',
          purchaseDate: DateTime(2026, 3, 8),
          supplierName: 'Metro Distributors',
          supplierGstin: '27BBBBB1234F1Z5',
          productName: 'Bulb',
          hsnCode: '8539',
          isGstApplied: true,
          isTaxInclusive: false,
          isInterstate: false,
          taxableValue: 500,
          cgstAmount: 45,
          sgstAmount: 45,
          totalTaxAmount: 90,
          totalAmount: 590,
        ),
      ],
    );

    test('buildTallyXml emits valid ENVELOPE with escaped names and Sales/Purchase vouchers', () {
      final xml = GstExportService.buildTallyXml(report);
      expect(xml, contains('<ENVELOPE>'));
      expect(xml, contains('</ENVELOPE>'));
      expect(xml, contains('VCHTYPE="Sales"'));
      expect(xml, contains('VCHTYPE="Purchase"'));
      expect(xml, contains('Ramesh &amp; Co'));
      expect(xml, contains('<LEDGERNAME>Output CGST</LEDGERNAME>'));
      expect(xml, contains('<LEDGERNAME>Input CGST</LEDGERNAME>'));
      expect(xml, contains('<AMOUNT>-1180.00</AMOUNT>'));
      expect(xml, contains('<AMOUNT>1000.00</AMOUNT>'));
    });

    test('buildTallyCsv emits TallyPrime 4.0 headers and Sales/Purchase rows', () {
      final csv = GstExportService.buildTallyCsv(report);
      expect(csv, contains('Date,Voucher Type,Voucher No,Party Name,Party GSTIN'));
      expect(csv, contains('Sales,INV-101'));
      expect(csv, contains('Purchase,PUR-p1'));
    });

    test('buildCaSummaryCsv includes all 10 Tally-style GST report sections', () {
      final csv = GstExportService.buildCaSummaryCsv(report);
      expect(csv, contains('1. GST SUMMARY REPORT'));
      expect(csv, contains('2. SALES REGISTER (OUTWARD SUPPLIES)'));
      expect(csv, contains('GSTR-1 B2B INVOICES'));
      expect(csv, contains('3. PURCHASE REGISTER (INWARD SUPPLIES)'));
      expect(csv, contains('GSTR-2 PURCHASE ITC REGISTER'));
      expect(csv, contains('4. GSTR-1 SUMMARY'));
      expect(csv, contains('5. GSTR-3B SUMMARY'));
      expect(csv, contains('6. HSN/SAC-WISE SUMMARY'));
      expect(csv, contains('7. INPUT TAX CREDIT (ITC) REPORT'));
      expect(csv, contains('8. GST RECONCILIATION REPORT'));
      expect(csv, contains('9. CREDIT/DEBIT NOTE REGISTER'));
      expect(csv, contains('10. GST TAX LIABILITY REPORT'));
    });

    test('buildPdf generates valid Tally-style 10-section PDF bytes', () async {
      final bytes = await GstExportService.buildPdf(report);
      expect(bytes, isNotEmpty);
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    });

    test('buildGstr1Json produces valid GST Portal JSON schema', () {
      final raw = GstExportService.buildGstr1Json(report);
      final parsed = jsonDecode(raw) as Map<String, dynamic>;
      expect(parsed['gstin'], '27AAACR5055K1Z5');
      expect(parsed['fp'], '032026');
      expect((parsed['b2b'] as List).length, 1);
      final hsnData = (parsed['hsn'] as Map<String, dynamic>)['data'] as List;
      expect(hsnData.length, 1);
      expect(hsnData.first['hsn_sc'], '8539');
    });
  });
}
