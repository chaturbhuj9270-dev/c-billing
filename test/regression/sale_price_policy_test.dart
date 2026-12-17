import 'package:c_billing/features/inventory_management/domain/utils/sale_price_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SalePricePolicy.isAboveCost', () {
    test('sale strictly above cost passes', () {
      expect(
        SalePricePolicy.isAboveCost(sale: 12, cost: 10),
        isTrue,
      );
    });

    test('sale equal to cost fails', () {
      expect(
        SalePricePolicy.isAboveCost(sale: 10, cost: 10),
        isFalse,
      );
    });

    test('sale below cost fails', () {
      expect(
        SalePricePolicy.isAboveCost(sale: 9.5, cost: 10),
        isFalse,
      );
    });

    test('values within epsilon of cost are not above', () {
      expect(
        SalePricePolicy.isAboveCost(
          sale: 10 + SalePricePolicy.epsilon,
          cost: 10,
        ),
        isFalse,
      );
      expect(
        SalePricePolicy.isAboveCost(
          sale: 10 + SalePricePolicy.epsilon + 0.001,
          cost: 10,
        ),
        isTrue,
      );
    });
  });

  group('SalePricePolicy pack buy', () {
    test('both pack and subunit sales must exceed their costs', () {
      expect(
        SalePricePolicy.isPackBuySalesAboveCost(
          packSale: 80,
          packPurchase: 70,
          unitSale: 9,
          unitPurchase: 7,
        ),
        isTrue,
      );
      expect(
        SalePricePolicy.isPackBuySalesAboveCost(
          packSale: 70,
          packPurchase: 70,
          unitSale: 9,
          unitPurchase: 7,
        ),
        isFalse,
      );
      expect(
        SalePricePolicy.isPackBuySalesAboveCost(
          packSale: 80,
          packPurchase: 70,
          unitSale: 7,
          unitPurchase: 7,
        ),
        isFalse,
      );
    });
  });

  group('SalePricePolicy billing (pack-aware base terms)', () {
    test('strip sale vs tablet cost uses base conversion', () {
      // Strip sale ₹80, 10 tablets/strip, cost ₹7/tablet → ₹8/base > ₹7
      expect(
        SalePricePolicy.isBillingSaleAboveCost(
          salePerSellUnit: 80,
          purchasePricePerBase: 7,
          sellingAsPack: true,
          unitsPerPack: 10,
        ),
        isTrue,
      );
      // Strip sale ₹70 → ₹7/base == cost → invalid
      expect(
        SalePricePolicy.isBillingSaleAboveCost(
          salePerSellUnit: 70,
          purchasePricePerBase: 7,
          sellingAsPack: true,
          unitsPerPack: 10,
        ),
        isFalse,
      );
    });

    test('flat sell unit compares sale to base cost directly', () {
      expect(
        SalePricePolicy.isBillingSaleAboveCost(
          salePerSellUnit: 12,
          purchasePricePerBase: 10,
          sellingAsPack: false,
          unitsPerPack: 1,
        ),
        isTrue,
      );
      expect(
        SalePricePolicy.isBillingSaleAboveCost(
          salePerSellUnit: 10,
          purchasePricePerBase: 10,
          sellingAsPack: false,
        ),
        isFalse,
      );
    });

    test('resolveBillingCostPerBase prefers product master when set', () {
      expect(
        SalePricePolicy.resolveBillingCostPerBase(
          productPurchasePrice: 11,
          linePurchasePrice: 9,
        ),
        11,
      );
      expect(
        SalePricePolicy.resolveBillingCostPerBase(
          productPurchasePrice: 0,
          linePurchasePrice: 9,
        ),
        9,
      );
    });
  });
}
