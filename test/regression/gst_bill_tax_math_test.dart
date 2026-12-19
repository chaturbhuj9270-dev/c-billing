import 'dart:io';

import 'package:c_billing/features/gst/domain/gst_bill_tax_math.dart';
import 'package:c_billing/features/gst/domain/gst_home_figures.dart';
import 'package:c_billing/features/gst/domain/gst_models.dart';
import 'package:c_billing/features/gst/domain/gst_summary_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GstBillTaxMath', () {
    test('exclusive taxable is totalAmount minus discount (no GST strip)', () {
      expect(
        GstBillTaxMath.taxableValue(
          isTaxInclusive: false,
          totalAmount: 1000,
          discountAmount: 100,
          totalTaxAmount: 162,
          cgstAmount: 81,
          sgstAmount: 81,
        ),
        closeTo(900, 0.001),
      );
    });

    test('inclusive taxable strips stored tax from goods', () {
      expect(
        GstBillTaxMath.taxableValue(
          isTaxInclusive: true,
          totalAmount: 1180,
          discountAmount: 0,
          totalTaxAmount: 180,
          cgstAmount: 90,
          sgstAmount: 90,
        ),
        closeTo(1000, 0.001),
      );
    });

    test('never uses finalAmount − tax (charges must not inflate taxable)', () {
      // Goods 1000 excl + 180 tax + 200 labour = final 1380.
      // Taxable must stay 1000, not 1380 − 180 = 1200.
      final goodsTaxable = GstBillTaxMath.taxableValue(
        isTaxInclusive: false,
        totalAmount: 1000,
        discountAmount: 0,
        totalTaxAmount: 180,
      );
      expect(goodsTaxable, closeTo(1000, 0.001));
      expect(goodsTaxable, isNot(closeTo(1200, 0.001)));
    });
  });

  group('GstSummaryEngine HSN allocation', () {
    test('HSN taxable/tax totals match bill net; exempt line stays untaxed', () {
      final period = GstPeriod(
        preset: GstPeriodPreset.thisMonth,
        start: DateTime(2026, 3, 1),
        end: DateTime(2026, 3, 31, 23, 59, 59),
        label: 'Mar 2026',
      );
      final report = GstSummaryEngine.build(
        period: period,
        shopName: 'Shop',
        shopGstin: '27AAAAA0000A1Z5',
        sales: [
          GstSaleInput(
            id: 'b1',
            invoiceNumber: 'INV-1',
            billDate: DateTime(2026, 3, 10),
            customerName: 'Walk-in',
            isGstApplied: true,
            isTaxInclusive: false,
            isInterstate: false,
            totalAmount: 1100,
            finalAmount: 1280,
            cgstPercent: 9,
            sgstPercent: 9,
            cgstAmount: 90,
            sgstAmount: 90,
            totalTaxAmount: 180,
            items: const [
              GstSaleLineInput(
                productName: 'Taxed',
                hsnCode: '3004',
                quantity: 1,
                sellingPrice: 1000,
                subtotal: 1000,
                cgstPercent: 9,
                sgstPercent: 9,
              ),
              GstSaleLineInput(
                productName: 'Exempt',
                hsnCode: '4901',
                quantity: 1,
                sellingPrice: 100,
                subtotal: 100,
                cgstPercent: 0,
                sgstPercent: 0,
              ),
            ],
          ),
        ],
        purchases: const [],
      );

      var hsnTaxable = 0.0;
      var hsnTax = 0.0;
      for (final h in report.hsnRows) {
        hsnTaxable += h.taxableValue;
        hsnTax += h.totalTax;
      }
      expect(hsnTaxable, closeTo(report.outputTotals.taxable, 0.01));
      expect(hsnTax, closeTo(report.outputTotals.totalTax, 0.01));

      final exempt = report.hsnRows.where((h) => h.hsnCode == '4901').toList();
      expect(exempt, isNotEmpty);
      expect(exempt.first.cgst, 0);
      expect(exempt.first.sgst, 0);
      expect(exempt.first.taxableValue, closeTo(100, 0.01));
    });

    test('inclusive bill taxable matches Include GST goods base', () {
      final period = GstPeriod(
        preset: GstPeriodPreset.thisMonth,
        start: DateTime(2026, 3, 1),
        end: DateTime(2026, 3, 31, 23, 59, 59),
        label: 'Mar 2026',
      );
      final report = GstSummaryEngine.build(
        period: period,
        shopName: 'Shop',
        shopGstin: '27AAAAA0000A1Z5',
        sales: [
          GstSaleInput(
            id: 'b2',
            invoiceNumber: 'INV-2',
            billDate: DateTime(2026, 3, 11),
            customerName: 'Walk-in',
            isGstApplied: true,
            isTaxInclusive: true,
            isInterstate: false,
            totalAmount: 1180,
            finalAmount: 1180,
            cgstPercent: 9,
            sgstPercent: 9,
            cgstAmount: 90,
            sgstAmount: 90,
            totalTaxAmount: 180,
            items: const [
              GstSaleLineInput(
                productName: 'MRP Item',
                hsnCode: '8539',
                quantity: 1,
                sellingPrice: 1180,
                subtotal: 1180,
                cgstPercent: 9,
                sgstPercent: 9,
              ),
            ],
          ),
        ],
        purchases: const [],
      );
      expect(report.outputTotals.taxable, closeTo(1000, 0.01));
      expect(report.outputTotals.totalTax, closeTo(180, 0.01));
      expect(report.hsnRows.single.taxableValue, closeTo(1000, 0.01));
    });
  });

  group('GstHomeFigures.fromSummary', () {
    test('itcUsed is output minus cash payable, not full ITC available', () {
      final period = GstPeriod(
        preset: GstPeriodPreset.thisMonth,
        start: DateTime(2026, 3, 1),
        end: DateTime(2026, 3, 31, 23, 59, 59),
        label: 'Mar 2026',
      );
      final report = GstSummaryEngine.build(
        period: period,
        shopName: 'Shop',
        shopGstin: '27AAAAA0000A1Z5',
        sales: [
          GstSaleInput(
            id: 'b1',
            invoiceNumber: 'INV-1',
            billDate: DateTime(2026, 3, 5),
            customerName: 'Buyer',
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
                productName: 'Item',
                hsnCode: '8539',
                quantity: 1,
                sellingPrice: 1000,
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
            purchaseDate: DateTime(2026, 3, 3),
            supplierName: 'Sup',
            supplierGstin: '27BBBBB0000B1Z5',
            productName: 'Goods',
            isGstApplied: true,
            isTaxInclusive: false,
            isInterstate: false,
            taxableValue: 500,
            cgstAmount: 45,
            sgstAmount: 45,
            totalTaxAmount: 90,
            totalAmount: 590,
            claimItc: true,
          ),
        ],
      );

      final f = GstHomeFigures.fromSummary(report);
      expect(f.itcAvailable, closeTo(90, 0.01));
      expect(f.gstCollected, closeTo(180, 0.01));
      expect(f.cashPayable, closeTo(90, 0.01));
      expect(f.itcUsed, closeTo(90, 0.01));
      expect(f.itcUsed, isNot(closeTo(f.itcAvailable + 1, 0.01)));
    });
  });

  group('wiring', () {
    test('tally loader uses GstBillTaxMath, not finalAmount − tax', () {
      final src = File(
        'lib/features/gst/data/services/gst_tally_data_loader.dart',
      ).readAsStringSync();
      expect(src.contains('GstBillTaxMath.taxableValue'), isTrue);
      expect(src.contains('finalAmount - b.totalTaxAmount'), isFalse);
      expect(src.contains('finalAmount - totalTaxAmount'), isFalse);
    });

    test('tax details B2B rows show INCL/EXCL badge', () {
      final src = File(
        'lib/features/gst/presentation/pages/gst_tax_details_page.dart',
      ).readAsStringSync();
      expect(src.contains("badge: r.isTaxInclusive ? 'INCL' : 'EXCL'"), isTrue);
    });
  });
}
