import 'package:c_billing/features/inventory_management/domain/utils/pack_purchase_pricing.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_line_total.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_totals_math.dart';
import 'package:c_billing/features/billing/domain/entities/bill_tax_settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PurchaseTotalsMath.batchLineTotal', () {
    test('simple line is qty × unit price', () {
      expect(
        PurchaseTotalsMath.batchLineTotal(
          quantityPurchased: 5,
          purchasePrice: 10000,
        ),
        50000,
      );
    });

    test('pack buy stored as base qty × base price matches pack invoice exclusive', () {
      const packQty = 10.0;
      const packPrice = 70.0;
      const unitsPerPack = 12;
      final base = PackPurchasePricing.basePurchaseFromPack(
        packPurchasePrice: packPrice,
        unitsPerPack: unitsPerPack,
      );
      final baseQty = packQty * unitsPerPack;
      final storedLine = PurchaseTotalsMath.batchLineTotal(
        quantityPurchased: baseQty,
        purchasePrice: base,
      );
      final packExact = PackPurchasePricing.packInvoiceLineTotal(
        packQty: packQty,
        packPurchasePrice: packPrice,
      );
      expect(storedLine, closeTo(packExact, 0.0001));
      expect(storedLine, closeTo(700, 0.0001));
    });

    test('GST exclusive invoice totalAmount differs from batch line total', () {
      final invoice = PurchaseLineTotal.invoiceTotal(
        enteredQty: 10,
        enteredUnitPrice: 100,
        buyAsPack: false,
        cgstPercent: 9,
        sgstPercent: 9,
        isGstApplied: true,
        gstMode: GstMode.excludeGst,
      );
      final batchLine = PurchaseTotalsMath.batchLineTotal(
        quantityPurchased: 10,
        purchasePrice: 100,
      );
      expect(batchLine, 1000);
      expect(invoice.totalAmount, closeTo(1180, 0.01));
      expect(invoice.totalAmount, isNot(closeTo(batchLine, 0.01)));
    });
  });

  group('PurchaseTotalsMath.displayLineTotal', () {
    test('inclusive GST purchase card shows invoice total, not exclusive COGS', () {
      // 20 × ₹150 incl. 18% GST = ₹3000 invoice; batch stores 3000/1.18.
      const qty = 20.0;
      const invoiceTotal = 3000.0;
      final exclusiveUnit = invoiceTotal / 1.18 / qty;
      final exclusiveLine = PurchaseTotalsMath.batchLineTotal(
        quantityPurchased: qty,
        purchasePrice: exclusiveUnit,
      );
      expect(exclusiveLine, closeTo(2542.37, 0.01));

      final display = PurchaseTotalsMath.displayLineTotal(
        quantityPurchased: qty,
        purchasePrice: exclusiveUnit,
        invoiceTotalAmount: invoiceTotal,
      );
      expect(display, 3000);
      expect(
        PurchaseTotalsMath.displayUnitPrice(
          quantityPurchased: qty,
          purchasePrice: exclusiveUnit,
          invoiceTotalAmount: invoiceTotal,
        ),
        closeTo(150, 0.0001),
      );
    });

    test('exclusive GST purchase card shows qty × price + GST', () {
      final invoice = PurchaseLineTotal.invoiceTotal(
        enteredQty: 10,
        enteredUnitPrice: 100,
        buyAsPack: false,
        cgstPercent: 9,
        sgstPercent: 9,
        isGstApplied: true,
        gstMode: GstMode.excludeGst,
      );
      expect(
        PurchaseTotalsMath.displayLineTotal(
          quantityPurchased: 10,
          purchasePrice: 100,
          invoiceTotalAmount: invoice.totalAmount,
        ),
        closeTo(1180, 0.01),
      );
    });

    test('missing invoice snapshot falls back to batch stock cost', () {
      expect(
        PurchaseTotalsMath.displayLineTotal(
          quantityPurchased: 5,
          purchasePrice: 100,
        ),
        500,
      );
    });

    test('two inclusive GST purchases show the actual invoice total', () {
      // Phone case: TOSSEX 10×110 + Tapal 50×18, both 18% inclusive = ₹2000.
      // Exclusive batch COGS is ₹1694.92; dashboard must show the invoices.
      const tossexInvoice = 1100.0;
      const tapalInvoice = 900.0;
      final tossexExclusive = PurchaseTotalsMath.batchLineTotal(
        quantityPurchased: 10,
        purchasePrice: tossexInvoice / 1.18 / 10,
      );
      final tapalExclusive = PurchaseTotalsMath.batchLineTotal(
        quantityPurchased: 50,
        purchasePrice: tapalInvoice / 1.18 / 50,
      );
      expect(tossexExclusive + tapalExclusive, closeTo(1694.92, 0.01));

      final actual = PurchaseTotalsMath.sumDisplayLineTotals([
        PurchaseTotalsMath.displayLineTotal(
          quantityPurchased: 10,
          purchasePrice: tossexInvoice / 1.18 / 10,
          invoiceTotalAmount: tossexInvoice,
        ),
        PurchaseTotalsMath.displayLineTotal(
          quantityPurchased: 50,
          purchasePrice: tapalInvoice / 1.18 / 50,
          invoiceTotalAmount: tapalInvoice,
        ),
      ]);
      expect(actual, 2000);
    });
  });

  group('PurchaseTotalsMath.displayReturnAmount', () {
    test('full return of an inclusive GST purchase equals the invoice total', () {
      expect(
        PurchaseTotalsMath.displayReturnAmount(
          returnedQuantity: 10,
          exclusiveTotalCost: 1100 / 1.18,
          purchasedQuantity: 10,
          invoiceTotalAmount: 1100,
        ),
        closeTo(1100, 0.0001),
      );
    });

    test('partial return stays proportional to the invoice total', () {
      expect(
        PurchaseTotalsMath.displayReturnAmount(
          returnedQuantity: 4,
          exclusiveTotalCost: (900 / 1.18) * 4 / 50,
          purchasedQuantity: 50,
          invoiceTotalAmount: 900,
        ),
        closeTo(72, 0.0001),
      );
    });

    test('legacy return with no invoice keeps exclusive ledger cost', () {
      expect(
        PurchaseTotalsMath.displayReturnAmount(
          returnedQuantity: 2,
          exclusiveTotalCost: 200,
          purchasedQuantity: 5,
        ),
        200,
      );
    });
  });

  group('PurchaseTotalsMath.sumBatchLineTotals', () {
    test('empty filter sums to zero', () {
      expect(PurchaseTotalsMath.sumBatchLineTotals(const []), 0);
    });

    test('multi-day All tab equals sum of day groups', () {
      final day1 = [
        (quantityPurchased: 5.0, purchasePrice: 10000.0),
        (quantityPurchased: 50.0, purchasePrice: 10.0),
        (quantityPurchased: 5.0, purchasePrice: 50000.0),
      ];
      final day2 = [
        (quantityPurchased: 5.0, purchasePrice: 25000.0),
        (quantityPurchased: 65.0, purchasePrice: 10.0),
      ];
      final day1Total = PurchaseTotalsMath.sumBatchLineTotals(day1);
      final day2Total = PurchaseTotalsMath.sumBatchLineTotals(day2);
      final allTotal = PurchaseTotalsMath.sumBatchLineTotals([
        ...day1,
        ...day2,
      ]);
      expect(day1Total, 300500);
      expect(day2Total, 125650);
      expect(allTotal, day1Total + day2Total);
      expect(allTotal, 426150);
    });
  });

  group('PurchaseTotalsMath.matchesPeriod / filterByPeriod', () {
    final now = DateTime(2026, 12, 15, 12);

    test('today keeps only same calendar day', () {
      final items = [
        DateTime(2026, 12, 15, 9),
        DateTime(2026, 12, 14, 9),
        DateTime(2026, 12, 15, 23),
      ];
      final filtered = PurchaseTotalsMath.filterByPeriod(
        items,
        purchaseDateOf: (d) => d,
        period: PurchaseTotalsPeriod.today,
        now: now,
      );
      expect(filtered, [items[0], items[2]]);
    });

    test('thisMonth and thisYear', () {
      final items = [
        DateTime(2026, 12, 1),
        DateTime(2026, 11, 30),
        DateTime(2025, 12, 15),
      ];
      expect(
        PurchaseTotalsMath.filterByPeriod(
          items,
          purchaseDateOf: (d) => d,
          period: PurchaseTotalsPeriod.thisMonth,
          now: now,
        ),
        [items[0]],
      );
      expect(
        PurchaseTotalsMath.filterByPeriod(
          items,
          purchaseDateOf: (d) => d,
          period: PurchaseTotalsPeriod.thisYear,
          now: now,
        ),
        [items[0], items[1]],
      );
    });

    test('custom inclusive range', () {
      final items = [
        DateTime(2026, 12, 7, 7),
        DateTime(2026, 12, 8, 21),
        DateTime(2026, 12, 9, 1),
      ];
      final filtered = PurchaseTotalsMath.filterByPeriod(
        items,
        purchaseDateOf: (d) => d,
        period: PurchaseTotalsPeriod.custom,
        customStart: DateTime(2026, 12, 7),
        customEnd: DateTime(2026, 12, 8),
        now: now,
      );
      expect(filtered, [items[0], items[1]]);
    });

    test('all with empty supplier-style extraKeep still returns all', () {
      final items = [DateTime(2020, 1, 1), DateTime(2026, 12, 15)];
      final filtered = PurchaseTotalsMath.filterByPeriod(
        items,
        purchaseDateOf: (d) => d,
        period: PurchaseTotalsPeriod.all,
        now: now,
      );
      expect(filtered.length, 2);
    });

    test('TOTAL VALUE for filtered period equals sum of filtered lines', () {
      final lines = [
        (
          date: DateTime(2026, 12, 8),
          quantityPurchased: 5.0,
          purchasePrice: 10000.0,
        ),
        (
          date: DateTime(2026, 12, 7),
          quantityPurchased: 5.0,
          purchasePrice: 25000.0,
        ),
        (
          date: DateTime(2026, 11, 1),
          quantityPurchased: 1.0,
          purchasePrice: 999.0,
        ),
      ];
      final monthLines = PurchaseTotalsMath.filterByPeriod(
        lines,
        purchaseDateOf: (l) => l.date,
        period: PurchaseTotalsPeriod.thisMonth,
        now: now,
      );
      final total = PurchaseTotalsMath.sumBatchLineTotals(
        monthLines.map(
          (l) => (
            quantityPurchased: l.quantityPurchased,
            purchasePrice: l.purchasePrice,
          ),
        ),
      );
      expect(total, 50000 + 125000);
    });
  });
}
