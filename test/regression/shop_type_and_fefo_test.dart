import 'package:c_billing/core/services/inventory_batch_sort.dart';
import 'package:c_billing/features/inventory_management/domain/entities/purchase_batch.dart';
import 'package:c_billing/features/shop/domain/entities/shop.dart';
import 'package:c_billing/features/shop/domain/entities/shop_type.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ShopType', () {
    test('resolve maps legacy isPharmacy to medical', () {
      expect(
        ShopType.resolve(shopType: null, isPharmacy: true),
        ShopType.medical,
      );
      expect(
        ShopType.resolve(shopType: null, isPharmacy: false),
        ShopType.other,
      );
      expect(
        ShopType.resolve(shopType: ShopType.hardware, isPharmacy: true),
        ShopType.hardware,
      );
    });

    test('isPharmacyType only for medical', () {
      expect(ShopType.isPharmacyType(ShopType.medical), isTrue);
      expect(ShopType.isPharmacyType(ShopType.hardware), isFalse);
      expect(ShopType.isPharmacyType(ShopType.supermart), isFalse);
      expect(ShopType.isPharmacyType(ShopType.other), isFalse);
    });

    test('Shop.fromJson syncs shopType and isPharmacy', () {
      final legacy = Shop.fromJson({'isPharmacy': true, 'shopName': 'Med'});
      expect(legacy.shopType, ShopType.medical);
      expect(legacy.isPharmacy, isTrue);

      final hardware = Shop.fromJson({
        'shopType': ShopType.hardware,
        'isPharmacy': true, // ignored when shopType is present
        'shopName': 'Tools',
      });
      expect(hardware.shopType, ShopType.hardware);
      expect(hardware.isPharmacy, isFalse);

      final roundTrip = Shop.fromJson(hardware.toJson());
      expect(roundTrip.shopType, ShopType.hardware);
      expect(roundTrip.toJson()['shopType'], ShopType.hardware);
      expect(roundTrip.toJson()['isPharmacy'], isFalse);
    });
  });

  group('InventoryBatchSort FEFO', () {
    PurchaseBatch batch({
      required DateTime purchase,
      DateTime? expiry,
      String id = '1',
    }) {
      return PurchaseBatch(
        batchId: id,
        productId: 'p1',
        productName: 'Med',
        companyName: '',
        purchasePrice: 10,
        sellingPrice: 20,
        quantityPurchased: 10,
        quantityRemaining: 10,
        purchaseDate: purchase,
        unit: 'pcs',
        expiryDate: expiry,
        createdAt: purchase,
        updatedAt: purchase,
      );
    }

    test('useFefo true orders earliest expiry first; null expiry last', () {
      final early = batch(
        purchase: DateTime(2026, 3, 1),
        expiry: DateTime(2026, 6, 1),
        id: 'early',
      );
      final late = batch(
        purchase: DateTime(2026, 1, 1),
        expiry: DateTime(2026, 12, 1),
        id: 'late',
      );
      final noExp = batch(
        purchase: DateTime(2025, 1, 1),
        expiry: null,
        id: 'none',
      );
      final list = [late, noExp, early];
      list.sort(
        (a, b) => InventoryBatchSort.compareBatches(a, b, useFefo: true),
      );
      expect(list.map((b) => b.batchId).toList(), ['early', 'late', 'none']);
    });

    test('useFefo false keeps purchase-date FIFO', () {
      final older = batch(
        purchase: DateTime(2026, 1, 1),
        expiry: DateTime(2026, 12, 1),
        id: 'older',
      );
      final newer = batch(
        purchase: DateTime(2026, 6, 1),
        expiry: DateTime(2026, 7, 1),
        id: 'newer',
      );
      final list = [newer, older];
      list.sort(
        (a, b) => InventoryBatchSort.compareBatches(a, b, useFefo: false),
      );
      expect(list.map((b) => b.batchId).toList(), ['older', 'newer']);
    });
  });
}
