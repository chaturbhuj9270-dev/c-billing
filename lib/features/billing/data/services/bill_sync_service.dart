import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/services/dashboard_refresh_service.dart';
import '../../../../core/services/sync_query_helper.dart';
import '../../../../core/services/sync_cost_gate.dart';
import '../../../../core/services/sync_cost_policy.dart';
import '../../../../core/services/sync_pull_gate.dart';
import '../../../../core/services/sync_signal_service.dart';
import '../../offline/controllers/bill_offline_controller.dart';
import '../../offline/entities/bill_entity.dart';
import 'bill_api_service.dart';

// Sync status for tracking sync state
enum BillSyncServiceStatus { idle, syncing, success, failed }

// Result of a sync operation
class BillSyncResult {
  final bool success;
  final int createdCount;
  final int updatedCount;
  final int deletedCount;
  final int downloadedCount;
  final int failedCount;
  final String? errorMessage;
  final Duration duration;

  BillSyncResult({
    required this.success,
    this.createdCount = 0,
    this.updatedCount = 0,
    this.deletedCount = 0,
    this.downloadedCount = 0,
    this.failedCount = 0,
    this.errorMessage,
    required this.duration,
  });

  int get totalSynced => createdCount + updatedCount + deletedCount;

  @override
  String toString() {
    if (success) {
      return 'Sync completed: ↑$createdCount new, ↑$updatedCount updated, ↑$deletedCount deleted, ↓$downloadedCount downloaded';
    }
    return 'Sync failed: $errorMessage';
  }
}

// Service for background synchronization of Bill data Implements delta sync - only syncs NEW, UPDATED, or DELETED bills
class BillSyncService extends ChangeNotifier {
  static BillSyncService? _instance;

  final BillOfflineController _offlineController;
  final BillApiService _apiService;
  final Connectivity _connectivity;

  BillSyncServiceStatus _status = BillSyncServiceStatus.idle;
  DateTime? _lastSyncTime;
  String? _lastError;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  Timer? _periodicSyncTimer;

  // Mutex to prevent concurrent sync operations
  bool _isSyncing = false;
  bool _initialized = false;
  /// Set when syncNow/forceFullRefresh is requested while a sync is already
  /// running so the missed request runs once the mutex clears.
  bool _rerunAfter = false;

  BillSyncService._({
    BillOfflineController? offlineController,
    BillApiService? apiService,
    Connectivity? connectivity,
  }) : _offlineController = offlineController ?? BillOfflineController.instance,
       _apiService = apiService ?? BillApiService.instance,
       _connectivity = connectivity ?? Connectivity();

  // Get the singleton instance
  static BillSyncService get instance {
    _instance ??= BillSyncService._();
    return _instance!;
  }

  // Current sync status
  BillSyncServiceStatus get status => _status;

  // Last successful sync time
  DateTime? get lastSyncTime => _lastSyncTime;

  // Last error message
  String? get lastError => _lastError;

  // Check if currently syncing
  bool get isSyncing => _status == BillSyncServiceStatus.syncing;

  // Initialize the sync service
  void initialize({bool runInitialSync = true}) {
    if (_initialized) return;
    _initialized = true;
    debugPrint('[BillSync] Initializing...');

    // Listen for connectivity changes
    // initialize() can run more than once (login, splash, pages): never stack
    // duplicate listeners/timers.
    _connectivitySubscription?.cancel();
    _periodicSyncTimer?.cancel();
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen((
      results,
    ) {
      if (_isConnected(results)) {
        if (!SyncCostPolicy.allowPerServiceConnectivitySync(
          liveSyncOwnsReconnect: SyncCostGate.liveSyncOwnsReconnect,
        )) {
          return;
        }
        debugPrint('[BillSync] Network available - triggering sync');
        Future.delayed(const Duration(seconds: 2), () => syncNow());
      }
    });

    // No background polling: LiveSyncService pushes right after local saves;
    // open screens pull via syncMeta/clock + LiveRefreshMixin / pull-to-refresh.

    // Initial sync (skipped when SyncBootstrap will forceFullRefresh)
    if (runInitialSync) {
      _initialSync();
    }

    debugPrint('[BillSync] Initialized');
  }

