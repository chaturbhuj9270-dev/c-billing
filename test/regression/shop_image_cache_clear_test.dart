import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/features/shop/offline/entities/shop_image_cache_entity.dart';

void main() {
  group('ShopImageCacheEntity.copyWith clear flags', () {
    late ShopImageCacheEntity base;

    setUp(() {
      base = ShopImageCacheEntity(
        userId: 'owner-1',
        shopLogoBase64: 'logo-bytes',
        signatureBase64: 'sig-bytes',
        qrCodeBase64: 'qr-bytes',
        updatedAt: DateTime(2026, 1, 1),
      )..id = 7;
    });

    test('passing null alone keeps previous logo (legacy prefer semantics)', () {
      final updated = base.copyWith(shopLogoBase64: null);
      expect(updated.shopLogoBase64, 'logo-bytes');
    });

    test('clearShopLogoBase64 nulls the logo', () {
      final updated = base.copyWith(clearShopLogoBase64: true);
      expect(updated.shopLogoBase64, isNull);
      expect(updated.signatureBase64, 'sig-bytes');
      expect(updated.qrCodeBase64, 'qr-bytes');
      expect(updated.id, 7);
    });

    test('clearSignatureBase64 and clearQrCodeBase64 null those fields', () {
      final updated = base.copyWith(
        clearSignatureBase64: true,
        clearQrCodeBase64: true,
      );
      expect(updated.shopLogoBase64, 'logo-bytes');
      expect(updated.signatureBase64, isNull);
      expect(updated.qrCodeBase64, isNull);
    });

    test('setting a new logo replaces without clear flag', () {
      final updated = base.copyWith(shopLogoBase64: 'new-logo');
      expect(updated.shopLogoBase64, 'new-logo');
    });
  });
}
