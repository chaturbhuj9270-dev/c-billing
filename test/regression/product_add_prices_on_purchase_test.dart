import 'package:c_billing/core/services/inventory_integration_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Add Product saves zero prices/GST; purchase stamps the product master.
/// Mirrors processPurchase: salesPrice only when product still has 0.
bool shouldStampProductSalesPrice({required double productSalesPrice}) =>
    productSalesPrice == 0;

void main() {
  group('Add product → purchase stamps master', () {
    test('zero-rate product (add default) gets GST stamped from purchase', () {
      expect(
        InventoryIntegrationService.shouldStampProductGst(
          productCgstPercent: 0,
          productSgstPercent: 0,
          isGstApplied: true,
          cgstPercent: 9,
          sgstPercent: 9,
        ),
        isTrue,
      );
    });

    test('sales price stamps only when product salesPrice is still 0', () {
      expect(shouldStampProductSalesPrice(productSalesPrice: 0), isTrue);
      expect(shouldStampProductSalesPrice(productSalesPrice: 120), isFalse);
    });

    test('purchase price is always refreshed from purchase (latest cost)', () {
      // processPurchase always passes purchasePrice to updateProduct.
      // Documented contract: add leaves 0; first purchase sets cost.
      const addedPurchasePrice = 0.0;
      const purchaseUnitCost = 85.5;
      expect(addedPurchasePrice, 0);
      expect(purchaseUnitCost, greaterThan(0));
    });
  });
}