  void resetSyncState() {
    _lastSyncTime = null;
    _lastError = null;
    _isSyncing = false;
    _rerunAfter = false;
    _status = BillSyncServiceStatus.idle;
  }

  /// Restore a persisted incremental pull cursor (same shop, cold start).
  void adoptPullCursor(DateTime? cursor) {
    _lastSyncTime = cursor;
  }

  /// Drop the incremental cursor so the next pull is a full collection read.
  /// Used when LiveSync reconcile sees serverCount > localCount.
  void invalidatePullCursor() {
    _lastSyncTime = null;
  }

  // Initial sync logic - downloads all bills if local DB is empty
  Future<void> _initialSync() async {
    debugPrint('[BillSync] Starting initial sync...');

    try {
      final localCount = await _offlineController.getTotalCount();
      debugPrint('[BillSync] Initial sync check: $localCount local bills');

      // Check connectivity and auth
      final results = await _connectivity.checkConnectivity();
      final isConnected = _isConnected(results);
      final isAuth = _apiService.isAuthenticated;

      debugPrint('[BillSync] Connected: $isConnected, Authenticated: $isAuth');

      if (!isConnected || !isAuth) {
        debugPrint(
          '[BillSync] Not connected or not authenticated, will retry in 3 seconds',
        );
        // Retry after 3 seconds
        Future.delayed(const Duration(seconds: 3), () => _initialSync());
        return;
      }

      if (localCount == 0) {
        debugPrint('[BillSync] No local bills, downloading all from server...');
        await forceFullRefresh();
      } else {
        // Even with local data, sync to upload any pending changes
        debugPrint('[BillSync] Syncing pending local changes...');
        await syncNow();
      }
    } catch (e) {
      debugPrint('[BillSync] Initial sync failed: $e');
      // Retry after 5 seconds on error
      Future.delayed(const Duration(seconds: 5), () => _initialSync());
    }
  }

