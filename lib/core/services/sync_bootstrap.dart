import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../features/billing/data/services/bill_sync_service.dart';
import '../../features/company/data/services/company_sync_service.dart';
import '../../features/customer/data/services/customer_sync_service.dart';
import '../../features/customer/data/services/customer_transaction_sync_service.dart';
import '../../features/event_order/data/services/event_order_sync_service.dart';
import '../../features/employee/data/services/salary_slip_sync_service.dart';
import '../../features/expense/data/services/expense_sync_service.dart';
import '../../features/inventory_management/data/services/purchase_batch_sync_service.dart';
import '../../features/inventory_management/data/services/purchase_sync_service.dart';
import '../../features/product/data/services/product_sync_service.dart';
import '../../features/shop/data/repositories/shop_repository.dart';
import '../../features/supplier/data/services/supplier_sync_service.dart';
import '../../features/supplier/data/services/supplier_transaction_sync_service.dart';
import '../access/tenant_context.dart';
import 'dashboard_refresh_service.dart';
import 'live_sync_service.dart';
import 'local_database.dart';
import 'local_user_data_guard.dart';
import 'purchase_settings_service.dart';
import 'unit_catalog_service.dart';
import 'sync_bootstrap_policy.dart';
import 'sync_cursor_store.dart';
import 'sync_pull_gate.dart';
import 'sync_query_helper.dart';
import 'sync_signal_service.dart';

// Boots sync services after auth. Same-shop reopen uses persisted incremental
// cursors (₹/month budget). Full collection download only after account switch
// / empty local DB. Clears in-memory sync cursors on logout.
class SyncBootstrap {
  SyncBootstrap._();

  static bool _initialized = false;
  static bool _syncInFlight = false;

  /// True while rows are being pulled, so local totals may be incomplete.
  static bool get isSyncing => _syncInFlight || _anySyncing();

  // Wire listeners/timers once. Safe to call repeatedly.
  // When [runInitialSync] is false, services only wire listeners — used by
  // startAfterLogin so forceFullRefresh is not raced by initialize syncs.
  static void initializeServices({bool runInitialSync = true}) {
    if (_initialized) {
      debugPrint('[SyncBootstrap] Services already initialized');
      return;
    }

    debugPrint('[SyncBootstrap] Initializing sync services...');
    CustomerSyncService.instance.initialize(runInitialSync: runInitialSync);
    CustomerTransactionSyncService.instance.initialize(
      runInitialSync: runInitialSync,
    );
    ProductSyncService.instance.initialize(runInitialSync: runInitialSync);
    SupplierSyncService.instance.initialize(runInitialSync: runInitialSync);
    SupplierTransactionSyncService.instance.initialize(
      runInitialSync: runInitialSync,
    );
    CompanySyncService.instance.initialize(runInitialSync: runInitialSync);
    PurchaseSyncService.instance.initialize(runInitialSync: runInitialSync);
    PurchaseBatchSyncService.instance.initialize(
      runInitialSync: runInitialSync,
    );
    BillSyncService.instance.initialize(runInitialSync: runInitialSync);
    EventOrderSyncService.instance.initialize(runInitialSync: runInitialSync);
    ExpenseSyncService.instance.initialize(runInitialSync: runInitialSync);
    SalarySlipSyncService.instance.initialize(runInitialSync: runInitialSync);
    _initialized = true;
    debugPrint('[SyncBootstrap] Sync services initialized');
  }

