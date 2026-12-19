import 'package:c_billing/features/inventory_management/domain/utils/purchase_batch_return_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PurchaseBatchReturnMath', () {
    test('badge none when no returns', () {
      expect(
        PurchaseBatchReturnMath.badge(
          quantityReturned: 0,
          quantityPurchased: 10,
        ),
        PurchaseBatchReturnBadge.none,
      );
    });

    test('badge partial when some returned', () {
      expect(
        PurchaseBatchReturnMath.badge(
          quantityReturned: 4,
          quantityPurchased: 10,
        ),
        PurchaseBatchReturnBadge.partial,
      );
    });

    test('badge fullyReturned when returned covers purchase', () {
      expect(
        PurchaseBatchReturnMath.badge(
          quantityReturned: 10,
          quantityPurchased: 10,
        ),
        PurchaseBatchReturnBadge.fullyReturned,
      );
      expect(
        PurchaseBatchReturnMath.badge(
          quantityReturned: 10.0000001,
          quantityPurchased: 10,
        ),
        PurchaseBatchReturnBadge.fullyReturned,
      );
    });

    test('sold excludes returned qty', () {
      expect(
        PurchaseBatchReturnMath.quantitySoldExcludingReturns(
          quantityPurchased: 10,
          quantityRemaining: 3,
          quantityReturned: 4,
        ),
        closeTo(3, 0.001),
      );
      expect(
        PurchaseBatchReturnMath.quantitySoldExcludingReturns(
          quantityPurchased: 10,
          quantityRemaining: 0,
          quantityReturned: 10,
        ),
        0,
      );
    });
  });
}
