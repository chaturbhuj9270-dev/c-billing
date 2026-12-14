import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/core/services/login_verified_policy.dart';
import 'package:c_billing/features/billing/domain/utils/bill_display_number.dart';
import 'package:c_billing/features/customer/domain/utils/dual_write_ghost_payment.dart';
import 'package:c_billing/features/gst/domain/gst_models.dart';
import 'package:c_billing/features/gst/domain/gst_summary_engine.dart';

void main() {
  group('Stable bill display number', () {
    test('uses local Drift id and does not change with server id shape', () {
      final date = DateTime(2026, 3, 14);
      expect(
        formatBillDisplayNumber(billDate: date, localId: 42),
        'BILL-20260314-42',
      );
      // Server uuid must not become the seed when local id is known.
      expect(
        formatBillDisplayNumber(billDate: date, localId: 7),
        isNot(contains('ABCDEF')),
      );
    });

    test('fromId strips local_ and avoids long uuid truncation flip', () {
      final date = DateTime(2026, 1, 2);
      expect(
        formatBillDisplayNumberFromId(billDate: date, id: 'local_9'),
        'BILL-20260102-9',
      );
      final longId = 'abcdef0123456789abcdef0123456789';
      final long = formatBillDisplayNumberFromId(
        billDate: date,
        id: longId,
      );
      expect(long.startsWith('BILL-20260102-'), isTrue);
      // Truncates long server ids so the label stays stable/short.
      expect(long.length, lessThan('BILL-20260102-${longId.toUpperCase()}'.length));
      expect(long, 'BILL-20260102-ABCDEF01');
    });
  });

  group('B2CL threshold ₹1L', () {
    test('interstate B2C above 1L is B2CL', () {
      expect(GstSummaryEngine.b2clThreshold, 100000.0);
      final period = GstPeriod.fromPreset(
        GstPeriodPreset.thisMonth,
        now: DateTime(2026, 12, 15),
      );
      final report = GstSummaryEngine.build(
        period: period,
        shopName: 'Shop',
        shopGstin: '27AAAAA0000A1Z5',
        sales: [
          GstSaleInput(
            id: 'b1',
            invoiceNumber: 'INV-1',
            billDate: DateTime(2026, 12, 10),
            customerName: 'Walk-in',
            isGstApplied: true,
            isTaxInclusive: false,
            isInterstate: true,
            totalAmount: 110000,
            finalAmount: 110000,
            igstPercent: 18,
            igstAmount: 16779.66,
            totalTaxAmount: 16779.66,
            items: const [
              GstSaleLineInput(
                productName: 'Goods',
                hsnCode: '1001',
                quantity: 1,
                sellingPrice: 110000,
                subtotal: 110000,
                cgstPercent: 0,
                sgstPercent: 0,
              ),
            ],
          ),
        ],
        purchases: const [],
      );
      final b2cl = report.b2csRows.where((r) => r.isB2cl).toList();
      expect(b2cl, isNotEmpty);
    });

    test('interstate B2C at 90k is B2CS not B2CL', () {
      final period = GstPeriod.fromPreset(
        GstPeriodPreset.thisMonth,
        now: DateTime(2026, 12, 15),
      );
      final report = GstSummaryEngine.build(
        period: period,
        shopName: 'Shop',
        shopGstin: '27AAAAA0000A1Z5',
        sales: [
          GstSaleInput(
            id: 'b2',
            invoiceNumber: 'INV-2',
            billDate: DateTime(2026, 12, 10),
            customerName: 'Walk-in',
            isGstApplied: true,
            isTaxInclusive: false,
            isInterstate: true,
            totalAmount: 90000,
            finalAmount: 90000,
            igstPercent: 18,
            igstAmount: 13728.81,
            totalTaxAmount: 13728.81,
            items: const [
              GstSaleLineInput(
                productName: 'Goods',
                hsnCode: '1001',
                quantity: 1,
                sellingPrice: 90000,
                subtotal: 90000,
              ),
            ],
          ),
        ],
        purchases: const [],
      );
      expect(report.b2csRows.every((r) => !r.isB2cl), isTrue);
    });
  });

  group('CDNR returnDate period', () {
    test('CDN listed in return month; output netting stays on bill month', () {
      final jan = GstPeriod(
        start: DateTime(2026, 1, 1),
        end: DateTime(2026, 1, 31, 23, 59, 59, 999),
        preset: GstPeriodPreset.custom,
        label: 'Jan',
      );
      final mar = GstPeriod(
        start: DateTime(2026, 3, 1),
        end: DateTime(2026, 3, 31, 23, 59, 59, 999),
        preset: GstPeriodPreset.custom,
        label: 'Mar',
      );
      final sale = GstSaleInput(
        id: 'b1',
        invoiceNumber: 'INV-1',
        billDate: DateTime(2026, 1, 15),
        returnDate: DateTime(2026, 3, 10),
        returnStatus: true,
        customerName: 'Reg Cust',
        customerGstin: '27BBBBB0000B1Z5',
        isGstApplied: true,
        isTaxInclusive: false,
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
            productName: 'Item',
            hsnCode: '3004',
            quantity: 1,
            returnedQuantity: 1,
            sellingPrice: 1000,
            subtotal: 1000,
            cgstPercent: 9,
            sgstPercent: 9,
          ),
        ],
      );

      final janReport = GstSummaryEngine.build(
        period: jan,
        shopName: 'Shop',
        shopGstin: '27AAAAA0000A1Z5',
        sales: [sale],
        purchases: const [],
      );
      expect(janReport.cdnRows, isEmpty);
      expect(janReport.returnsTotals.invoiceTotal, closeTo(1180, 0.01));
      expect(janReport.outputTotals.invoiceTotal, closeTo(0, 0.01));

      final marReport = GstSummaryEngine.build(
        period: mar,
        shopName: 'Shop',
        shopGstin: '27AAAAA0000A1Z5',
        sales: [sale],
        purchases: const [],
      );
      expect(marReport.cdnRows.length, 1);
      expect(marReport.cdnRows.first.noteDate, DateTime(2026, 3, 10));
      expect(marReport.grossOutputTotals.invoiceTotal, 0);
    });
  });

  group('Purchase return ITC reverse', () {
    test('nets claimable ITC for returned qty of matching product', () {
      final period = GstPeriod.fromPreset(
        GstPeriodPreset.thisMonth,
        now: DateTime(2026, 12, 15),
      );
      final report = GstSummaryEngine.build(
        period: period,
        shopName: 'Shop',
        shopGstin: '27AAAAA0000A1Z5',
        sales: const [],
        purchases: [
          GstPurchaseInput(
            id: 'p1',
            purchaseDate: DateTime(2026, 12, 5),
            supplierName: 'Sup',
            supplierGstin: '27BBBBB0000B1Z5',
            productName: 'Goods',
            productId: 'prod-1',
            quantity: 10,
            isGstApplied: true,
            isTaxInclusive: false,
            isInterstate: false,
            taxableValue: 1000,
            cgstAmount: 90,
            sgstAmount: 90,
            totalTaxAmount: 180,
            totalAmount: 1180,
            claimItc: true,
          ),
        ],
        purchaseReturns: [
          GstPurchaseReturnInput(
            id: 'pr1',
            returnDate: DateTime(2026, 12, 12),
            supplierName: 'Sup',
            productId: 'prod-1',
            productName: 'Goods',
            quantity: 5,
            amount: 500,
          ),
        ],
      );
      expect(report.itcTotals.cgst, closeTo(45, 0.01));
      expect(report.itcTotals.sgst, closeTo(45, 0.01));
      expect(report.itcTotals.taxable, closeTo(500, 0.01));
    });
  });

  group('LoginVerifiedPolicy', () {
    test('accepts stamp within 15 minutes', () {
      final now = DateTime(2026, 12, 14, 12, 0);
      expect(
        LoginVerifiedPolicy.isRecent(
          now.subtract(const Duration(minutes: 14)),
          now: now,
        ),
        isTrue,
      );
      expect(
        LoginVerifiedPolicy.isRecent(
          now.subtract(const Duration(minutes: 16)),
          now: now,
        ),
        isFalse,
      );
      expect(LoginVerifiedPolicy.isRecent(null, now: now), isFalse);
    });
  });

  group('Dual-write ghost description guard', () {
    test('only known ghost patterns; never amount-only', () {
      expect(
        looksLikeDualWriteGhostPayment(
          description: 'Payment received',
          referenceId: null,
        ),
        isTrue,
      );
      expect(
        looksLikeDualWriteGhostPayment(
          description: null,
          referenceId: null,
        ),
        isTrue,
      );
      expect(
        looksLikeDualWriteGhostPayment(
          description: 'Payment for Bill #local_3',
          referenceId: null,
        ),
        isFalse,
      );
      expect(
        looksLikeDualWriteGhostPayment(
          description: 'Payment received',
          referenceId: 'bill-1',
        ),
        isFalse,
      );
      expect(
        looksLikeDualWriteGhostPayment(
          description: 'Customer cash',
          referenceId: null,
        ),
        isFalse,
      );
    });
  });
}
