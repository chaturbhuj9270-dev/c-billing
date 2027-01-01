import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/services/dashboard_refresh_service.dart';
import '../../../../core/services/sync_cost_gate.dart';
import '../../../../core/services/sync_cost_policy.dart';
import '../../../../core/services/sync_pull_gate.dart';
import '../../../../core/services/sync_query_helper.dart';
import '../../../../core/services/sync_signal_service.dart';
import '../../offline/controllers/purchase_offline_controller.dart';
import '../../offline/entities/purchase_entity.dart';
import 'purchase_api_service.dart';

// Sync status for tracking sync state
enum PurchaseSyncServiceStatus { idle, syncing, success, failed }

// Result of a sync operation
class PurchaseSyncResult {
  final bool success;
  final int createdCount;
  final int updatedCount;
  final int deletedCount;
  final int downloadedCount;
  final int failedCount;
  final String? errorMessage;
  final Duration duration;

  PurchaseSyncResult({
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

// Service for background synchronization of Purchase data Implements delta sync - only syncs NEW, UPDATED, or DELETED purchases
class PurchaseSyncService extends ChangeNotifier {
  static PurchaseSyncService? _instance;

  final PurchaseOfflineController _offlineController;
  final PurchaseApiService _apiService;
  final Connectivity _connectivity;

  PurchaseSyncServiceStatus _status = PurchaseSyncServiceStatus.idle;
  DateTime? _lastSyncTime;
  String? _lastError;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  Timer? _periodicSyncTimer;
  Timer? _connectivityDebounceTimer;

  // Mutex to prevent concurrent sync operations
  bool _isSyncing = false;
  bool _initialized = false;

  PurchaseSyncService._({
    PurchaseOfflineController? offlineController,
    PurchaseApiService? apiService,
    Connectivity? connectivity,
  }) : _offlineController =
           offlineController ?? PurchaseOfflineController.instance,
       _apiService = apiService ?? PurchaseApiService.instance,
       _connectivity = connectivity ?? Connectivity();

  // Get the singleton instance
  static PurchaseSyncService get instance {
    _instance ??= PurchaseSyncService._();
    return _instance!;
  }

  // Current sync status
  PurchaseSyncServiceStatus get status => _status;

  // Last successful sync time
  DateTime? get lastSyncTime => _lastSyncTime;

  // Last error message
  String? get lastError => _lastError;

  // Check if currently syncing
  bool get isSyncing => _status == PurchaseSyncServiceStatus.syncing;

  // Initialize the sync service
  void initialize({bool runInitialSync = true}) {
    if (_initialized) return;
    _initialized = true;
    debugPrint('[PurchaseSync] Initializing...');

    // Listen for connectivity changes with debouncing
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
        // Cancel any pending debounce timer
        _connectivityDebounceTimer?.cancel();

        // Debounce to prevent multiple syncs when connectivity changes rapidly
        _connectivityDebounceTimer = Timer(const Duration(seconds: 3), () {
          if (!_isSyncing) {
            debugPrint('[PurchaseSync] Network available - triggering sync');
            syncNow();
          }
        });
      }
    });

    // No background polling: LiveSyncService pushes right after local saves;
    // open screens pull via syncMeta/clock + LiveRefreshMixin / pull-to-refresh.

    // Initial sync
    _checkAndSync();

    // Optional kick (skipped when SyncBootstrap will forceFullSync)
    if (runInitialSync) {
      _checkAndSync();
    }

    debugPrint('[PurchaseSync] Initialized');
  }

  void resetSyncState() {
    _lastSyncTime = null;
    _lastError = null;
    _isSyncing = false;
    _status = PurchaseSyncServiceStatus.idle;
  }

  /// Restore a persisted incremental pull cursor (same shop, cold start).
  void adoptPullCursor(DateTime? cursor) {
    _lastSyncTime = cursor;
  }