  // Call after AccessControlService.loadForCurrentUser() on login / session restore.
  // Prefer awaiting SubscriptionService.isSubscriptionValid() first so Cloud
  // Functions can confirm paid access before Firestore rules gate reads.
  // Safe to fire-and-forget so navigation is not blocked.
  static Future<void> startAfterLogin() async {
    if (_syncInFlight) {
      debugPrint('[SyncBootstrap] Post-login sync already running');
      return;
    }

    _syncInFlight = true;
    debugPrint('[SyncBootstrap] Starting post-login sync...');

    try {
      // Wipe previous account's offline data before pulling this user's data.
      final wiped = await LocalUserDataGuard.ensureBoundToCurrentUser();
      unawaited(ShopRepository.preload());

      // Catalog + selected chips live in product_settings/units (not Drift).
      // Cold-start init often ran before auth, so hydrate after owner is known.
      try {
        await PurchaseSettingsService.instance.reload();
        await UnitCatalogService.instance.reload();
      } catch (e) {
        debugPrint('[SyncBootstrap] Unit catalog reload failed: $e');
      }

      SyncQueryHelper.beginSession(FirebaseAuth.instance.currentUser?.uid);
      // Before LiveSync starts: a screen that asks for data without a cursor
      // downloads the whole collection.
      if (!wiped) await _restorePersistedCursors();
      initializeServices(runInitialSync: false);
      LiveSyncService.instance.start();

      await _waitForSyncIdle();

      final empty = await _localLooksEmpty();
      final mode = SyncBootstrapPolicy.decide(
        localDataWiped: wiped,
        localLooksEmpty: empty,
      );
      debugPrint('[SyncBootstrap] mode=$mode wiped=$wiped empty=$empty');

      if (mode == PostLoginSyncMode.fullRefresh) {
        await _runFullRefreshJobs();
      } else if (mode == PostLoginSyncMode.incremental) {
        await _runIncrementalJobs();
      } else {
        await _runFullRefreshJobs();
      }

      await persistCursorsFromServices();

      DashboardRefreshService.instance.notifyDataChanged();
      debugPrint('[SyncBootstrap] Post-login sync finished ($mode)');
    } finally {
      _syncInFlight = false;
    }
  }

  /// Snapshot in-memory pull cursors to disk (call on background / after sync).
  static Future<void> persistCursorsFromServices() async {
    final ownerId = TenantContext.dataOwnerIdOrNull;
    if (ownerId == null || ownerId.isEmpty) return;
    final pairs = <String, DateTime?>{
      'customers': CustomerSyncService.instance.lastSyncTime,
      'customer_transactions':
          CustomerTransactionSyncService.instance.lastSyncTime,
      'products': ProductSyncService.instance.lastSyncTime,
      'suppliers': SupplierSyncService.instance.lastSyncTime,
      'supplier_transactions':
          SupplierTransactionSyncService.instance.lastSyncTime,
      'companies': CompanySyncService.instance.lastSyncTime,
      'purchases': PurchaseSyncService.instance.lastSyncTime,
      'purchase_batches': PurchaseBatchSyncService.instance.lastSyncTime,
      'bills': BillSyncService.instance.lastSyncTime,
      'event_orders': EventOrderSyncService.instance.lastSyncTime,
      'expenses': ExpenseSyncService.instance.lastSyncTime,
      'salary_slips': SalarySlipSyncService.instance.lastSyncTime,
    };
    for (final entry in pairs.entries) {
      if (entry.value != null) {
        await SyncCursorStore.write(ownerId, entry.key, entry.value);
      }
    }
  }

  static Future<void> _restorePersistedCursors() async {
    final ownerId = TenantContext.dataOwnerIdOrNull;
    if (ownerId == null || ownerId.isEmpty) return;
    CustomerSyncService.instance.adoptPullCursor(
      await SyncCursorStore.read(ownerId, 'customers'),
    );
    CustomerTransactionSyncService.instance.adoptPullCursor(
      await SyncCursorStore.read(ownerId, 'customer_transactions'),
    );
    ProductSyncService.instance.adoptPullCursor(
      await SyncCursorStore.read(ownerId, 'products'),
    );
    SupplierSyncService.instance.adoptPullCursor(
      await SyncCursorStore.read(ownerId, 'suppliers'),
    );
    SupplierTransactionSyncService.instance.adoptPullCursor(
      await SyncCursorStore.read(ownerId, 'supplier_transactions'),
    );
    CompanySyncService.instance.adoptPullCursor(
      await SyncCursorStore.read(ownerId, 'companies'),
    );
    PurchaseSyncService.instance.adoptPullCursor(
      await SyncCursorStore.read(ownerId, 'purchases'),
    );
    PurchaseBatchSyncService.instance.adoptPullCursor(
      await SyncCursorStore.read(ownerId, 'purchase_batches'),
    );
    BillSyncService.instance.adoptPullCursor(
      await SyncCursorStore.read(ownerId, 'bills'),
    );
    EventOrderSyncService.instance.adoptPullCursor(
      await SyncCursorStore.read(ownerId, 'event_orders'),
    );
    ExpenseSyncService.instance.adoptPullCursor(
      await SyncCursorStore.read(ownerId, 'expenses'),
    );
    SalarySlipSyncService.instance.adoptPullCursor(
      await SyncCursorStore.read(ownerId, 'salary_slips'),
    );
  }

