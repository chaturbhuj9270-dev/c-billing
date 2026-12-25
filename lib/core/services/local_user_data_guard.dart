import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../access/tenant_context.dart';
import '../../features/billing/data/datasources/bill_cache_datasource.dart';
import '../../features/billing/domain/entities/bill_tax_settings.dart';
import '../../features/company/data/datasources/company_cache_datasource.dart';
import '../../features/customer/data/datasources/customer_cache_datasource.dart';
import '../../features/dashboard/data/datasources/dashboard_cache_datasource.dart';
import '../../features/dashboard/data/repositories/dashboard_repository.dart';
import '../../features/inventory_management/data/datasources/product_cache_datasource.dart';
import '../../features/inventory_management/data/datasources/purchase_cache_datasource.dart';
import '../../features/shop/data/repositories/shop_repository.dart';
import '../../features/supplier/data/datasources/supplier_cache_datasource.dart';
import 'biometric_service.dart';
import 'live_sync_service.dart';
import 'local_database.dart';
import 'sync_bootstrap.dart';
import 'sync_cursor_store.dart';
import 'unit_catalog_service.dart';

// Ensures the offline SQLite DB + prefs caches belong to the signed-in shop
// owner. Clears everything when the account changes so a new login never shows
// the previous user's data.
class LocalUserDataGuard {
  LocalUserDataGuard._();

  static const String _ownerKey = 'local_data_owner_id';

  // Known SharedPreferences keys that store user business data (not app settings).
  static const List<String> _userCacheKeys = [
    'customer_list_cache',
    'supplier_list_cache',
    'bill_list_cache',
    'product_list_cache',
    'held_bill_drafts_v1',
    'purchase_available_units',
    'purchase_custom_units',
    'purchase_default_unit',
  ];

  static const List<String> _userCacheKeyPrefixes = [
    'purchase_available_units_',
    'purchase_custom_units_',
    'purchase_default_unit_',
    'unit_catalog_cache_',
  ];

  // Call after AccessControlService.loadForCurrentUser().
  // Returns true when local data was wiped for a user switch.
  static Future<bool> ensureBoundToCurrentUser() async {
    final ownerId = TenantContext.dataOwnerIdOrNull;
    if (ownerId == null || ownerId.isEmpty) {
      debugPrint('[LocalUserDataGuard] No owner id yet — skip bind');
      return false;
    }

    final prefs = await SharedPreferences.getInstance();
    final previous = prefs.getString(_ownerKey);

    if (previous == ownerId) {
      debugPrint('[LocalUserDataGuard] Local data already bound to $ownerId');
      return false;
    }

    debugPrint(
      '[LocalUserDataGuard] Owner changed ($previous → $ownerId) — clearing local data',
    );
    // The old shop's unsent rows and its change signal must not be used for
    // the new shop. startAfterLogin() starts the sync again.
    LiveSyncService.instance.stop();
    previousOwnerIdForWipe = previous;
    await clearAllUserData();
    previousOwnerIdForWipe = null;
    await prefs.setString(_ownerKey, ownerId);
    debugPrint('[LocalUserDataGuard] Bound local data to $ownerId');
    return true;
  }

  // Wipe SQLite + user-scoped caches. Does not clear language/theme/credentials.
  static Future<void> clearAllUserData() async {
    try {
      if (LocalDatabase.instance.isInitialized) {
        await LocalDatabase.instance.clearAllData();
      }
    } catch (e) {
      debugPrint('[LocalUserDataGuard] SQLite clear failed: $e');
    }

    try {
      await CustomerCacheDataSource().clearCache();
      await SupplierCacheDataSource().clearCache();
      await BillCacheDataSource().clearCache();
      await ProductCacheDataSource().clearCache();
      await CompanyCacheDataSource().clearAll();
      await PurchaseCacheDataSource().clearAll();
      await DashboardCacheDataSource().clearAll();
      DashboardRepository.invalidateCache();
      // Process-wide shop cache must not leak UPI/logo to the next account.
      ShopRepository.clearSharedCache();
    } catch (e) {
      debugPrint('[LocalUserDataGuard] Cache clear failed: $e');
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      for (final key in _userCacheKeys) {
        await prefs.remove(key);
      }
      final dashKeys = prefs
          .getKeys()
          .where((k) => k.startsWith('dashboard_cache_'))
          .toList();
      for (final key in dashKeys) {
        await prefs.remove(key);
      }
      final unitKeys = prefs.getKeys().where((k) {
        return _userCacheKeyPrefixes.any((prefix) => k.startsWith(prefix));
      }).toList();
      for (final key in unitKeys) {
        await prefs.remove(key);
      }
      try {
        await UnitCatalogService.instance.clear();
      } catch (e) {
        debugPrint('[LocalUserDataGuard] Unit catalog clear failed: $e');
      }
      // Bill tax toggles are owner-scoped; still wipe legacy + scoped on logout.
      await BillTaxSettings.clearAllPrefs(prefs);
    } catch (e) {
      debugPrint('[LocalUserDataGuard] Prefs clear failed: $e');
    }

    SyncBootstrap.resetSyncCursors();
    await SyncCursorStore.clearAll();

    // Biometric lock used a global secure key; clear legacy + owner-scoped key
    // so the next account never inherits another user's lock.
    try {
      final prefs = await SharedPreferences.getInstance();
      final bound = prefs.getString(_ownerKey);
      await BiometricService.instance.clearLockPreferences(
        userId: previousOwnerIdForWipe ?? bound,
      );
    } catch (e) {
      debugPrint('[LocalUserDataGuard] Biometric lock clear failed: $e');
    }
  }

  /// Set by [ensureBoundToCurrentUser] before wipe so lock prefs can be scoped.
  static String? previousOwnerIdForWipe;

  // Call on logout so the next account always triggers a wipe.
  static Future<void> clearBinding() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_ownerKey);
    } catch (e) {
      debugPrint('[LocalUserDataGuard] clearBinding failed: $e');
    }
  }
}
