import '../../../../core/database/app_database.dart';
import '../../../../core/database/local_store.dart';
import '../../../../core/services/local_database.dart';
import '../entities/shop_image_cache_entity.dart';

// Controller for managing shop image cache in the local database. Provides fast local access to shop images (logo, signature, QR code).
class ShopImageCacheController {
  static ShopImageCacheController? _instance;

  AppDatabase get _db => LocalDatabase.instance.db;

  ShopImageCacheController._();

  // Get the singleton instance
  static ShopImageCacheController get instance {
    _instance ??= ShopImageCacheController._();
    return _instance!;
  }

  // Get cached images for a user Returns null if no cache exists
  Future<ShopImageCacheEntity?> getCachedImages(String userId) async {
    for (final image in await _db.loadShopImages()) {
      if (image.userId == userId) return image;
    }
    return null;
  }

  // Save images to local cache Creates new entry or updates existing one
  Future<void> saveToCache({
    required String userId,
    String? shopLogoBase64,
    String? signatureBase64,
    String? qrCodeBase64,
  }) async {
    // Check if cache already exists for this user
    final existing = await getCachedImages(userId);

    if (existing != null) {
      // Update existing cache
      final updated = existing.copyWith(
        shopLogoBase64: shopLogoBase64 ?? existing.shopLogoBase64,
        signatureBase64: signatureBase64 ?? existing.signatureBase64,
        qrCodeBase64: qrCodeBase64 ?? existing.qrCodeBase64,
        updatedAt: DateTime.now(),
      );
      await _db.saveShopImage(updated);
    } else {
      // Create new cache entry
      final newCache = ShopImageCacheEntity(
        userId: userId,
        shopLogoBase64: shopLogoBase64,
        signatureBase64: signatureBase64,
        qrCodeBase64: qrCodeBase64,
        updatedAt: DateTime.now(),
      );
      await _db.saveShopImage(newCache);
    }
  }

  /// Apply the Shop Details UI image state exactly.
  ///
  /// Null means the user has no image (removed or never set) — clear the
  /// cache field. Do not use [syncFromFirebase] for this path: that prefers
  /// keeping local blobs when cloud omits large images.
  Future<void> applyUiImages({
    required String userId,
    String? shopLogoBase64,
    String? signatureBase64,
    String? qrCodeBase64,
  }) async {
    await updateLogo(userId, shopLogoBase64);
    await updateSignature(userId, signatureBase64);
    await updateQrCode(userId, qrCodeBase64);
  }

  // Update specific image in cache. Null clears the logo.
  Future<void> updateLogo(String userId, String? logoBase64) async {
    final existing = await getCachedImages(userId);
    final clear = logoBase64 == null || logoBase64.trim().isEmpty;

    if (existing != null) {
      final updated = existing.copyWith(
        shopLogoBase64: clear ? null : logoBase64,
        clearShopLogoBase64: clear,
        updatedAt: DateTime.now(),
      );
      await _db.saveShopImage(updated);
    } else if (!clear) {
      final newCache = ShopImageCacheEntity(
        userId: userId,
        shopLogoBase64: logoBase64,
        updatedAt: DateTime.now(),
      );
      await _db.saveShopImage(newCache);
    }
  }

  // Update signature in cache. Null clears the signature.
  Future<void> updateSignature(String userId, String? signatureBase64) async {
    final existing = await getCachedImages(userId);
    final clear = signatureBase64 == null || signatureBase64.trim().isEmpty;

    if (existing != null) {
      final updated = existing.copyWith(
        signatureBase64: clear ? null : signatureBase64,
        clearSignatureBase64: clear,
        updatedAt: DateTime.now(),
      );
      await _db.saveShopImage(updated);
    } else if (!clear) {
      final newCache = ShopImageCacheEntity(
        userId: userId,
        signatureBase64: signatureBase64,
        updatedAt: DateTime.now(),
      );
      await _db.saveShopImage(newCache);
    }
  }

  // Update QR code in cache. Null clears the QR.
  Future<void> updateQrCode(String userId, String? qrCodeBase64) async {
    final existing = await getCachedImages(userId);
    final clear = qrCodeBase64 == null || qrCodeBase64.trim().isEmpty;

    if (existing != null) {
      final updated = existing.copyWith(
        qrCodeBase64: clear ? null : qrCodeBase64,
        clearQrCodeBase64: clear,
        updatedAt: DateTime.now(),
      );
      await _db.saveShopImage(updated);
    } else if (!clear) {
      final newCache = ShopImageCacheEntity(
        userId: userId,
        qrCodeBase64: qrCodeBase64,
        updatedAt: DateTime.now(),
      );
      await _db.saveShopImage(newCache);
    }
  }

  // Remove specific image from cache
  Future<void> removeLogo(String userId) async {
    await updateLogo(userId, null);
  }

  Future<void> removeSignature(String userId) async {
    await updateSignature(userId, null);
  }

  Future<void> removeQrCode(String userId) async {
    await updateQrCode(userId, null);
  }

  // Clear all cached images for a user
  Future<void> clearCache(String userId) async {
    final existing = await getCachedImages(userId);
    if (existing == null) return;
    await _db.deleteShopImageById(existing.id);
  }

  /// Sync images from Firebase into local cache.
  ///
  /// Important: empty/null Firebase values must NOT wipe images that only
  /// exist locally (large QR/logo often fail Firestore's 1MB doc limit).
  /// Explicit removals from Shop Details use [removeLogo] / [applyUiImages].
  Future<void> syncFromFirebase({
    required String userId,
    String? shopLogoBase64,
    String? signatureBase64,
    String? qrCodeBase64,
  }) async {
    final existing = await getCachedImages(userId);
    final now = DateTime.now();

    String? prefer(String? remote, String? local) {
      if (remote != null && remote.trim().isNotEmpty) return remote;
      if (local != null && local.trim().isNotEmpty) return local;
      return null;
    }

    final mergedLogo = prefer(shopLogoBase64, existing?.shopLogoBase64);
    final mergedSignature =
        prefer(signatureBase64, existing?.signatureBase64);
    final mergedQr = prefer(qrCodeBase64, existing?.qrCodeBase64);

    if (existing != null) {
      final updated = ShopImageCacheEntity(
        userId: userId,
        shopLogoBase64: mergedLogo,
        signatureBase64: mergedSignature,
        qrCodeBase64: mergedQr,
        lastSyncedAt: now,
        updatedAt: now,
      )..id = existing.id;
      await _db.saveShopImage(updated);
    } else if (mergedLogo != null ||
        mergedSignature != null ||
        mergedQr != null) {
      await _db.saveShopImage(
        ShopImageCacheEntity(
          userId: userId,
          shopLogoBase64: mergedLogo,
          signatureBase64: mergedSignature,
          qrCodeBase64: mergedQr,
          lastSyncedAt: now,
          updatedAt: now,
        ),
      );
    }
  }
}
