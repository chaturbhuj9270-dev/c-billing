import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/services/sync_cost_gate.dart';
import '../../../../core/services/sync_cost_policy.dart';
import '../../../../core/services/sync_query_helper.dart';
import '../../../../core/services/sync_pull_gate.dart';
import '../../../../core/services/sync_signal_service.dart';
import '../../offline/controllers/supplier_offline_controller.dart';
import 'supplier_api_service.dart';

// Sync status for tracking sync state
enum SupplierSyncServiceStatus { idle, syncing, success, failed }

// Result of a sync operation
class SupplierSyncResult {
  final bool success;
  final int createdCount;
  final int updatedCount;
  final int deletedCount;
  final int downloadedCount;
  final int failedCount;
  final String? errorMessage;
  final Duration duration;

  SupplierSyncResult({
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

// Service for background synchronization of Supplier data Implements delta sync - only syncs NEW, UPDATED, or DELETED suppliers
class SupplierSyncService extends ChangeNotifier {
  static SupplierSyncService? _instance;

  final SupplierOfflineController _offlineController;
  final SupplierApiService _apiService;
  final Connectivity _connectivity;

  SupplierSyncServiceStatus _status = SupplierSyncServiceStatus.idle;
  DateTime? _lastSyncTime;
  String? _lastError;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  Timer? _periodicSyncTimer;

  // Mutex to prevent concurrent sync operations
  bool _isSyncing = false;
  bool _initialized = false;

  SupplierSyncService._({
    SupplierOfflineController? offlineController,
    SupplierApiService? apiService,
    Connectivity? connectivity,
  }) : _offlineController =
           offlineController ?? SupplierOfflineController.instance,
       _apiService = apiService ?? SupplierApiService.instance,
       _connectivity = connectivity ?? Connectivity();

  // Get the singleton instance
  static SupplierSyncService get instance {
    _instance ??= SupplierSyncService._();
    return _instance!;
  }

  // Current sync status
  SupplierSyncServiceStatus get status => _status;

  // Last successful sync time
  DateTime? get lastSyncTime => _lastSyncTime;

  // Last error message
  String? get lastError => _lastError;

  // Check if currently syncing
  bool get isSyncing => _status == SupplierSyncServiceStatus.syncing;

  // Initialize the sync service
  void initialize({bool runInitialSync = true}) {
    if (_initialized) return;
    _initialized = true;
    debugPrint('[SupplierSync] Initializing...');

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
        debugPrint('[SupplierSync] Network available - triggering sync');
        Future.delayed(const Duration(seconds: 2), () => syncNow());
      }
    });

    // No background polling: LiveSyncService pushes right after local saves;
    // open screens pull via syncMeta/clock + LiveRefreshMixin / pull-to-refresh.

    // Initial sync (skipped when SyncBootstrap will forceFullSync)
    if (runInitialSync) {
      _initialSync();
    }

    debugPrint('[SupplierSync] Initialized');
  }

  void resetSyncState() {
    _lastSyncTime = null;
    _lastError = null;
    _isSyncing = false;
    _status = SupplierSyncServiceStatus.idle;
  }

  /// Restore a persisted incremental pull cursor (same shop, cold start).
  void adoptPullCursor(DateTime? cursor) {
    _lastSyncTime = cursor;
  }

  /// Drop the incremental cursor so the next pull is a full collection read.
  void invalidatePullCursor() {
    _lastSyncTime = null;
  }

