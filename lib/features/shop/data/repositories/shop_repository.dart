import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:c_billing/core/access/tenant_context.dart';
import '../../domain/entities/shop.dart';
import '../../offline/controllers/shop_image_cache_controller.dart';

/// Repository for fetching and managing shop details.
///
/// Cache is process-wide (static) so [clearCache] from Shop Details always
/// invalidates the shop used by Billing / Bills list / print flows.
class ShopRepository {
  final FirebaseFirestore _firestore;

  /// Shared across every [ShopRepository] instance in the app.
  static Shop? _cachedShop;

  @visibleForTesting
  static set debugShop(Shop? shop) => _cachedShop = shop;

  /// Raised by every save / clear, so a slow reply requested before it cannot
  /// bring old details back.
  static int _cacheVersion = 0;

  /// The load started by [preload], until it answers.
  static Future<Shop>? _preloading;

  /// How long a preview stays empty when this phone has no shop copy yet.
  static const Duration _previewWait = Duration(milliseconds: 700);

  ShopRepository({
    FirebaseFirestore? firestore,
  }) : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Loads the shop right after sign-in, before the first full sync fills the
  /// connection, so the first bill or report of a new install finds it ready.
  static Future<void> preload([ShopRepository? repository]) async {
    if (_cachedShop != null || _preloading != null) return;
    final loading = (repository ?? ShopRepository()).getShopDetails();
    _preloading = loading;
    try {
      await loading;
    } finally {
      if (identical(_preloading, loading)) _preloading = null;
    }
  }

  /// Get shop details for the current user.
  ///
  /// Merges logo / signature / QR from the local image cache when Firestore
  /// is missing those fields (common for large QR images or offline edits).
  Future<Shop> getShopDetails({bool forceRefresh = false}) async {
    if (_cachedShop != null && !forceRefresh) {
      return _cachedShop!;
    }

    try {
      final ownerId = TenantContext.dataOwnerId;
      final version = _cacheVersion;

      final doc = await _firestore
          .collection('users')
          .doc(ownerId)
          .collection('shop_details')
          .doc('main')
          .get();

      if (doc.exists && doc.data() != null) {
        final shop = await _hydrateImages(
          Shop.fromJson(doc.data()!),
          ownerId,
        );
        if (version == _cacheVersion &&
            TenantContext.dataOwnerIdOrNull == ownerId) {
          _cachedShop = shop;
        }
        return shop;
      }

      return Shop.empty;
    } catch (e) {
      debugPrint('[ERROR] Failed to fetch shop details: $e');
      // Offline / network failure: still try local image cache on last shop.
      if (_cachedShop != null) {
        return _cachedShop!;
      }
      return Shop.empty;
    }
  }

  /// Shop details for a document the user is waiting for.
  ///
  /// Asks the server first so the printed QR / UPI is current, but only for
  /// [quickWait]. On a slow connection the copy already on this phone is used
  /// while the server copy keeps loading for the next print. [Shop.empty] is
  /// returned only when this phone has never loaded the shop.
  Future<Shop> getShopDetailsForPrint() {
    final ownerId = TenantContext.dataOwnerIdOrNull;
    return resolveForPrint(
      server: getShopDetails(forceRefresh: true),
      inMemory: () => _cachedShop,
      onDevice: () => _loadOnDeviceShop(ownerId),
    );
  }

  /// For a preview that opens at once: [first] is the copy already on this
  /// phone, [current] the same server check as [getShopDetailsForPrint]. Wait
  /// for [current] before anything is printed or shared.
  ({Future<Shop> first, Future<Shop> current}) getShopDetailsForPreview() {
    final cached = _cachedShop;
    final preloading = _preloading;
    final current = getShopDetailsForPrint();
    return (
      first: cached == null || identical(cached, Shop.empty)
          ? firstForPreview(
              onDevice: _loadOnDeviceShop(TenantContext.dataOwnerIdOrNull),
              current: preloading == null
                  ? current
                  : Future.any([current, preloading]),
            )
          : Future.value(cached),
      current: current,
    );
  }

  /// The saved copy as soon as it is read, unless [current] is there earlier.
  /// Without a saved copy (new install) the document opens without the shop
  /// header after [quickWait]; the caller rebuilds it once [current] answers.
  @visibleForTesting
  static Future<Shop> firstForPreview({
    required Future<Shop?> onDevice,
    required Future<Shop> current,
    Duration quickWait = _previewWait,
  }) => Future.any<Shop>([
    current,
    onDevice.then((saved) => saved ?? current),
  ]).timeout(quickWait, onTimeout: () => Shop.empty);

