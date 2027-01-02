import 'package:c_billing/core/utils/product_id_matching.dart';
import 'package:c_billing/features/inventory_management/domain/entities/grouped_product.dart';
import 'package:c_billing/features/inventory_management/domain/entities/product.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Product catalog({
    required String id,
    required int localId,
    required String name,
    required String company,
    required double stock,
  }) {
    final now = DateTime(2026, 1, 1);
    return Product(
      id: id,
      localId: localId,
      indexNo: localId,
      name: name,
      companyName: company,
      category: 'General',
      purchasePrice: 10,
      salesPrice: 20,
      currentStock: stock,
      createdAt: now,
      updatedAt: now,
    );
  }

  List<GroupedProduct> stockGroups({
    required List<Product> products,
    required List<_OpenBatch> batches,
  }) {
    final productById = <String, Product>{};
    final productByNormalizedName = <String, Product>{};
    for (final p in products) {
      for (final key in productLookupKeys(id: p.id, localId: p.localId)) {
        productById[key] = p;
      }
      final norm = p.name.trim().toLowerCase();
      if (norm.isNotEmpty) {
        productByNormalizedName.putIfAbsent(norm, () => p);
      }
    }

    return GroupedProduct.buildFromBatches(
      batches,
      productsWithoutBatches: products,
      productById: productById,
      productByNormalizedName: productByNormalizedName,
    );
  }

  test(
    'Stock All list keeps every catalog product when batch local ids were reused',
    () {
      // Live shop snapshot: catalog ids drifted from batch.productId.
      // Old id-only matching treated Wood Cutter as batched (local_2) and
      // dropped it because no open batch was named Wood Cutter.
      final products = [
        catalog(
          id: 'IeLSLy93P1qPGs9yVjMu',
          localId: 1,
          name: 'Bislery',
          company: 'Bislery India',
          stock: 56,
        ),
        catalog(
          id: 'V4s8aZjapPRi03Z032a6',
          localId: 2,
          name: 'Wood Cutter',
          company: 'Dewalt',
          stock: 9,
        ),
        catalog(
          id: 'hJHTe9vOzRoN96EsPJVU',
          localId: 3,
          name: 'Drill Machine',
          company: 'Dewalt',
          stock: 3,
        ),
        catalog(
          id: 'sqgjeEtIttebD3hGPpSl',
          localId: 4,
          name: 'PLIER',
          company: 'TAPARIA',
          stock: 0,
        ),
      ];
      final batches = [
        _OpenBatch(
          id: 1,
          productId: 'local_2',
          productName: 'Drill Machine',
          companyName: 'Dewalt',
          quantityRemaining: 4,
        ),
        _OpenBatch(
          id: 2,
          productId: 'local_4',
          productName: 'Bislery',
          companyName: 'Bislery India',
          quantityRemaining: 58,
        ),
        _OpenBatch(
          id: 4,
          productId: 'local_1',
          productName: 'PLIER',
          companyName: 'TAPARIA',
          quantityRemaining: 8,
        ),
      ];

      final groups = stockGroups(products: products, batches: batches);
      final names = groups.map((g) => g.productName).toSet();

      expect(
        names,
        containsAll(['Bislery', 'Wood Cutter', 'Drill Machine', 'PLIER']),
      );
      expect(groups, hasLength(4));
      expect(
        groups.firstWhere((g) => g.productName == 'Wood Cutter').totalStock,
        9,
      );
    },
  );

  test('id lookup yields to the batch name when local ids were reused', () {
    final wood = catalog(
      id: 'wood-server',
      localId: 2,
      name: 'Wood Cutter',
      company: 'Dewalt',
      stock: 9,
    );
    final drill = catalog(
      id: 'drill-server',
      localId: 3,
      name: 'Drill Machine',
      company: 'Dewalt',
      stock: 3,
    );
    final byId = <String, Product>{
      for (final p in [wood, drill])
        for (final key in productLookupKeys(id: p.id, localId: p.localId))
          key: p,
    };

    final hit = resolveProductForBatchLookup(
      batchProductId: 'local_2',
      normalizedProductName: 'drill machine',
      productById: byId,
      productByNormalizedName: {'wood cutter': wood, 'drill machine': drill},
    );
    expect(hit, same(drill));
  });

  test(
    'live shop ids keep Wood Cutter when local_1 is an open PLIER batch',
    () {
      // 19 Dec 2026 emulator snapshot after catalog ids shifted again.
      // Wood Cutter is local_1 with stock 9, but its own batch is consumed.
      // Open batch local_1 is PLIER. Id-only matching hid Wood Cutter.
      final products = [
        catalog(
          id: 'V4s8aZjapPRi03Z032a6',
          localId: 1,
          name: 'Wood Cutter',
          company: 'Dewalt',
          stock: 9,
        ),
        catalog(
          id: 'hJHTe9vOzRoN96EsPJVU',
          localId: 2,
          name: 'Drill Machine',
          company: 'Dewalt',
          stock: 3,
        ),
        catalog(
          id: 'sqgjeEtIttebD3hGPpSl',
          localId: 3,
          name: 'PLIER',
          company: 'TAPARIA',
          stock: 0,
        ),
        catalog(
          id: 'IeLSLy93P1qPGs9yVjMu',
          localId: 4,
          name: 'Bislery',
          company: 'Bislery India',
          stock: 58,
        ),
      ];
      final batches = [
        _OpenBatch(
          id: 1,
          productId: 'local_2',
          productName: 'Drill Machine',
          companyName: 'Dewalt',
          quantityRemaining: 4,
        ),
        _OpenBatch(
          id: 3,
          productId: 'local_1',
          productName: 'PLIER',
          companyName: 'TAPARIA',
          quantityRemaining: 8,
        ),
        _OpenBatch(
          id: 4,
          productId: 'local_4',
          productName: 'Bislery',
          companyName: 'Bislery India',
          quantityRemaining: 58,
        ),
      ];

      final groups = stockGroups(products: products, batches: batches);
      expect(
        groups.map((g) => g.productName).toSet(),
        containsAll(['Wood Cutter', 'Drill Machine', 'PLIER', 'Bislery']),
      );
      expect(groups, hasLength(4));
      expect(
        groups.firstWhere((g) => g.productName == 'Wood Cutter').totalStock,
        9,
      );
      expect(groups.firstWhere((g) => g.productName == 'PLIER').totalStock, 8);
    },
  );

  test('same-name catalog products stay as separate stock rows', () {
    final a = catalog(
      id: 'sugar-a',
      localId: 10,
      name: 'Sugar',
      company: 'A Co',
      stock: 4,
    );
    final b = catalog(
      id: 'sugar-b',
      localId: 11,
      name: 'Sugar',
      company: 'B Co',
      stock: 7,
    );
    final groups = stockGroups(products: [a, b], batches: const []);
    expect(groups, hasLength(2));
    expect(groups.map((g) => g.totalStock).toSet(), {4, 7});
  });

  test('same-name products stay listed when only one has an open batch', () {
    final a = catalog(
      id: 'sugar-a',
      localId: 10,
      name: 'Sugar',
      company: 'A Co',
      stock: 4,
    );
    final b = catalog(
      id: 'sugar-b',
      localId: 11,
      name: 'Sugar',
      company: 'B Co',
      stock: 7,
    );
    final groups = stockGroups(
      products: [a, b],
      batches: [
        _OpenBatch(
          id: 1,
          productId: 'orphan-sugar',
          productName: 'Sugar',
          companyName: 'A Co',
          quantityRemaining: 4,
        ),
      ],
    );
    expect(groups, hasLength(2));
    expect(groups.map((g) => g.totalStock).toSet(), containsAll([4, 7]));
  });
}

class _OpenBatch {
  _OpenBatch({
    required this.id,
    required this.productId,
    required this.productName,
    required this.companyName,
    required this.quantityRemaining,
  });

  final int id;
  final String productId;
  final String productName;
  final String companyName;
  final double quantityRemaining;
  double get purchasePrice => 10;
  double get sellingPrice => 20;
  DateTime get purchaseDate => DateTime(2026, 1, 1);
  String? get unit => null;
  String? get supplierName => null;
  String? get modelName => null;
  DateTime? get expiryDate => null;
  String? get batchNumber => null;
}
