import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/services/dashboard_refresh_service.dart';
import '../../../../core/services/sync_query_helper.dart';
import '../../../../core/services/sync_cost_gate.dart';
import '../../../../core/services/sync_cost_policy.dart';
import '../../../../core/services/sync_pull_gate.dart';
import '../../../../core/services/sync_signal_service.dart';
import '../../offline/controllers/purchase_batch_offline_controller.dart';
import '../../offline/entities/purchase_batch_entity.dart';
import 'purchase_batch_api_service.dart';
import 'purchase_sync_service.dart';

// Sync status for tracking sync state
enum PurchaseBatchSyncServiceStatus { idle, syncing, success, failed }

// Result of a sync operation
class PurchaseBatchSyncResult {
  final bool success;
  final int createdCount;
  final int updatedCount;
  final int deletedCount;
  final int downloadedCount;
  final int failedCount;
  final String? errorMessage;
  final Duration duration;

  PurchaseBatchSyncResult({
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

// Service for background synchronization of Purchase Batch data Implements delta sync - only syncs NEW, UPDATED, or DELETED batches
class PurchaseBatchSyncService extends ChangeNotifier {
  static PurchaseBatchSyncService? _instance;

  final PurchaseBatchOfflineController _offlineController;
  final PurchaseBatchApiService _apiService;
  final Connectivity _connectivity;

  PurchaseBatchSyncServiceStatus _status = PurchaseBatchSyncServiceStatus.idle;
  bool _initialized = false;
  DateTime? _lastSyncTime;
  String? _lastError;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  Timer? _periodicSyncTimer;
  Timer? _connectivityDebounceTimer;

  // Mutex to prevent concurrent sync operations
  bool _isSyncing = false;

  // Mutex to prevent concurrent full sync operations
  Future<PurchaseBatchSyncResult>? _fullSync;

  PurchaseBatchSyncService._({
    PurchaseBatchOfflineController? offlineController,
    PurchaseBatchApiService? apiService,
    Connectivity? connectivity,
  }) : _offlineController =
           offlineController ?? PurchaseBatchOfflineController.instance,
       _apiService = apiService ?? PurchaseBatchApiService.instance,
       _connectivity = connectivity ?? Connectivity();

  // Get the singleton instance
  static PurchaseBatchSyncService get instance {
    _instance ??= PurchaseBatchSyncService._();
    return _instance!;
  }

  // Current sync status
  PurchaseBatchSyncServiceStatus get status => _status;

  // Last successful sync time
  DateTime? get lastSyncTime => _lastSyncTime;

  // Last error message
  String? get lastError => _lastError;

  // Check if currently syncing
  bool get isSyncing => _status == PurchaseBatchSyncServiceStatus.syncing;

  // Initialize the sync service
  void initialize({bool runInitialSync = true}) {
    if (_initialized) return;
    _initialized = true;
    debugPrint('[PurchaseBatchSync] Initializing...');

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
            debugPrint(
              '[PurchaseBatchSync] Network available - triggering sync',
            );
            syncNow();
          }
        });
      }
    });

    // No background polling: LiveSyncService pushes right after local saves;
    // open screens pull via syncMeta/clock + LiveRefreshMixin / pull-to-refresh.

    // Initial sync (skipped when SyncBootstrap will forceFullSync)
    if (runInitialSync) {
      _initialSync();
    }

    debugPrint('[PurchaseBatchSync] Initialized');
  }

  void resetSyncState() {
    _lastSyncTime = null;
    _lastError = null;
    _isSyncing = false;
    _fullSync = null;
    _status = PurchaseBatchSyncServiceStatus.idle;
  }

  /// Restore a persisted incremental pull cursor (same shop, cold start).
  void adoptPullCursor(DateTime? cursor) {
    _lastSyncTime = cursor;
  }

  /// Drop the incremental cursor so the next pull is a full collection read.
  void invalidatePullCursor() {
    _lastSyncTime = null;
  }

  // Perform initial sync - download all batches if local database is empty
  Future<void> _initialSync() async {
    try {
      var localBatches = await _offlineController.getAllBatches(
        includeConsumed: true,
      );
      debugPrint(
        '[PurchaseBatchSync] Initial sync check: ${localBatches.length} local batches',
      );

      // First, deduplicate any existing local data
      if (localBatches.length > 1) {
        final removedDupes = await _offlineController.deduplicateBatches();
        if (removedDupes > 0) {
          debugPrint(
            '[PurchaseBatchSync] Initial dedup removed $removedDupes duplicates',
          );
        }
      }

      // Sync any pending local changes
      await syncNow();

      // Then check if we need to download from server
      if (localBatches.isEmpty) {
        debugPrint(
          '[PurchaseBatchSync] No local batches, downloading from server...',
        );
        final results = await _connectivity.checkConnectivity();
        if (_isConnected(results) && _apiService.isAuthenticated) {
          await forceFullSync();
        }

        localBatches = await _offlineController.getAllBatches(
          includeConsumed: true,
        );

        if (localBatches.isEmpty) {
          debugPrint(
            '[PurchaseBatchSync] Still empty, migrating legacy purchases...',
          );
          await PurchaseSyncService.instance.forceFullSync();
          await _offlineController.ensurePurchaseHistoryAvailable();
        }
      }
    } catch (e) {
      debugPrint('[PurchaseBatchSync] Initial sync failed: $e');
    }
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

  // Check if device is online
  Future<bool> isOnline() async {
    final results = await _connectivity.checkConnectivity();
    return _isConnected(results);
  }

  // Perform delta sync - only sync changed records
  Future<PurchaseBatchSyncResult> syncNow() async {
    // Prevent concurrent syncs
    if (_isSyncing) {
      debugPrint('[PurchaseBatchSync] Already syncing, skipping...');
      return PurchaseBatchSyncResult(
        success: false,
        errorMessage: 'Sync already in progress',
        duration: Duration.zero,
      );
    }

    // Check if user is authenticated
    if (!_apiService.isAuthenticated) {
      debugPrint('[PurchaseBatchSync] User not authenticated, skipping sync');
      return PurchaseBatchSyncResult(
        success: false,
        errorMessage: 'User not authenticated',
        duration: Duration.zero,
      );
    }

    _isSyncing = true;
    _status = PurchaseBatchSyncServiceStatus.syncing;
    _lastError = null;
    notifyListeners();

    final stopwatch = Stopwatch()..start();
    final syncStartedAt = DateTime.now();
    int createdCount = 0;
    int updatedCount = 0;
    int deletedCount = 0;
    int failedCount = 0;

    try {
      debugPrint('[PurchaseBatchSync] Starting delta sync...');

      // Get all batches that need syncing
      final pendingBatches = await _offlineController.getBatchesNeedingSync();
      debugPrint(
        '[PurchaseBatchSync] Found ${pendingBatches.length} batches to sync',
      );

      for (final batch in pendingBatches) {
        try {
          switch (batch.syncStatus) {
            case BatchSyncStatus.newRecord:
              // Create on server
              final serverId = await _apiService.createBatch(
                batch.toSyncPayload(),
              );
              await _offlineController.markAsSynced(
                batch.id,
                serverId,
                sent: batch,
              );
              createdCount++;
              debugPrint(
                '[PurchaseBatchSync] Created: ${batch.productName} -> $serverId',
              );
              break;

            case BatchSyncStatus.updated:
              // Update on server (needs serverId)
              if (batch.serverId != null) {
                await _apiService.updateBatch(
                  batch.serverId!,
                  batch.toSyncPayload(),
                );
                await _offlineController.markAsSynced(
                  batch.id,
                  batch.serverId!,
                  sent: batch,
                );
                updatedCount++;
                debugPrint('[PurchaseBatchSync] Updated: ${batch.productName}');
              } else {
                // No serverId, treat as new
                final serverId = await _apiService.createBatch(
                  batch.toSyncPayload(),
                );
                await _offlineController.markAsSynced(
                  batch.id,
                  serverId,
                  sent: batch,
                );
                createdCount++;
              }
              break;

            case BatchSyncStatus.deleted:
              // Delete from server (if it exists there)
              if (batch.serverId != null) {
                await _apiService.deleteBatch(batch.serverId!);
              }
              // Permanently remove from local DB
              await _offlineController.permanentlyDelete(batch.id);
              deletedCount++;
              debugPrint('[PurchaseBatchSync] Deleted: ${batch.productName}');
              break;

            case BatchSyncStatus.synced:
              // Already synced, skip
              break;
          }
        } catch (e) {
          debugPrint(
            '[PurchaseBatchSync] Failed to sync ${batch.productName}: $e',
          );
          failedCount++;
        }
      }

      // Pull batches changed on other devices (FIFO stock lives here).
      // Previously only pushed, so other devices saw stale stock until restart.
      var downloadedCount = 0;
      var pullOk = true;
      try {
        final changed = await _apiService.getBatchesSince(_lastSyncTime);
        if (changed.isNotEmpty) {
          await _offlineController.importFromServer(changed);
          downloadedCount = changed.length;
        }
        SyncPullGate.instance.commit('purchaseBatches');
      } catch (e) {
        pullOk = false;
        debugPrint('[PurchaseBatchSync] Pull failed (will retry): $e');
      }

      stopwatch.stop();
      // Only advance the cursor when the pull succeeded.
      if (pullOk) _lastSyncTime = syncStartedAt;
      _status = PurchaseBatchSyncServiceStatus.success;
      notifyListeners();

      if (createdCount > 0 || updatedCount > 0 || deletedCount > 0) {
        SyncSignalService.instance.bump(
          dirtyEntities: const {'purchaseBatches'},
        );
      }

      // Notify dashboard to refresh if any data was synced (affects low stock calculation)
      if (createdCount > 0 ||
          updatedCount > 0 ||
          deletedCount > 0 ||
          downloadedCount > 0) {
        DashboardRefreshService.instance.notifyDataChanged(
          DataChangeType.purchase,
        );
      }

      final result = PurchaseBatchSyncResult(
        success: true,
        createdCount: createdCount,
        updatedCount: updatedCount,
        deletedCount: deletedCount,
        downloadedCount: downloadedCount,
        failedCount: failedCount,
        duration: stopwatch.elapsed,
      );

      debugPrint('[PurchaseBatchSync] $result');
      return result;
    } catch (e) {
      stopwatch.stop();
      _lastError = e.toString();
      _status = PurchaseBatchSyncServiceStatus.failed;
      notifyListeners();

      debugPrint('[PurchaseBatchSync] Sync failed: $e');
      return PurchaseBatchSyncResult(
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
  // Callers during a running full sync share it.
  Future<PurchaseBatchSyncResult> forceFullSync() async {
    final sync = _fullSync ??= _runFullSync();
    try {
      return await sync;
    } finally {
      // Not when another account signed in meanwhile and started its own.
      if (identical(_fullSync, sync)) _fullSync = null;
    }
  }

  Future<PurchaseBatchSyncResult> _runFullSync() async {
    if (!_apiService.isAuthenticated) {
      return PurchaseBatchSyncResult(
        success: false,
        errorMessage: 'User not authenticated',
        duration: Duration.zero,
      );
    }

    try {
      // Upload local changes. Without a cursor (first sync after sign-in) this
      // also downloads every batch, so stock must not be downloaded again.
      final hadCursor = SyncQueryHelper.effectiveSince(_lastSyncTime) != null;
      final synced = await syncNow();
      var downloaded = synced.downloadedCount;
      if (hadCursor || !synced.success || downloaded == 0) {
        final serverBatches = await _apiService.getBatches();
        await _offlineController.importFromServer(serverBatches);
        downloaded = serverBatches.length;
      }

      // Run deduplication to clean up any existing duplicates
      final removedDupes = await _offlineController.deduplicateBatches();
      if (removedDupes > 0) {
        debugPrint(
          '[PurchaseBatchSync] Removed $removedDupes duplicates during full sync',
        );
      }

      // Notify dashboard to refresh after full sync (affects low stock calculation)
      if (downloaded > 0) {
        DashboardRefreshService.instance.notifyDataChanged(
          DataChangeType.purchase,
        );
      }

      return PurchaseBatchSyncResult(
        success: true,
        downloadedCount: downloaded,
        duration: Duration.zero,
      );
    } catch (e) {
      debugPrint('[PurchaseBatchSync] Full sync failed: $e');
      return PurchaseBatchSyncResult(
        success: false,
        errorMessage: e.toString(),
        duration: Duration.zero,
      );
    }
  }

  // Get count of pending syncs
  Future<int> getPendingSyncCount() async {
    final pending = await _offlineController.getBatchesNeedingSync();
    return pending.length;
  }

  // Trigger immediate sync (for manual refresh)
  Future<void> triggerSync() async {
    if (!_isSyncing) {
      await syncNow();
    }
  }
}