  /// True when both copies give the same printed document.
  static bool printsSame(Shop a, Shop b) {
    if (identical(a, b)) return true;
    Map<String, dynamic> printed(Shop s) => s.toJson()
      ..remove('id')
      ..remove('updatedAt');
    return mapEquals(printed(a), printed(b));
  }

  @visibleForTesting
  static Future<Shop> resolveForPrint({
    required Future<Shop> server,
    required Shop? Function() inMemory,
    required Future<Shop?> Function() onDevice,
    Duration quickWait = const Duration(milliseconds: 800),
    Duration maxWait = const Duration(seconds: 10),
  }) async {
    Shop? usable(Shop? shop) => identical(shop, Shop.empty) ? null : shop;

    final Future<Shop?> pending = server.then<Shop?>(
      usable,
      onError: (Object _) => null,
    );
    return await pending.timeout(quickWait, onTimeout: () => null) ??
        usable(inMemory()) ??
        usable(await onDevice()) ??
        await pending.timeout(maxWait, onTimeout: () => null) ??
        Shop.empty;
  }

  /// Firestore's own offline copy; includes edits still waiting to upload.
  Future<Shop?> _loadOnDeviceShop(String? ownerId) async {
    if (ownerId == null) return null;
    Future<Shop?> read() async {
      final doc = await _firestore
          .collection('users')
          .doc(ownerId)
          .collection('shop_details')
          .doc('main')
          .get(const GetOptions(source: Source.cache));
      final data = doc.data();
      if (data == null) return null;
      return _hydrateImages(Shop.fromJson(data), ownerId);
    }

    try {
      // Covers the saved pictures too: the database is busy in a first sync.
      return await read().timeout(const Duration(seconds: 2));
    } catch (e) {
      debugPrint('[ShopRepository] No shop copy on this device: $e');
      return null;
    }
  }

  /// Prefer non-empty Firebase images, otherwise fall back to local cache.
  Future<Shop> _hydrateImages(Shop shop, String userId) async {
    try {
      final cached =
          await ShopImageCacheController.instance.getCachedImages(userId);
      if (cached == null || !cached.hasAnyImages) return shop;

      String? prefer(String? remote, String? local) {
        if (remote != null && remote.trim().isNotEmpty) return remote;
        if (local != null && local.trim().isNotEmpty) return local;
        return remote ?? local;
      }

      final logo = prefer(shop.shopLogoBase64, cached.shopLogoBase64);
      final signature = prefer(shop.signatureBase64, cached.signatureBase64);
      final qr = prefer(shop.qrCodeBase64, cached.qrCodeBase64);

      debugPrint(
        '[ShopRepository] Hydrated images '
        'logo=${logo?.isNotEmpty == true}, '
        'sig=${signature?.isNotEmpty == true}, '
        'qr=${qr?.isNotEmpty == true}',
      );

      return shop.copyWith(
        shopLogoBase64: logo,
        setShopLogoBase64: true,
        signatureBase64: signature,
        setSignatureBase64: true,
        qrCodeBase64: qr,
        setQrCodeBase64: true,
      );
    } catch (e) {
      debugPrint('[ShopRepository] Image cache hydrate failed: $e');
      return shop;
    }
  }

  /// Save or update shop details.
  Future<bool> saveShopDetails(Shop shop) async {
    try {
      final ownerId = TenantContext.dataOwnerId;

      await _firestore
          .collection('users')
          .doc(ownerId)
          .collection('shop_details')
          .doc('main')
          .set(shop.toJson(), SetOptions(merge: true));

      _cacheVersion++;
      _cachedShop = shop;
      return true;
    } catch (e) {
      debugPrint('[ERROR] Failed to save shop details: $e');
      return false;
    }
  }

  /// Stream of shop details changes.
  Stream<Shop> watchShopDetails() {
    final ownerId = TenantContext.dataOwnerIdOrNull;
    if (ownerId == null) {
      return Stream.value(Shop.empty);
    }

    return _firestore
        .collection('users')
        .doc(ownerId)
        .collection('shop_details')
        .doc('main')
        .snapshots()
        .asyncMap((doc) async {
      if (doc.exists && doc.data() != null) {
        final shop = await _hydrateImages(
          Shop.fromJson(doc.data()!),
          ownerId,
        );
        _cachedShop = shop;
        return shop;
      }
      return Shop.empty;
    });
  }

  /// Clear cached shop data for every repository instance.
  void clearCache() {
    _cacheVersion++;
    _cachedShop = null;
  }

  /// Static clear for call sites that don't hold a repository reference.
  static void clearSharedCache() {
    _cacheVersion++;
    _preloading = null;
    _cachedShop = null;
  }
}