  /// Stock rows first: a product that can be billed always has them, so the
  /// first bill after sign-in reduces the stock.
  static Future<ProductSyncResult> loadStockAndProducts() async {
    try {
      await PurchaseBatchSyncService.instance.forceFullSync();
    } catch (e) {
      debugPrint('[SyncBootstrap] Stock load failed: $e');
    }
    return ProductSyncService.instance.forceFullRefresh();
  }

  static Future<void> _runFullRefreshJobs() async {
    final jobs = <String, Future<dynamic> Function()>{
      'customers': () => CustomerSyncService.instance.forceFullRefresh(),
      'customer_transactions': () =>
          CustomerTransactionSyncService.instance.forceFullRefresh(),
      'products': loadStockAndProducts,
      'suppliers': () => SupplierSyncService.instance.forceFullSync(),
      'supplier_transactions': () =>
          SupplierTransactionSyncService.instance.forceFullRefresh(),
      'companies': () => CompanySyncService.instance.forceFullSync(),
      'purchases': () => PurchaseSyncService.instance.forceFullSync(),
      'purchase_batches': () =>
          PurchaseBatchSyncService.instance.forceFullSync(),
      'bills': () => BillSyncService.instance.forceFullRefresh(),
      'event_orders': () => EventOrderSyncService.instance.forceFullRefresh(),
      'expenses': () => ExpenseSyncService.instance.forceFullSync(),
      'salary_slips': () => SalarySlipSyncService.instance.forceFullSync(),
    };
    await _runJobs(jobs);
  }

  static Future<void> _runIncrementalJobs() async {
    final jobs = <String, Future<dynamic> Function()>{
      'customers': () => CustomerSyncService.instance.syncNow(),
      'customer_transactions': () =>
          CustomerTransactionSyncService.instance.syncNow(),
      'products': () => ProductSyncService.instance.syncNow(),
      'suppliers': () => SupplierSyncService.instance.syncNow(),
      'supplier_transactions': () =>
          SupplierTransactionSyncService.instance.syncNow(),
      'companies': () => CompanySyncService.instance.syncNow(),
      'purchases': () => PurchaseSyncService.instance.syncNow(),
      'purchase_batches': () => PurchaseBatchSyncService.instance.syncNow(),
      'bills': () => BillSyncService.instance.syncNow(),
      'event_orders': () => EventOrderSyncService.instance.syncNow(),
      'expenses': () => ExpenseSyncService.instance.syncNow(),
      'salary_slips': () => SalarySlipSyncService.instance.syncNow(),
    };
    await _runJobs(jobs);
  }

  static Future<void> _runJobs(
    Map<String, Future<dynamic> Function()> jobs,
  ) async {
    final labels = jobs.keys.toList();
    final outcomes = await Future.wait(
      labels.map((label) => _safe(jobs[label]!, label)),
    );

    final retryLabels = <String>[];
    for (var i = 0; i < labels.length; i++) {
      // A refusal (no active plan) stays one; asking again is also billed.
      if (!outcomes[i] && !_refused.remove(labels[i])) {
        retryLabels.add(labels[i]);
      }
    }
    if (retryLabels.isNotEmpty) {
      debugPrint(
        '[SyncBootstrap] Retrying ${retryLabels.length} failed sync(s)...',
      );
      await Future.delayed(const Duration(seconds: 2));
      await Future.wait(
        retryLabels.map((label) => _safe(jobs[label]!, label)),
      );
    }
  }

  /// True when core tables have no rows (new device / wiped / brand-new shop).
  static Future<bool> _localLooksEmpty() async {
    try {
      if (!LocalDatabase.instance.isInitialized) return true;
      final db = LocalDatabase.instance.db;
      Future<int> count(String table) async {
        final row =
            await db.customSelect('SELECT COUNT(*) AS c FROM $table').getSingle();
        return row.read<int>('c');
      }

      final total = await count('customers') +
          await count('bills') +
          await count('products');
      return total <= 0;
    } catch (e) {
      debugPrint('[SyncBootstrap] localLooksEmpty failed: $e');
      // Fail open to full refresh so a new device is never stuck empty.
      return true;
    }
  }