  // Dispose resources
  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    _periodicSyncTimer?.cancel();
    super.dispose();
  }

  // macOS often reports ConnectivityResult.other — treat any non-none as online.
  bool _isConnected(List<ConnectivityResult> results) {
    return results.any((r) => r != ConnectivityResult.none);
  }

  // Trigger immediate sync
  Future<BillSyncResult> syncNow() async {
    // Check if user is authenticated
    if (!_apiService.isAuthenticated) {
      debugPrint('[BillSync] User not authenticated, skipping sync');
      return BillSyncResult(
        success: false,
        errorMessage: 'User not authenticated',
        duration: Duration.zero,
      );
    }

    // Prevent concurrent syncs — queue one follow-up so a write/pull that
    // landed mid-flight is not dropped (LiveSync also sets rerun; this covers
    // direct syncNow callers such as connectivity / list refresh).
    if (_isSyncing) {
      _rerunAfter = true;
      debugPrint('[BillSync] Sync already in progress, queued rerun');
      return BillSyncResult(
        success: false,
        errorMessage: 'Sync already in progress',
        duration: Duration.zero,
      );
    }

    _isSyncing = true;
    final startTime = DateTime.now();
    _status = BillSyncServiceStatus.syncing;
    _lastError = null;
    notifyListeners();

    int created = 0;
    int updated = 0;
    int deleted = 0;
    int downloaded = 0;
    int failed = 0;

    try {
      // Check connectivity
      final connectivityResults = await _connectivity.checkConnectivity();
      if (!_isConnected(connectivityResults)) {
        throw Exception('No network connection');
      }

      debugPrint(
        '[BillSync] syncNow owner=${_apiService.debugOwnerId} '
        'cursor=$_lastSyncTime',
      );

      // Step 1: Push local changes to server
      final unsyncedBills = await _offlineController.getUnsyncedBills();
      debugPrint('[BillSync] Found ${unsyncedBills.length} unsynced bills');

      for (final bill in unsyncedBills) {
        debugPrint(
          '[BillSync] Processing bill ${bill.id}: syncStatus=${bill.syncStatus.name}, serverId=${bill.serverId}',
        );
        try {
          switch (bill.syncStatus) {
            case BillSyncStatus.newRecord:
              // Create on server
              debugPrint('[BillSync] Creating bill ${bill.id} on server...');
              final serverId = await _apiService.createBill(
                bill.toSyncPayload(),
              );
              debugPrint(
                '[BillSync] Bill ${bill.id} created on server with serverId: $serverId',
              );
              await _offlineController.markAsSynced(bill.id, serverId, sent: bill);
              debugPrint('[BillSync] Bill ${bill.id} marked as synced');
              created++;
              break;

            case BillSyncStatus.updated:
              // Update on server
              if (bill.serverId != null) {
                await _apiService.updateBill(
                  bill.serverId!,
                  bill.toSyncPayload(),
                );
                await _offlineController.markAsSynced(bill.id, bill.serverId!, sent: bill);
                updated++;
              }
              break;

            case BillSyncStatus.deleted:
              // Delete from server, then remove locally
              if (bill.serverId != null) {
                await _apiService.deleteBill(bill.serverId!);
              }
              await _offlineController.removeAfterServerDelete(bill.id);
              deleted++;
              break;

            case BillSyncStatus.synced:
              // Already synced, nothing to do
              break;
          }
        } catch (e) {
          debugPrint('[BillSync] Failed to sync bill ${bill.id}: $e');
          failed++;
        }
      }

      // Before the download: if that fails, other devices must still know.
      if (created > 0 || updated > 0 || deleted > 0) {
        _signalUpload(created);
      }

      // Step 2: Pull changes from server
      downloaded = await _pullServerChanges();

      _status = BillSyncServiceStatus.success;
      _lastSyncTime = DateTime.now();
      SyncPullGate.instance.commit('bills');
      notifyListeners();

      // Notify dashboard to refresh if any data was synced
      if (created > 0 || updated > 0 || deleted > 0 || downloaded > 0) {
        DashboardRefreshService.instance.notifyDataChanged(DataChangeType.bill);
      }

      final result = BillSyncResult(
        success: true,
        createdCount: created,
        updatedCount: updated,
        deletedCount: deleted,
        downloadedCount: downloaded,
        failedCount: failed,
        duration: DateTime.now().difference(startTime),
      );

      debugPrint('[BillSync] $result');
      return result;
    } catch (e) {
      _status = BillSyncServiceStatus.failed;
      _lastError = e.toString();
      notifyListeners();

      debugPrint('[BillSync] Sync failed: $e');
      return BillSyncResult(
        success: false,
        createdCount: created,
        updatedCount: updated,
        deletedCount: deleted,
        downloadedCount: downloaded,
        failedCount: failed,
        errorMessage: e.toString(),
        duration: DateTime.now().difference(startTime),
      );
    } finally {
      _isSyncing = false;
      if (_rerunAfter) {
        _rerunAfter = false;
        Future.microtask(() => unawaited(syncNow()));
      }
    }
  }

  void _signalUpload(int created) {
    SyncSignalService.instance.bump(
      dirtyEntities: {'bills', if (created > 0) 'products'},
    );
    // A new bill also lowers the stock of its products on the server, and
    // this device reads that back.
    if (created > 0) SyncPullGate.instance.forget(const ['products']);
  }

  // Pull changes from server
  Future<int> _pullServerChanges() async {
    try {
      // Empty local DB => full pull. Never trust an incremental cursor when
      // this device holds nothing (cross-device gap after an empty first sync).
      final localCount = await _offlineController.getTotalCount();
      final lastSync = SyncQueryHelper.pullSince(
        localCount: localCount,
        lastSync: _lastSyncTime,
      );
      if (localCount == 0 && _lastSyncTime != null) {
        debugPrint(
          '[BillSync] Local bills empty — forcing full pull '
          '(discarded cursor=$_lastSyncTime)',
        );
      }

      // Fetch bills from server (with optional since parameter)
      final serverBills = await _apiService.getBills(updatedSince: lastSync);

      debugPrint('[BillSync] Received ${serverBills.length} bills from server');

      if (serverBills.isNotEmpty) {
        await _offlineController.importFromServer(serverBills);
        return serverBills.length;
      }

      return 0;
    } catch (e) {
      debugPrint('[BillSync] Failed to pull server changes: $e');
      rethrow;
    }
  }

  // Force full refresh from server (downloads all bills)
  Future<BillSyncResult> forceFullRefresh() async {
    for (var i = 0; i < 50 && _isSyncing; i++) {
      await Future.delayed(const Duration(milliseconds: 200));
    }
    if (_isSyncing) {
      // Do not drop the login/full pull — finish with a queued syncNow that
      // will full-pull when local is still empty (see _pullServerChanges).
      _rerunAfter = true;
      _lastSyncTime = null;
      return BillSyncResult(
        success: false,
        errorMessage: 'Sync already in progress',
        duration: Duration.zero,
      );
    }

    _isSyncing = true;
    _lastSyncTime = null;
    final startTime = DateTime.now();
    _status = BillSyncServiceStatus.syncing;
    _lastError = null;
    notifyListeners();

    try {
      // First upload any local changes
      final unsyncedBills = await _offlineController.getUnsyncedBills();
      debugPrint(
        '[BillSync] Force refresh - uploading ${unsyncedBills.length} local changes first',
      );

      int created = 0;
      int updated = 0;
      int deleted = 0;

      for (final bill in unsyncedBills) {
        try {
          switch (bill.syncStatus) {
            case BillSyncStatus.newRecord:
              final serverId = await _apiService.createBill(
                bill.toSyncPayload(),
              );
              await _offlineController.markAsSynced(bill.id, serverId, sent: bill);
              created++;
              debugPrint('[BillSync] Created bill: ${bill.id} -> $serverId');
              break;
            case BillSyncStatus.updated:
              if (bill.serverId != null) {
                await _apiService.updateBill(
                  bill.serverId!,
                  bill.toSyncPayload(),
                );
                await _offlineController.markAsSynced(bill.id, bill.serverId!, sent: bill);
                updated++;
              }
              break;
            case BillSyncStatus.deleted:
              if (bill.serverId != null) {
                await _apiService.deleteBill(bill.serverId!);
              }
              await _offlineController.removeAfterServerDelete(bill.id);
              deleted++;
              break;
            case BillSyncStatus.synced:
              break;
          }
        } catch (e) {
          debugPrint('[BillSync] Failed to upload bill ${bill.id}: $e');
        }
      }

      if (created > 0 || updated > 0 || deleted > 0) _signalUpload(created);

      // Then download all from server
      debugPrint('[BillSync] Downloading all bills from server...');
      final serverBills = await _apiService.getBills();
      debugPrint(
        '[BillSync] Downloaded ${serverBills.length} bills from server',
      );

      // Import all
      await _offlineController.importFromServer(serverBills);

      _status = BillSyncServiceStatus.success;
      _lastSyncTime = DateTime.now();
      SyncPullGate.instance.commit('bills');
      notifyListeners();

      // Notify dashboard to refresh after full sync
      if (serverBills.isNotEmpty || created > 0 || updated > 0 || deleted > 0) {
        DashboardRefreshService.instance.notifyDataChanged(DataChangeType.bill);
      }

      final result = BillSyncResult(
        success: true,
        createdCount: created,
        updatedCount: updated,
        deletedCount: deleted,
        downloadedCount: serverBills.length,
        duration: DateTime.now().difference(startTime),
      );

      debugPrint('[BillSync] Force refresh completed: $result');
      return result;
    } catch (e) {
      _status = BillSyncServiceStatus.failed;
      _lastError = e.toString();
      notifyListeners();

      debugPrint('[BillSync] Force refresh failed: $e');
      return BillSyncResult(
        success: false,
        errorMessage: e.toString(),
        duration: DateTime.now().difference(startTime),
      );
    } finally {
      _isSyncing = false;
      if (_rerunAfter) {
        _rerunAfter = false;
        Future.microtask(() => unawaited(syncNow()));
      }
    }
  }

  // Get number of pending sync items
  Future<int> getPendingSyncCount() async {
    return await _offlineController.getUnsyncedCount();
  }
}
