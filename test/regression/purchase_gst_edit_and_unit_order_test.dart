import 'package:c_billing/features/inventory_management/domain/utils/gst_rate_parse.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_batch_gst_link.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_tax_calculator.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_unit_chip_order.dart';
import 'package:c_billing/features/inventory_management/offline/entities/purchase_batch_entity.dart';
import 'package:c_billing/features/inventory_management/offline/entities/purchase_entity.dart';
import 'package:c_billing/features/billing/domain/entities/bill_tax_settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('orderUnitsWithSelectedFirst', () {
    test('moves selected unit to front case-insensitively', () {
      expect(
        orderUnitsWithSelectedFirst(
          ['Kg', 'Strip', 'Pcs', 'Box'],
          selected: 'pcs',
        ),
        ['Pcs', 'Kg', 'Strip', 'Box'],
      );
    });

    test('keeps order when selected missing or already first', () {
      expect(
        orderUnitsWithSelectedFirst(['Kg', 'Strip'], selected: 'Litre'),
        ['Kg', 'Strip'],
      );
      expect(
        orderUnitsWithSelectedFirst(['Strip', 'Kg'], selected: 'Strip'),
        ['Strip', 'Kg'],
      );
    });
  });

  group('gst rate parse', () {
    test('parses and clamps percent', () {
      expect(parseGstPercent('9'), 9);
      expect(parseGstPercent('9.5'), 9.5);
      expect(parseGstPercent(''), 0);
      expect(parseGstPercent('abc'), 0);
      expect(parseGstPercent('150'), 100);
      expect(parseGstPercent('-1'), 0);
    });

    test('formats whole vs fractional', () {
      expect(formatGstPercent(9), '9');
      expect(formatGstPercent(9.5), '9.5');
      expect(formatGstPercent(9.25), '9.25');
    });

    test('splits IGST into equal CGST/SGST', () {
      final split = splitIgstPercent(18);
      expect(split.cgst, 9);
      expect(split.sgst, 9);
      final odd = splitIgstPercent(5);
      expect(odd.cgst + odd.sgst, closeTo(5, 0.001));
    });
  });

  group('edited purchase GST recomputes snapshot', () {
    test('changing CGST/SGST updates tax amounts via calculator', () {
      final before = PurchaseTaxCalculator.calculate(
        quantity: 10,
        purchasePrice: 100,
        cgstPercent: 9,
        sgstPercent: 9,
        isGstApplied: true,
        gstMode: GstMode.excludeGst,
      );
      final after = PurchaseTaxCalculator.calculate(
        quantity: 10,
        purchasePrice: 100,
        cgstPercent: 6,
        sgstPercent: 6,
        isGstApplied: true,
        gstMode: GstMode.excludeGst,
      );
      expect(before.totalTaxAmount, closeTo(180, 0.01));
      expect(after.totalTaxAmount, closeTo(120, 0.01));
      expect(after.totalAmount, closeTo(1120, 0.01));
    });

    test('inclusive mode still extracts taxable from edited rates', () {
      final tax = PurchaseTaxCalculator.calculate(
        quantity: 1,
        purchasePrice: 118,
        cgstPercent: 9,
        sgstPercent: 9,
        isGstApplied: true,
        gstMode: GstMode.includeGst,
      );
      expect(tax.taxableValue, closeTo(100, 0.01));
      expect(tax.totalTaxAmount, closeTo(18, 0.01));
      expect(tax.totalAmount, closeTo(118, 0.01));
    });
  });

  group('findLinkedPurchaseForBatch', () {
    PurchaseEntity purchase({
      required int id,
      required String productId,
      required double quantity,
      String? supplierId,
      required DateTime createdAt,
    }) {
      return PurchaseEntity(
        productId: productId,
        productName: 'Item',
        supplierId: supplierId,
        quantity: quantity,
        unit: 'pcs',
        purchasePrice: 10,
        salesPrice: 12,
        totalAmount: 100,
        createdAt: createdAt,
        updatedAt: createdAt,
      )..id = id;
    }

    PurchaseBatchEntity batch({
      required String productId,
      required double quantity,
      String? supplierId,
      required DateTime createdAt,
    }) {
      return PurchaseBatchEntity(
        productId: productId,
        productName: 'Item',
        companyName: 'Co',
        productUniqueKey: 'item|co|',
        purchasePrice: 9.5, // exclusive COGS may differ from entity price
        sellingPrice: 12,
        quantityPurchased: quantity,
        quantityRemaining: quantity,
        purchaseDate: createdAt,
        supplierId: supplierId,
        unit: 'pcs',
        isConsumed: false,
        syncStatus: BatchSyncStatus.synced,
        createdAt: createdAt,
        updatedAt: createdAt,
      );
    }

    test('matches product + qty and prefers closest createdAt', () {
      final t0 = DateTime(2024, 1, 1, 10);
      final t1 = DateTime(2024, 1, 1, 10, 0, 5);
      final tFar = DateTime(2024, 1, 2);
      final linked = findLinkedPurchaseForBatch(
        purchases: [
          purchase(
            id: 1,
            productId: 'p1',
            quantity: 10,
            createdAt: tFar,
          ),
          purchase(
            id: 2,
            productId: 'p1',
            quantity: 10,
            createdAt: t1,
          ),
        ],
        batch: batch(
          productId: 'p1',
          quantity: 10,
          createdAt: t0,
        ),
      );
      expect(linked?.id, 2);
    });

    test('linkPurchasesToBatches does not reuse one invoice for two batches', () {
      final t0 = DateTime(2024, 1, 1, 10);
      final t1 = DateTime(2024, 1, 1, 10, 0, 2);
      final first = batch(productId: 'p1', quantity: 10, createdAt: t0)..id = 1;
      final second = batch(productId: 'p1', quantity: 10, createdAt: t1)..id = 2;
      final linked = linkPurchasesToBatches(
        batches: [first, second],
        purchases: [
          purchase(id: 11, productId: 'p1', quantity: 10, createdAt: t0),
          purchase(id: 12, productId: 'p1', quantity: 10, createdAt: t1),
        ],
      );
      expect(linked[1]?.id, 11);
      expect(linked[2]?.id, 12);
    });

    test('returns null when product or qty do not match', () {
      final t = DateTime(2024, 1, 1);
      expect(
        findLinkedPurchaseForBatch(
          purchases: [
            purchase(id: 1, productId: 'p1', quantity: 5, createdAt: t),
          ],
          batch: batch(productId: 'p1', quantity: 10, createdAt: t),
        ),
        isNull,
      );
    });
  });
}
