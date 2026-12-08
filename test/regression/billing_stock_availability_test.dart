import 'package:c_billing/core/utils/product_id_matching.dart';
import 'package:c_billing/features/billing/domain/utils/billing_stock_availability.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('productIdAliases', () {
    test('maps local_<id> and bare id to each other', () {
      expect(productIdAliases('local_7'), containsAll(['local_7', '7']));
      expect(productIdAliases('7'), containsAll(['7', 'local_7']));
    });

    test('keeps server ids and adds local_ prefix alias', () {
      final aliases = productIdAliases('abcServerId99');
      expect(aliases, containsAll(['abcServerId99', 'local_abcServerId99']));
    });
  });

  group('resolveEffectiveSaleStock', () {
    test('finds stock when batch key is bare id but product id is local_', () {
      final stock = resolveEffectiveSaleStock(
        productId: 'local_42',
        productCurrentStock: 0,
        productName: 'OPPO A7',
        batches: const [
          BillingStockBatch(
            productId: '42',
            productName: 'OPPO A7',
            quantityRemaining: 7,
          ),
        ],
      );
      expect(stock, 7);
    });

    test('finds stock by product name when ids diverged after sync', () {
      final stock = resolveEffectiveSaleStock(
        productId: 'firestoreProductAbc',
        productCurrentStock: 0,
        productName: 'OPPO A7',
        productCompanyName: 'OPPO',
        batches: const [
          BillingStockBatch(
            productId: 'legacy-orphan-key',
            productName: 'OPPO A7',
            companyName: 'OPPO',
            quantityRemaining: 7,
          ),
        ],
      );
      expect(stock, 7);
    });

    test('still reports 0 when no batches and product stock is 0', () {
      final stock = resolveEffectiveSaleStock(
        productId: 'local_1',
        productCurrentStock: 0,
        productName: 'OPPO A7',
        batches: const [],
      );
      expect(stock, 0);
    });

    test('still reports 0 when matching batches are fully consumed', () {
      final stock = resolveEffectiveSaleStock(
        productId: 'local_1',
        productCurrentStock: 99, // stale product row must not oversell
        productName: 'OPPO A7',
        batches: const [
          BillingStockBatch(
            productId: '1',
            productName: 'OPPO A7',
            quantityRemaining: 0,
          ),
        ],
      );
      expect(stock, 0);
    });

    test('falls back to product.currentStock when no batches exist', () {
      final stock = resolveEffectiveSaleStock(
        productId: 'local_9',
        productCurrentStock: 3,
        productName: 'Loose Item',
        batches: const [],
      );
      expect(stock, 3);
    });

    test('does not merge same name with different company', () {
      final stock = resolveEffectiveSaleStock(
        productId: 'firestoreA',
        productCurrentStock: 0,
        productName: 'OPPO A7',
        productCompanyName: 'Store A',
        batches: const [
          BillingStockBatch(
            productId: 'other',
            productName: 'OPPO A7',
            companyName: 'Store B',
            quantityRemaining: 7,
          ),
        ],
      );
      expect(stock, 0);
    });
  });

  group('batchBelongsToProduct', () {
    test('matches id aliases without needing name', () {
      expect(
        batchBelongsToProduct(
          batchProductId: '5',
          productId: 'local_5',
        ),
        isTrue,
      );
    });
  });
}