  /// Best-effort push of pending local entities before logout wipe.
  /// Never blocks forever — timed out / failed sync still allows logout.
  static Future<void> flushPendingBeforeLogout({
    Duration timeout = const Duration(seconds: 8),
  }) async {
    debugPrint('[SyncBootstrap] Flushing pending sync before logout...');
    try {
      initializeServices(runInitialSync: false);
      await _runIncrementalJobs().timeout(timeout);
      // Other devices download only after this signal.
      await SyncSignalService.instance.flush().timeout(
        const Duration(seconds: 3),
      );
      debugPrint('[SyncBootstrap] Pre-logout flush finished');
    } catch (e) {
      debugPrint('[SyncBootstrap] Pre-logout flush skipped/failed: $e');
    }
  }

  // Clear in-memory sync state when local data is wiped (logout / session expiry).
  static void resetOnLogout() {
    debugPrint('[SyncBootstrap] Resetting sync state for logout');
    resetSyncCursors();
    _syncInFlight = false;
    final ownerId = TenantContext.dataOwnerIdOrNull;
    if (ownerId != null && ownerId.isNotEmpty) {
      unawaited(SyncCursorStore.clearOwner(ownerId));
    } else {
      unawaited(SyncCursorStore.clearAll());
    }
    LocalUserDataGuard.clearBinding();
  }

  static void resetSyncCursors() {
    SyncPullGate.instance.clear();
    CustomerSyncService.instance.resetSyncState();
    CustomerTransactionSyncService.instance.resetSyncState();
    ProductSyncService.instance.resetSyncState();
    SupplierSyncService.instance.resetSyncState();
    SupplierTransactionSyncService.instance.resetSyncState();
    CompanySyncService.instance.resetSyncState();
    PurchaseSyncService.instance.resetSyncState();
    PurchaseBatchSyncService.instance.resetSyncState();
    BillSyncService.instance.resetSyncState();
    EventOrderSyncService.instance.resetSyncState();
    ExpenseSyncService.instance.resetSyncState();
    SalarySlipSyncService.instance.resetSyncState();
  }

  static bool _anySyncing() {
    return CustomerSyncService.instance.isSyncing ||
        CustomerTransactionSyncService.instance.isSyncing ||
        ProductSyncService.instance.isSyncing ||
        SupplierSyncService.instance.isSyncing ||
        SupplierTransactionSyncService.instance.isSyncing ||
        CompanySyncService.instance.isSyncing ||
        PurchaseSyncService.instance.isSyncing ||
        PurchaseBatchSyncService.instance.isSyncing ||
        BillSyncService.instance.isSyncing ||
        EventOrderSyncService.instance.isSyncing ||
        ExpenseSyncService.instance.isSyncing ||
        SalarySlipSyncService.instance.isSyncing;
  }

  static Future<void> _waitForSyncIdle({
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (_anySyncing() && DateTime.now().isBefore(deadline)) {
      await Future.delayed(const Duration(milliseconds: 200));
    }
  }

  static final Set<String> _refused = {};

  static Future<bool> _safe(
    Future<dynamic> Function() action,
    String label,
  ) async {
    try {
      final result = await action();
      if (_isSuccess(result)) {
        debugPrint('[SyncBootstrap] ✓ $label');
        return true;
      }
      final err = _errorMessage(result) ?? 'success=false';
      if (err.contains('permission-denied')) _refused.add(label);
      debugPrint('[SyncBootstrap] ✗ $label: $err');
      return false;
    } catch (e) {
      debugPrint('[SyncBootstrap] ✗ $label: $e');
      return false;
    }
  }

  static bool _isSuccess(dynamic result) {
    if (result == null) return true;
    try {
      final success = (result as dynamic).success;
      if (success is bool) return success;
    } catch (_) {}
    return true;
  }

  static String? _errorMessage(dynamic result) {
    if (result == null) return null;
    try {
      final msg = (result as dynamic).errorMessage;
      if (msg is String && msg.isNotEmpty) return msg;
    } catch (_) {}
    return null;
  }
}
