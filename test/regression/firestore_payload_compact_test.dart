import 'package:c_billing/core/utils/firestore_payload_compact.dart';
import 'package:c_billing/features/inventory_management/offline/entities/purchase_batch_entity.dart';
import 'package:c_billing/features/inventory_management/offline/entities/purchase_entity.dart';
import 'package:c_billing/features/product/offline/entities/product_entity.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('compactFirestorePayload', () {
    test('omits null, empty string, empty map/list, configured zeros/defaults', () {
      final out = compactFirestorePayload(
        {
          'a': null,
          'b': '',
          'c': <String, dynamic>{},
          'd': <int>[],
          'e': 0,
          'f': 1,
          'g': 'ok',
          'h': true,
        },
        omitZeroKeys: const {'e'},
        omitDefaults: const {'f': 1, 'h': true},
      );
      expect(out.keys, ['g']);
      expect(out['g'], 'ok');
    });
  });

  group('ProductEntity.toSyncPayload compaction', () {
    test('empty product add omits zero prices/GST and keeps required keys', () {
      final p = ProductEntity.create(
        name: 'Widget',
        purchasePrice: 0,
        salesPrice: 0,
        currentStock: 0,
      );
      final payload = p.toSyncPayload();

      expect(payload.containsKey('purchasePrice'), isFalse);
      expect(payload.containsKey('salesPrice'), isFalse);
      expect(payload.containsKey('cgstPercent'), isFalse);
      expect(payload.containsKey('sgstPercent'), isFalse);
      expect(payload.containsKey('hsnCode'), isFalse);
      expect(payload.containsKey('unitsPerPack'), isFalse);
      expect(payload.containsKey('isActive'), isFalse);
      expect(payload.containsKey('id'), isFalse);
      expect(payload.containsKey('barcode'), isFalse);
      expect(payload.containsKey('description'), isFalse);
      expect(payload.containsKey('companyName'), isFalse);
      expect(payload.containsKey('category'), isFalse);

      expect(payload['name'], 'Widget');
      expect(payload['currentStock'], 0);
      expect(payload.containsKey('createdAt'), isTrue);
      expect(payload.containsKey('updatedAt'), isTrue);

      // Missing fields round-trip to today's defaults.
      final back = ProductEntity.fromServer({
        ...payload,
        'id': 'p1',
      });
      expect(back.purchasePrice, 0);
      expect(back.salesPrice, 0);
      expect(back.cgstPercent, 0);
      expect(back.sgstPercent, 0);
      expect(back.hsnCode, isNull);
      expect(back.unitsPerPack, 1);
      expect(back.isActive, isTrue);
      expect(back.currentStock, 0);
      expect(back.name, 'Widget');
    });

    test('keeps non-default prices, pack and GST when set', () {
      final p = ProductEntity.create(
        name: 'StripMed',
        purchasePrice: 10,
        salesPrice: 15,
        cgstPercent: 9,
        sgstPercent: 9,
        hsnCode: '3004',
        packUnit: 'Strip',
        unitsPerPack: 10,
        packSalesPrice: 140,
        unit: 'Tablet',
      );
      final payload = p.toSyncPayload();
      expect(payload['purchasePrice'], 10);
      expect(payload['salesPrice'], 15);
      expect(payload['cgstPercent'], 9);
      expect(payload['sgstPercent'], 9);
      expect(payload['hsnCode'], '3004');
      expect(payload['packUnit'], 'Strip');
      expect(payload['unitsPerPack'], 10);
      expect(payload['packSalesPrice'], 140);
      expect(payload['unit'], 'Tablet');
    });
  });

  group('PurchaseEntity.toSyncPayload compaction', () {
    test('non-GST purchase omits GST keys and keeps required fields', () {
      final purchase = PurchaseEntity.create(
        productId: 'prod1',
        productName: 'Widget',
        quantity: 5,
        unit: 'pcs',
        purchasePrice: 20,
        salesPrice: 30,
      );
      expect(purchase.isGstApplied, isFalse);
      final payload = purchase.toSyncPayload();

      expect(payload.containsKey('isGstApplied'), isFalse);
      expect(payload.containsKey('isTaxInclusive'), isFalse);
      expect(payload.containsKey('isInterstate'), isFalse);
      expect(payload.containsKey('cgstPercent'), isFalse);
      expect(payload.containsKey('sgstPercent'), isFalse);
      expect(payload.containsKey('igstPercent'), isFalse);
      expect(payload.containsKey('cgstAmount'), isFalse);
      expect(payload.containsKey('totalTaxAmount'), isFalse);
      expect(payload.containsKey('hsnCode'), isFalse);
      expect(payload.containsKey('claimItc'), isFalse);
      expect(payload.containsKey('taxableValue'), isFalse);
      expect(payload.containsKey('notes'), isFalse);
      expect(payload.containsKey('id'), isFalse);

      expect(payload['productId'], 'prod1');
      expect(payload['productName'], 'Widget');
      expect(payload['quantity'], 5);
      expect(payload['unit'], 'pcs');
      expect(payload['purchasePrice'], 20);
      expect(payload['salesPrice'], 30);
      expect(payload['totalAmount'], 100);
      expect(payload.containsKey('createdAt'), isTrue);
      expect(payload.containsKey('updatedAt'), isTrue);

      final back = PurchaseEntity.fromServer({
        ...payload,
        'id': 'pur1',
      });
      expect(back.isGstApplied, isFalse);
      expect(back.claimItc, isTrue);
      expect(back.cgstPercent, 0);
      expect(back.totalTaxAmount, 0);
      expect(back.taxableValue, 100); // fallback qty * price
      expect(back.quantity, 5);
      expect(back.totalAmount, 100);
    });

    test('GST purchase keeps snapshot; claimItc false is written', () {
      final withGst = PurchaseEntity(
        productId: 'prod1',
        productName: 'Widget',
        quantity: 2,
        unit: 'pcs',
        purchasePrice: 100,
        salesPrice: 150,
        totalAmount: 236,
        isGstApplied: true,
        isTaxInclusive: false,
        isInterstate: false,
        taxableValue: 200,
        cgstPercent: 9,
        sgstPercent: 9,
        cgstAmount: 18,
        sgstAmount: 18,
        totalTaxAmount: 36,
        hsnCode: '3004',
        claimItc: false,
        createdAt: DateTime(2024, 1, 1),
        updatedAt: DateTime(2024, 1, 1),
      );
      final payload = withGst.toSyncPayload();
      expect(payload['isGstApplied'], isTrue);
      expect(payload['taxableValue'], 200);
      expect(payload['cgstPercent'], 9);
      expect(payload['sgstPercent'], 9);
      expect(payload['cgstAmount'], 18);
      expect(payload['sgstAmount'], 18);
      expect(payload['totalTaxAmount'], 36);
      expect(payload['hsnCode'], '3004');
      expect(payload['claimItc'], isFalse);
      expect(payload.containsKey('isTaxInclusive'), isFalse); // default false
      expect(payload.containsKey('igstAmount'), isFalse);

      final back = PurchaseEntity.fromServer({...payload, 'id': 'g1'});
      expect(back.isGstApplied, isTrue);
      expect(back.claimItc, isFalse);
      expect(back.isTaxInclusive, isFalse);
    });
  });

  group('PurchaseBatchEntity.toSyncPayload compaction', () {
    test('omits empty optionals; keeps FIFO qty/prices', () {
      final batch = PurchaseBatchEntity.create(
        productId: 'prod1',
        productName: 'Widget',
        companyName: 'Acme',
        purchasePrice: 10,
        sellingPrice: 15,
        quantity: 8,
      );
      final payload = batch.toSyncPayload();
      expect(payload.containsKey('batchId'), isFalse);
      expect(payload.containsKey('modelName'), isFalse);
      expect(payload.containsKey('category'), isFalse);
      expect(payload.containsKey('supplierId'), isFalse);
      expect(payload.containsKey('notes'), isFalse);
      expect(payload.containsKey('isConsumed'), isFalse);
      expect(payload['productId'], 'prod1');
      expect(payload['productName'], 'Widget');
      expect(payload['quantityPurchased'], 8);
      expect(payload['quantityRemaining'], 8);
      expect(payload['purchasePrice'], 10);
      expect(payload['sellingPrice'], 15);
      expect(payload['unit'], 'pcs');
      expect(payload.containsKey('purchaseDate'), isTrue);
      expect(payload.containsKey('productUniqueKey'), isTrue);

      final back = PurchaseBatchEntity.fromServer({
        ...payload,
        'batchId': 'b1',
      });
      expect(back.modelName, '');
      expect(back.isConsumed, isFalse);
      expect(back.quantityRemaining, 8);
    });
  });
}
