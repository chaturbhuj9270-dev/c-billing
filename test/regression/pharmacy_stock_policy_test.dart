import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/domain/entities/bill_item.dart';
import 'package:c_billing/features/billing/domain/utils/pharmacy_stock_policy.dart';
import 'package:c_billing/features/billing/domain/utils/schedule_h1_register.dart';
import 'package:c_billing/features/inventory_management/domain/utils/fifo_batch_order.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PharmacyStockPolicy expiry', () {
    test('null expiry never expires', () {
      expect(PharmacyStockPolicy.isExpired(null), isFalse);
    });

    test('expiry day itself is still sellable; next day is expired', () {
      final today = DateTime(2026, 3, 14);
      expect(
        PharmacyStockPolicy.isExpired(DateTime(2026, 3, 14), now: today),
        isFalse,
      );
      expect(
        PharmacyStockPolicy.isExpired(DateTime(2026, 3, 13), now: today),
        isTrue,
      );
    });

    test('filterSellableBatches drops expired only', () {
      final now = DateTime(2026, 6, 1);
      final kept = PharmacyStockPolicy.filterSellableBatches(
        [DateTime(2026, 5, 1), DateTime(2026, 6, 1), null],
        expiryOf: (d) => d,
        now: now,
      );
      expect(kept, [DateTime(2026, 6, 1), null]);
    });
  });

  group('PharmacyStockPolicy MRP', () {
    test('no MRP never blocks', () {
      expect(
        PharmacyStockPolicy.exceedsMrp(sellingPricePerBase: 999, mrp: null),
        isFalse,
      );
      expect(
        PharmacyStockPolicy.exceedsMrp(sellingPricePerBase: 999, mrp: 0),
        isFalse,
      );
    });

    test('pack MRP is per pack when unitsPerPack > 1', () {
      // MRP 100 for a strip of 10 → max ₹10 / tablet
      expect(
        PharmacyStockPolicy.exceedsMrp(
          sellingPricePerBase: 11,
          mrp: 100,
          unitsPerPack: 10,
        ),
        isTrue,
      );
      expect(
        PharmacyStockPolicy.clampToMrp(
          sellingPricePerBase: 11,
          mrp: 100,
          unitsPerPack: 10,
        ),
        10,
      );
    });
  });

  group('PharmacyStockPolicy Rx', () {
    test('H1/X require Rx + patient; H only warns', () {
      final blocked = PharmacyStockPolicy.checkPrescription(
        lines: const [
          PharmacyRxLine(productName: 'Alprazolam', drugSchedule: 'H1'),
        ],
        rxNumber: null,
        patientName: null,
      );
      expect(blocked.isBlocked, isTrue);

      final ok = PharmacyStockPolicy.checkPrescription(
        lines: const [
          PharmacyRxLine(productName: 'Alprazolam', drugSchedule: 'H1'),
        ],
        rxNumber: 'RX-1',
        patientName: 'Ravi',
      );
      expect(ok.isBlocked, isFalse);

      final warn = PharmacyStockPolicy.checkPrescription(
        lines: const [
          PharmacyRxLine(productName: 'Amox', drugSchedule: 'Schedule H'),
        ],
        rxNumber: '',
        patientName: 'Ravi',
      );
      expect(warn.isBlocked, isFalse);
      expect(warn.hasWarnings, isTrue);
    });

    test('normalizeSchedule handles variants', () {
      expect(PharmacyStockPolicy.normalizeSchedule('sch. h-1'), 'H1');
      expect(PharmacyStockPolicy.normalizeSchedule('Schedule X'), 'X');
      expect(PharmacyStockPolicy.normalizeSchedule(''), isNull);
    });
  });

  group('composition search', () {
    test('matches generic name case-insensitively', () {
      expect(
        PharmacyStockPolicy.compositionMatches('Paracetamol 500mg', 'para'),
        isTrue,
      );
      expect(
        PharmacyStockPolicy.compositionMatches('Paracetamol 500mg', 'ibuprofen'),
        isFalse,
      );
    });
  });

  group('FifoBatchOrder preferred batch', () {
    test('moves preferred local id to front; null keeps order', () {
      final batches = [1, 2, 3];
      expect(
        FifoBatchOrder.orderForSale(
          batches,
          localIdOf: (b) => b,
          preferredLocalId: 3,
        ),
        [3, 1, 2],
      );
      expect(
        FifoBatchOrder.orderForSale(
          batches,
          localIdOf: (b) => b,
          preferredLocalId: null,
        ),
        [1, 2, 3],
      );
    });

    test('purchase return expiryFirst puts earliest expiry first', () {
      final a = (buy: DateTime(2026, 1, 10), exp: DateTime(2026, 8, 1));
      final b = (buy: DateTime(2026, 2, 10), exp: DateTime(2026, 6, 1));
      final c = (buy: DateTime(2026, 3, 10), exp: null as DateTime?);
      final ordered = FifoBatchOrder.orderForPurchaseReturn(
        [a, b, c],
        purchaseDateOf: (x) => x.buy,
        expiryOf: (x) => x.exp,
        expiryFirst: true,
      );
      expect(ordered.map((x) => x.buy).toList(), [b.buy, a.buy, c.buy]);
    });
  });

  group('ScheduleH1Register', () {
    test('only H1/X lines with remaining qty appear', () {
      final now = DateTime(2026, 1, 2);
      final bill = Bill(
        id: 'b1',
        billDate: now,
        createdAt: now,
        updatedAt: now,
        items: [
          BillItem.create(
            productId: 'p1',
            productName: 'Drug H1',
            sellingPrice: 10,
            quantity: 2,
            drugSchedule: 'H1',
            batchNumber: 'L1',
          ),
          BillItem.create(
            productId: 'p2',
            productName: 'Vitamin',
            sellingPrice: 5,
            quantity: 1,
            drugSchedule: null,
          ),
        ],
        totalQuantity: 3,
        totalAmount: 25,
        finalAmount: 25,
        patientName: 'Pat',
        rxNumber: 'RX9',
      );
      final rows = ScheduleH1Register.fromBills([bill]);
      expect(rows.length, 1);
      expect(rows.first.productName, 'Drug H1');
      expect(rows.first.patientName, 'Pat');
      expect(rows.first.rxNumber, 'RX9');
    });
  });
}