  // Perform initial sync - download all suppliers if local database is empty
  Future<void> _initialSync() async {
    // Add a small delay to ensure authentication is fully ready
    await Future.delayed(const Duration(milliseconds: 500));

    try {
      final localCount = await _offlineController.getTotalCount();
      debugPrint(
        '[SupplierSync] Initial sync check: $localCount local suppliers',
      );

      // Always try to sync, even if there's local data (to upload any pending)
      final results = await _connectivity.checkConnectivity();
      final isConnected = _isConnected(results);
      final isAuth = _apiService.isAuthenticated;

      debugPrint(
        '[SupplierSync] Connected: $isConnected, Authenticated: $isAuth',
      );

      if (!isConnected || !isAuth) {
        debugPrint(
          '[SupplierSync] Not connected or not authenticated, will retry in 3 seconds',
        );
        // Retry after 3 seconds
        Future.delayed(const Duration(seconds: 3), () => _initialSync());
        return;
      }

      if (localCount == 0) {
        debugPrint(
          '[SupplierSync] No local suppliers, downloading all from server...',
        );
        await _downloadAllFromServer();
      } else {
        // Even with local data, sync to upload any pending changes
        debugPrint('[SupplierSync] Syncing pending local changes...');
        await syncNow();
      }
    } catch (e) {
      debugPrint('[SupplierSync] Initial sync failed: $e');
      // Retry after 5 seconds on error
      Future.delayed(const Duration(seconds: 5), () => _initialSync());
    }
  }

