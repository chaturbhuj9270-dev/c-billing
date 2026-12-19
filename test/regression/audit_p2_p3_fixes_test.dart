import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/core/services/sync_query_helper.dart';
import 'package:c_billing/core/utils/money_paise.dart';
import 'package:c_billing/features/gst/data/services/gst_export_service.dart';
import 'package:c_billing/features/gst/domain/gst_models.dart';
import 'package:c_billing/features/gst/domain/gst_summary_engine.dart';
import 'package:c_billing/features/gst/domain/gst_tally_models.dart';
import 'package:c_billing/features/gst/domain/gst_tally_report_engine.dart';
import 'package:c_billing/features/inventory_management/domain/entities/grouped_product.dart';
import 'package:c_billing/features/inventory_management/domain/entities/product.dart';

void main() {
  setUp(SyncQueryHelper.debugResetSession);

  group('Expense/supplier sync cursor helpers', () {
    test('empty local always full-pulls even with a stale cursor', () {
      SyncQueryHelper.beginSession('owner-a');
      final recent = DateTime.now().subtract(const Duration(hours: 1));
      expect(
        SyncQueryHelper.pullSince(localCount: 0, lastSync: recent),
        isNull,
      );
      expect(
        SyncQueryHelper.pullSince(localCount: 3, lastSync: recent),
        recent,
      );
    });
  });

  group('Mixed-rate HSN: zero line rate stays zero', () {
    test('0% line is not taxed via bill-level fallback', () {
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
            isInterstate: false,
            // Exclusive: goods total (taxed 1000 + exempt 100); tax separate.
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

      final exempt = report.hsnRows.where((h) => h.hsnCode == '4901').toList();
      expect(exempt, isNotEmpty);
      expect(exempt.first.cgst, 0);
      expect(exempt.first.sgst, 0);
      expect(exempt.first.igst, 0);
      expect(exempt.first.taxableValue, closeTo(100, 0.01));
    });
  });

  group('claimItc=false excluded from Eligible ITC export', () {
    test('verified ITC aggregates skip claimItc=false purchases', () {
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
            supplierName: 'Eligible Sup',
            supplierGstin: '27BBBBB0000B1Z5',
            productName: 'Goods',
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
          GstPurchaseInput(
            id: 'p2',
            purchaseDate: DateTime(2026, 12, 6),
            supplierName: 'Blocked Sup',
            supplierGstin: '27CCCCC0000C1Z5',
            productName: 'Blocked',
            isGstApplied: true,
            isTaxInclusive: false,
            isInterstate: false,
            taxableValue: 500,
            cgstAmount: 45,
            sgstAmount: 45,
            totalTaxAmount: 90,
            totalAmount: 590,
            claimItc: false,
          ),
        ],
      );

      expect(report.purchaseRows.length, 2);
      expect(report.purchaseRows.where((p) => !p.claimItc).length, 1);
      expect(report.itcTotals.taxable, closeTo(1000, 0.01));

      final csv = GstExportService.buildCaSummaryCsv(report);
      // Purchase register still lists claimItc=false rows.
      expect(csv, contains('Blocked Sup'));
      // Eligible ITC line: only 1 verified claimItc row (not both purchases).
      expect(
        csv,
        contains('Eligible ITC (Valid Supplier GSTIN),1,'),
      );
      expect(report.itcTotals.cgst + report.itcTotals.sgst, closeTo(180, 0.01));
    });
  });

  group('Expense ITC interstate IGST', () {
    test('interstate expense ITC goes to IGST head', () {
      final report = GstTallyReportEngine.build(
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 31),
        shopName: 'Shop',
        shopGstin: '27AAAAA0000A1Z5',
        registrationType: GstRegistrationType.regular,
        sales: const [],
        purchases: const [],
        expenses: [
          GstTallyExpenseLine(
            date: DateTime(2026, 12, 8),
            category: 'Freight',
            description: 'Interstate courier',
            amountPaise: toPaise(1000),
            ratePercent: 18,
            gstPaise: gstPaise(toPaise(1000), 18),
            claimItc: true,
            isInterstate: true,
          ),
        ],
        salaries: const [],
      );

      expect(report.expenseItc.igstPaise, gstPaise(toPaise(1000), 18));
      expect(report.expenseItc.cgstPaise, 0);
      expect(report.expenseItc.sgstPaise, 0);
      expect(report.totalItc.igstPaise, gstPaise(toPaise(1000), 18));
    });
  });

  group('Availability minStockLevel', () {
    test('Product and GroupedProduct use minStockLevel when set', () {
      final product = Product(
        id: '1',
        indexNo: 1,
        name: 'Widget',
        companyName: 'Co',
        category: 'Cat',
        purchasePrice: 10,
        salesPrice: 20,
        currentStock: 7,
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
        minStockLevel: 5,
      );
      expect(product.lowStockThreshold(), 5);
      expect(product.isLowStock(), isFalse);
      expect(product.copyWith(currentStock: 4).isLowStock(), isTrue);

      final group = GroupedProduct(
        productName: 'Widget',
        subEntries: [
          ProductSubEntry(
            productId: '1',
            productName: 'Widget',
            companyName: 'Co',
            purchasePrice: 10,
            salesPrice: 20,
            stockQuantity: 7,
            purchaseDate: DateTime(2026, 1, 1),
            minStockLevel: 5,
          ),
        ],
      );
      expect(group.lowStockThreshold(), 5);
      expect(group.isLowStock(), isFalse);

      final unset = GroupedProduct(
        productName: 'Other',
        subEntries: [
          ProductSubEntry(
            productId: '2',
            productName: 'Other',
            companyName: 'Co',
            purchasePrice: 10,
            salesPrice: 20,
            stockQuantity: 7,
            purchaseDate: DateTime(2026, 1, 1),
          ),
        ],
      );
      expect(unset.lowStockThreshold(), 10);
      expect(unset.isLowStock(), isTrue);
    });
  });
}