  /// Drop the incremental cursor so the next pull is a full collection read.
  void invalidatePullCursor() {
    _lastSyncTime = null;
  }

  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    _periodicSyncTimer?.cancel();
    _connectivityDebounceTimer?.cancel();
    super.dispose();
  }

  // macOS often reports ConnectivityResult.other — treat any non-none as online.
  bool _isConnected(List<ConnectivityResult> results) {
    return results.any((r) => r != ConnectivityResult.none);
  }

  Future<void> _checkAndSync() async {
    final results = await _connectivity.checkConnectivity();
    if (_isConnected(results)) {
      await syncNow();
    }
  }

  // Check if device is online
  Future<bool> isOnline() async {
    final results = await _connectivity.checkConnectivity();
    return _isConnected(results);
  }

  // Perform delta sync - only sync changed records
  Future<PurchaseSyncResult> syncNow() async {
    // Prevent concurrent syncs
    if (_isSyncing) {
      debugPrint('[PurchaseSync] Already syncing, skipping...');
      return PurchaseSyncResult(
        success: false,
        errorMessage: 'Sync already in progress',
        duration: Duration.zero,
      );
    }

    // Check if user is authenticated
    if (!_apiService.isAuthenticated) {
      debugPrint('[PurchaseSync] User not authenticated, skipping sync');
      return PurchaseSyncResult(
        success: false,
        errorMessage: 'User not authenticated',
        duration: Duration.zero,
      );
    }

    _isSyncing = true;
    _status = PurchaseSyncServiceStatus.syncing;
    _lastError = null;
    notifyListeners();

    final stopwatch = Stopwatch()..start();
    final syncStartedAt = DateTime.now();
    int createdCount = 0;
    int updatedCount = 0;
    int deletedCount = 0;
    int failedCount = 0;

    try {
      debugPrint('[PurchaseSync] Starting delta sync...');

      // Get all purchases that need syncing
      final pendingPurchases = await _offlineController
          .getPurchasesNeedingSync();
      debugPrint(
        '[PurchaseSync] Found ${pendingPurchases.length} purchases to sync',
      );

      for (final purchase in pendingPurchases) {
        try {
          switch (purchase.syncStatus) {
            case PurchaseSyncStatus.newRecord:
              // Create on server
              final serverId = await _apiService.createPurchase(
                purchase.toSyncPayload(),
              );
              await _offlineController.markAsSynced(
                purchase.id,
                serverId,
                sent: purchase,
              );
              createdCount++;
              debugPrint(
                '[PurchaseSync] Created: ${purchase.productName} -> $serverId',
              );
              break;

            case PurchaseSyncStatus.updated:
              // Update on server (needs serverId)
              if (purchase.serverId != null) {
                await _apiService.updatePurchase(
                  purchase.serverId!,
                  purchase.toSyncPayload(),
                );
                await _offlineController.markAsSynced(
                  purchase.id,
                  purchase.serverId!,
                  sent: purchase,
                );
                updatedCount++;
                debugPrint('[PurchaseSync] Updated: ${purchase.productName}');
              } else {
                // No serverId, treat as new
                final serverId = await _apiService.createPurchase(
                  purchase.toSyncPayload(),
                );
                await _offlineController.markAsSynced(
                  purchase.id,
                  serverId,
                  sent: purchase,
                );
                createdCount++;
              }
              break;

            case PurchaseSyncStatus.deleted:
              // Delete from server (if it exists there)
              if (purchase.serverId != null) {
                await _apiService.deletePurchase(purchase.serverId!);
              }
              // Permanently remove from local DB
              await _offlineController.permanentlyDelete(purchase.id);
              deletedCount++;
              debugPrint('[PurchaseSync] Deleted: ${purchase.productName}');
              break;

            case PurchaseSyncStatus.synced:
              // Already synced, skip
              break;
          }
        } catch (e) {
          debugPrint(
            '[PurchaseSync] Failed to sync ${purchase.productName}: $e',
          );
          failedCount++;
        }
      }

      // Pull purchases created/edited on other devices. Previously this
      // service only pushed, so a purchase added on device A never reached
      // device B until the app was restarted.
      var downloadedCount = 0;
      var pullOk = true;
      try {
        final changed = await _apiService.getPurchasesSince(_lastSyncTime);
        if (changed.isNotEmpty) {
          await _offlineController.importFromServer(changed);
          downloadedCount = changed.length;
        }
        SyncPullGate.instance.commit('purchases');
      } catch (e) {
        pullOk = false;
        debugPrint('[PurchaseSync] Pull failed (will retry): $e');
      }

      stopwatch.stop();
      // Only advance the cursor when the pull succeeded.
      if (pullOk) _lastSyncTime = syncStartedAt;
      _status = PurchaseSyncServiceStatus.success;
      notifyListeners();

      if (createdCount > 0 || updatedCount > 0 || deletedCount > 0) {
        SyncSignalService.instance.bump(dirtyEntities: const {'purchases'});
      }

      // Notify dashboard to refresh if any data was synced
      if (createdCount > 0 ||
          updatedCount > 0 ||
          deletedCount > 0 ||
          downloadedCount > 0) {
        DashboardRefreshService.instance.notifyDataChanged(
          DataChangeType.purchase,
        );
      }

      final result = PurchaseSyncResult(
        success: true,
        createdCount: createdCount,
        updatedCount: updatedCount,
        deletedCount: deletedCount,
        downloadedCount: downloadedCount,
        failedCount: failedCount,
        duration: stopwatch.elapsed,
      );

      debugPrint('[PurchaseSync] $result');
      return result;
    } catch (e) {
      stopwatch.stop();
      _lastError = e.toString();
      _status = PurchaseSyncServiceStatus.failed;
      notifyListeners();

      debugPrint('[PurchaseSync] Sync failed: $e');
      return PurchaseSyncResult(
        success: false,
        errorMessage: e.toString(),
        failedCount: failedCount,
        duration: stopwatch.elapsed,
      );
    } finally {
      _isSyncing = false;
    }
  }

  // Force a full sync (re-download all from server)
  Future<PurchaseSyncResult> forceFullSync() async {
    // First upload any local changes. Without a cursor (first sync after
    // sign-in) this also downloads every purchase, so that is not repeated.
    final hadCursor = SyncQueryHelper.effectiveSince(_lastSyncTime) != null;
    final synced = await syncNow();
    if (!hadCursor && synced.success && synced.downloadedCount > 0) {
      return synced;
    }

    // Then download all from server
    final serverPurchases = await _apiService.getPurchases();
    await _offlineController.importFromServer(serverPurchases);

    // Notify dashboard to refresh after full sync
    if (serverPurchases.isNotEmpty) {
      DashboardRefreshService.instance.notifyDataChanged(
        DataChangeType.purchase,
      );
    }

    return PurchaseSyncResult(
      success: true,
      downloadedCount: serverPurchases.length,
      duration: Duration.zero,
    );
  }

  // Get count of pending syncs
  Future<int> getPendingSyncCount() async {
    return await _offlineController.getUnsyncedCount();
  }
}