  // Download all suppliers from server to local
  Future<void> _downloadAllFromServer() async {
    try {
      final serverSuppliers = await _apiService.getSuppliers();
      debugPrint(
        '[SupplierSync] Downloaded ${serverSuppliers.length} suppliers from server',
      );
      await _offlineController.importFromServer(serverSuppliers);
    } catch (e) {
      debugPrint('[SupplierSync] Failed to download suppliers: $e');
    }
  }

  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    _periodicSyncTimer?.cancel();
    super.dispose();
  }

  bool _isConnected(List<ConnectivityResult> results) {
    return results.any((r) => r != ConnectivityResult.none);
  }

  // Check if device is online
  Future<bool> isOnline() async {
    final results = await _connectivity.checkConnectivity();
    return _isConnected(results);
  }

  // Perform delta sync now
  Future<SupplierSyncResult> syncNow() async {
    // Prevent concurrent sync operations
    if (_isSyncing) {
      debugPrint('[SupplierSync] Sync already in progress, skipping');
      return SupplierSyncResult(
        success: false,
        errorMessage: 'Sync already in progress',
        duration: Duration.zero,
      );
    }

    // Check if user is authenticated
    final isAuth = _apiService.isAuthenticated;
    debugPrint('[SupplierSync] Auth check - isAuthenticated: $isAuth');
    if (!isAuth) {
      debugPrint('[SupplierSync] User not authenticated, skipping sync');
      return SupplierSyncResult(
        success: false,
        errorMessage: 'User not authenticated',
        duration: Duration.zero,
      );
    }

    // Check connectivity
    if (!await isOnline()) {
      debugPrint('[SupplierSync] No network, skipping sync');
      return SupplierSyncResult(
        success: false,
        errorMessage: 'No network connection',
        duration: Duration.zero,
      );
    }

    _isSyncing = true;
    _status = SupplierSyncServiceStatus.syncing;
    notifyListeners();

    final stopwatch = Stopwatch()..start();
    int created = 0;
    int updated = 0;
    int deleted = 0;
    int downloaded = 0;
    int failed = 0;

    try {
      debugPrint('[SupplierSync] Starting delta sync...');

      // 1. Push local NEW records to server
      final newSuppliers = await _offlineController.getNewSuppliers();
      for (final supplier in newSuppliers) {
        try {
          final serverResponse = await _apiService.createSupplier(
            supplier.toSyncPayload(),
          );
          await _offlineController.updateWithServerResponse(
            supplier.id,
            serverResponse,
            sent: supplier,
          );
          created++;
          debugPrint('[SupplierSync] Created: ${supplier.fullName}');
        } catch (e) {
          debugPrint(
            '[SupplierSync] Failed to create ${supplier.fullName}: $e',
          );
          failed++;
        }
      }

      // 2. Push local UPDATED records to server
      final updatedSuppliers = await _offlineController.getUpdatedSuppliers();
      for (final supplier in updatedSuppliers) {
        if (supplier.serverId == null) {
          debugPrint(
            '[SupplierSync] Skipping update - no server ID: ${supplier.fullName}',
          );
          continue;
        }
        try {
          await _apiService.updateSupplier(
            supplier.serverId!,
            supplier.toSyncPayload(),
          );
          await _offlineController.markAsSynced(supplier.id, sent: supplier);
          updated++;
          debugPrint('[SupplierSync] Updated: ${supplier.fullName}');
        } catch (e) {
          debugPrint(
            '[SupplierSync] Failed to update ${supplier.fullName}: $e',
          );
          failed++;
        }
      }

      // 3. Delete server records for locally DELETED items
      final deletedSuppliers = await _offlineController.getDeletedSuppliers();
      for (final supplier in deletedSuppliers) {
        if (supplier.serverId == null) {
          // Never synced, just remove locally
          await _offlineController.permanentlyDelete(supplier.id);
          deleted++;
          continue;
        }
        try {
          await _apiService.deleteSupplier(supplier.serverId!);
          await _offlineController.permanentlyDelete(supplier.id);
          deleted++;
          debugPrint('[SupplierSync] Deleted: ${supplier.fullName}');
        } catch (e) {
          debugPrint(
            '[SupplierSync] Failed to delete ${supplier.fullName}: $e',
          );
          failed++;
        }
      }

      // 4. Pull server changes (download new/updated from server)
      var pullSucceeded = false;
      try {
        final localCount = await _offlineController.getTotalCount();
        final since = SyncQueryHelper.pullSince(
          localCount: localCount,
          lastSync: _lastSyncTime,
        );
        if (localCount == 0 && _lastSyncTime != null) {
          debugPrint(
            '[SupplierSync] Local suppliers empty — forcing full pull '
            '(discarded cursor=$_lastSyncTime)',
          );
        }
        final serverSuppliers = await _apiService.getSuppliers(
          updatedSince: since,
        );
        downloaded = await _offlineController.importFromServer(serverSuppliers);
        pullSucceeded = true;
        SyncPullGate.instance.commit('suppliers');
        debugPrint(
          '[SupplierSync] Downloaded $downloaded suppliers from server '
          '(since=$since)',
        );
      } catch (e) {
        debugPrint('[SupplierSync] Failed to pull server changes: $e');
      }

      stopwatch.stop();
      // Do not advance the cursor when the pull failed — that permanently
      // skips docs written while the pull was broken.
      if (pullSucceeded) {
        _lastSyncTime = DateTime.now();
      }
      _status = SupplierSyncServiceStatus.success;

      if (created > 0 || updated > 0 || deleted > 0) {
        SyncSignalService.instance.bump(dirtyEntities: const {'suppliers'});
      }
      _lastError = null;

      final result = SupplierSyncResult(
        success: true,
        createdCount: created,
        updatedCount: updated,
        deletedCount: deleted,
        downloadedCount: downloaded,
        failedCount: failed,
        duration: stopwatch.elapsed,
      );

      debugPrint('[SupplierSync] $result');

      // If there were failures, retry after a short delay. LiveSync has its own
      // retry with a growing delay; a second one every 10 s only cost reads.
      if (failed > 0 && !SyncCostGate.liveSyncOwnsReconnect) {
        debugPrint('[SupplierSync] $failed items failed, scheduling retry...');
        Future.delayed(const Duration(seconds: 10), () => syncNow());
      }

      notifyListeners();
      return result;
    } catch (e) {
      stopwatch.stop();
      _status = SupplierSyncServiceStatus.failed;
      _lastError = e.toString();

      final result = SupplierSyncResult(
        success: false,
        createdCount: created,
        updatedCount: updated,
        deletedCount: deleted,
        downloadedCount: downloaded,
        failedCount: failed,
        errorMessage: e.toString(),
        duration: stopwatch.elapsed,
      );

      debugPrint('[SupplierSync] Sync failed: $e');
      notifyListeners();
      return result;
    } finally {
      _isSyncing = false;
    }
  }

  // Force full sync (ignore last sync time)
  Future<SupplierSyncResult> forceFullSync() async {
    for (var i = 0; i < 25 && _isSyncing; i++) {
      await Future.delayed(const Duration(milliseconds: 200));
    }
    if (_isSyncing) {
      return SupplierSyncResult(
        success: false,
        errorMessage: 'Sync already in progress',
        duration: Duration.zero,
      );
    }
    _lastSyncTime = null;
    return await syncNow();
  }

  // Get pending sync count
  Future<int> getPendingSyncCount() async {
    return await _offlineController.getUnsyncedCount();
  }
}
