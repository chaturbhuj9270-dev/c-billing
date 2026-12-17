import 'package:c_billing/core/utils/product_id_matching.dart';
import 'package:c_billing/features/billing/domain/utils/medical_storage_location.dart';
import 'package:c_billing/features/inventory_management/domain/entities/grouped_product.dart';
import 'package:c_billing/features/inventory_management/domain/entities/product.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Stock card meta badges', () {
    ProductSubEntry entry({
      int indexNo = 0,
      String? barcode,
      String? storageLocation,
      double stock = 5,
    }) {
      return ProductSubEntry(
        productId: '1',
        productName: 'Nike Shoes',
        companyName: 'Boat',
        purchasePrice: 10,
        salesPrice: 20,
        stockQuantity: stock,
        purchaseDate: DateTime(2026, 1, 1),
        indexNo: indexNo,
        barcode: barcode,
        storageLocation: storageLocation,
      );
    }

    test('productCodeBadge prefers #indexNo over barcode', () {
      final group = GroupedProduct(
        productName: 'Nike Shoes',
        subEntries: [
          entry(indexNo: 101, barcode: '890123'),
        ],
      );
      expect(group.productCodeBadge, '#101');
      expect(group.indexNo, 101);
      expect(group.barcode, '890123');
    });

    test('productCodeBadge falls back to barcode when indexNo unset', () {
      final group = GroupedProduct(
        productName: 'Nike Shoes',
        subEntries: [entry(barcode: ' 890123 ')],
      );
      expect(group.productCodeBadge, '890123');
    });

    test('productCodeBadge is null when neither set', () {
      final group = GroupedProduct(
        productName: 'Nike Shoes',
        subEntries: [entry()],
      );
      expect(group.productCodeBadge, isNull);
    });

    test('storageLocationBadge trims and hides empty', () {
      expect(
        GroupedProduct(
          productName: 'Med',
          subEntries: [entry(storageLocation: ' AB1 ')],
        ).storageLocationBadge,
        'AB1',
      );
      expect(
        GroupedProduct(
          productName: 'Med',
          subEntries: [entry(storageLocation: '  ')],
        ).storageLocationBadge,
        isNull,
      );
      expect(
        MedicalStorageLocation.showOnStockCard(
          GroupedProduct(
            productName: 'Med',
            subEntries: [entry(storageLocation: 'AB1')],
          ).storageLocationBadge,
        ),
        isTrue,
      );
    });

    test('lowStockThreshold still uses minStockLevel (unchanged)', () {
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
            indexNo: 9,
            storageLocation: 'R1',
          ),
        ],
      );
      expect(group.lowStockThreshold(), 5);
      expect(group.isLowStock(), isFalse);
      expect(group.productCodeBadge, '#9');
      expect(group.storageLocationBadge, 'R1');
    });
  });

  group('Stock card product id resolution', () {
    Product catalog({
      required String id,
      int? localId,
      String name = 'tapal ER',
      String? storageLocation = 'AB1',
      int indexNo = 42,
      String? barcode,
    }) {
      final now = DateTime(2026, 1, 1);
      return Product(
        id: id,
        localId: localId,
        indexNo: indexNo,
        name: name,
        companyName: 'Acme Corp',
        category: 'Med',
        purchasePrice: 10,
        salesPrice: 20,
        currentStock: 5,
        createdAt: now,
        updatedAt: now,
        storageLocation: storageLocation,
        barcode: barcode,
      );
    }

    test('productLookupKeys includes local_<driftId> when localId set', () {
      final keys = productLookupKeys(
        id: 'firestoreAbc',
        localId: 7,
      );
      expect(
        keys,
        containsAll(['firestoreAbc', 'local_firestoreAbc', '7', 'local_7']),
      );
    });

    test('resolveProductForBatchLookup finds via local_ after sync id change',
        () {
      final product = catalog(id: 'serverTapal', localId: 7);
      final byId = <String, Product>{};
      for (final key
          in productLookupKeys(id: product.id, localId: product.localId)) {
        byId[key] = product;
      }
      final hit = resolveProductForBatchLookup(
        batchProductId: 'local_7',
        normalizedProductName: 'tapal er',
        productById: byId,
      );
      expect(hit, same(product));
      expect(hit!.storageLocation, 'AB1');
      expect(hit.indexNo, 42);
    });

    test('resolveProductForBatchLookup falls back to normalized name', () {
      final product = catalog(id: 'serverTapal', localId: 7);
      final hit = resolveProductForBatchLookup(
        batchProductId: 'orphan-legacy-key',
        normalizedProductName: 'tapal er',
        productById: {product.id: product},
        productByNormalizedName: {'tapal er': product},
      );
      expect(hit, same(product));
    });

    test(
        'buildFromBatches copies location+code when batch uses local_ and product has serverId',
        () {
      final product = catalog(id: 'serverTapal', localId: 7, indexNo: 42);
      final byId = <String, Product>{};
      for (final key
          in productLookupKeys(id: product.id, localId: product.localId)) {
        byId[key] = product;
      }

      final groups = GroupedProduct.buildFromBatches(
        [
          _FakeBatch(
            id: 1,
            productId: 'local_7',
            productName: 'tapal ER',
            companyName: 'Acme Corp',
            purchasePrice: 10,
            sellingPrice: 20,
            quantityRemaining: 5,
            purchaseDate: DateTime(2026, 1, 1),
          ),
        ],
        productById: byId,
      );

      expect(groups, hasLength(1));
      expect(groups.first.storageLocationBadge, 'AB1');
      expect(groups.first.productCodeBadge, '#42');
      expect(groups.first.totalStock, 5);
    });

    test('buildFromBatches name fallback enriches meta when ids fully diverge',
        () {
      final product = catalog(
        id: 'serverTapal',
        localId: 7,
        storageLocation: 'AB1',
        indexNo: 0,
        barcode: '890111',
      );
      final groups = GroupedProduct.buildFromBatches(
        [
          _FakeBatch(
            id: 1,
            productId: 'totally-orphan',
            productName: 'tapal ER',
            companyName: 'Acme Corp',
            purchasePrice: 10,
            sellingPrice: 20,
            quantityRemaining: 5,
            purchaseDate: DateTime(2026, 1, 1),
          ),
        ],
        productById: {product.id: product},
        productByNormalizedName: {'tapal er': product},
      );

      expect(groups.first.storageLocationBadge, 'AB1');
      expect(groups.first.productCodeBadge, '890111');
    });

    test(
        'buildFromBatches does not invent a code when indexNo 0 and no barcode',
        () {
      final product = catalog(
        id: 'serverTapal',
        localId: 7,
        indexNo: 0,
        barcode: null,
        storageLocation: 'AB1',
      );
      final byId = <String, Product>{};
      for (final key
          in productLookupKeys(id: product.id, localId: product.localId)) {
        byId[key] = product;
      }
      final groups = GroupedProduct.buildFromBatches(
        [
          _FakeBatch(
            id: 1,
            productId: 'local_7',
            productName: 'tapal ER',
            companyName: 'Acme Corp',
            purchasePrice: 10,
            sellingPrice: 20,
            quantityRemaining: 5,
            purchaseDate: DateTime(2026, 1, 1),
          ),
        ],
        productById: byId,
      );
      expect(groups.first.storageLocationBadge, 'AB1');
      expect(groups.first.productCodeBadge, isNull);
    });
  });
}

/// Duck-typed batch for [GroupedProduct.buildFromBatches] (uses dynamic fields).
class _FakeBatch {
  _FakeBatch({
    required this.id,
    required this.productId,
    required this.productName,
    required this.companyName,
    required this.purchasePrice,
    required this.sellingPrice,
    required this.quantityRemaining,
    required this.purchaseDate,
    this.unit,
    this.supplierName,
    this.modelName,
    this.expiryDate,
  });

  final int id;
  final String productId;
  final String productName;
  final String companyName;
  final double purchasePrice;
  final double sellingPrice;
  final double quantityRemaining;
  final DateTime purchaseDate;
  final String? unit;
  final String? supplierName;
  final String? modelName;
  final DateTime? expiryDate;
}
