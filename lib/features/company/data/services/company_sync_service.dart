import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/services/sync_query_helper.dart';
import '../../../../core/services/sync_cost_gate.dart';
import '../../../../core/services/sync_cost_policy.dart';
import '../../../../core/services/sync_pull_gate.dart';
import '../../../../core/services/sync_signal_service.dart';
import '../../offline/controllers/company_offline_controller.dart';
import '../../offline/entities/company_entity.dart';
import 'company_api_service.dart';

// Sync status for tracking sync state
enum CompanySyncServiceStatus { idle, syncing, success, failed }

// Result of a sync operation
class CompanySyncResult {
  final bool success;
  final int createdCount;
  final int updatedCount;
  final int deletedCount;
  final int downloadedCount;
  final int failedCount;
  final String? errorMessage;
  final Duration duration;

  CompanySyncResult({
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

// Service for background synchronization of Company data Implements delta sync - only syncs NEW, UPDATED, or DELETED companies
class CompanySyncService extends ChangeNotifier {
  static CompanySyncService? _instance;

  final CompanyOfflineController _offlineController;
  final CompanyApiService _apiService;
  final Connectivity _connectivity;

  CompanySyncServiceStatus _status = CompanySyncServiceStatus.idle;
  DateTime? _lastSyncTime;
  String? _lastError;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  Timer? _periodicSyncTimer;

  // Mutex to prevent concurrent sync operations
  bool _isSyncing = false;
  bool _initialized = false;

  CompanySyncService._({
    CompanyOfflineController? offlineController,
    CompanyApiService? apiService,
    Connectivity? connectivity,
  }) : _offlineController =
           offlineController ?? CompanyOfflineController.instance,
       _apiService = apiService ?? CompanyApiService.instance,
       _connectivity = connectivity ?? Connectivity();

  // Get the singleton instance
  static CompanySyncService get instance {
    _instance ??= CompanySyncService._();
    return _instance!;
  }

  // Current sync status
  CompanySyncServiceStatus get status => _status;

  // Last successful sync time
  DateTime? get lastSyncTime => _lastSyncTime;

  // Last error message
  String? get lastError => _lastError;

  // Check if currently syncing
  bool get isSyncing => _status == CompanySyncServiceStatus.syncing;

  // Initialize the sync service
  void initialize({bool runInitialSync = true}) {
    if (_initialized) return;
    _initialized = true;
    debugPrint('[CompanySync] Initializing...');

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
        debugPrint('[CompanySync] Network available - triggering sync');
        Future.delayed(const Duration(seconds: 2), () => syncNow());
      }
    });

    // No background polling: LiveSyncService pushes right after local saves;
    // open screens pull via syncMeta/clock + LiveRefreshMixin / pull-to-refresh.

    // Initial sync (skipped when SyncBootstrap will forceFullSync)
    if (runInitialSync) {
      _initialSync();
    }

    debugPrint('[CompanySync] Initialized');
  }

  void resetSyncState() {
    _lastSyncTime = null;
    _lastError = null;
    _isSyncing = false;
    _status = CompanySyncServiceStatus.idle;
  }

  /// Restore a persisted incremental pull cursor (same shop, cold start).
  void adoptPullCursor(DateTime? cursor) {
    _lastSyncTime = cursor;
  }

  /// Drop the incremental cursor so the next pull is a full collection read.
  void invalidatePullCursor() {
    _lastSyncTime = null;
  }

  // Perform initial sync - download all companies if local database is empty
  Future<void> _initialSync() async {
    // Add a small delay to ensure authentication is fully ready
    await Future.delayed(const Duration(milliseconds: 500));

    try {
      final localCount = await _offlineController.getTotalCount();
      debugPrint(
        '[CompanySync] Initial sync check: $localCount local companies',
      );

      // Always try to sync, even if there's local data (to upload any pending)
      final results = await _connectivity.checkConnectivity();
      final isConnected = _isConnected(results);
      final isAuth = _apiService.isAuthenticated;

      debugPrint(
        '[CompanySync] Connected: $isConnected, Authenticated: $isAuth',
      );

      if (!isConnected || !isAuth) {
        debugPrint(
          '[CompanySync] Not connected or not authenticated, will retry in 3 seconds',
        );
        // Retry after 3 seconds
        Future.delayed(const Duration(seconds: 3), () => _initialSync());
        return;
      }

      if (localCount == 0) {
        debugPrint(
          '[CompanySync] No local companies, downloading all from server...',
        );
        await forceFullSync();
      } else {
        // Even with local data, sync to upload any pending changes
        debugPrint('[CompanySync] Syncing pending local changes...');
        await syncNow();
      }
    } catch (e) {
      debugPrint('[CompanySync] Initial sync failed: $e');
      // Retry after 5 seconds on error
      Future.delayed(const Duration(seconds: 5), () => _initialSync());
    }
  }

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

  // Check if device is online
  Future<bool> isOnline() async {
    final results = await _connectivity.checkConnectivity();
    return _isConnected(results);
  }

  // Perform delta sync - only sync changed records
  Future<CompanySyncResult> syncNow() async {
    // Prevent concurrent syncs
    if (_isSyncing) {
      debugPrint('[CompanySync] Already syncing, skipping...');
      return CompanySyncResult(
        success: false,
        errorMessage: 'Sync already in progress',
        duration: Duration.zero,
      );
    }

    // Check if user is authenticated
    final isAuth = _apiService.isAuthenticated;
    debugPrint('[CompanySync] Auth check - isAuthenticated: $isAuth');
    if (!isAuth) {
      debugPrint('[CompanySync] User not authenticated, skipping sync');
      return CompanySyncResult(
        success: false,
        errorMessage: 'User not authenticated',
        duration: Duration.zero,
      );
    }

    _isSyncing = true;
    _status = CompanySyncServiceStatus.syncing;
    _lastError = null;
    notifyListeners();

    final stopwatch = Stopwatch()..start();
    int createdCount = 0;
    int updatedCount = 0;
    int deletedCount = 0;
    int failedCount = 0;

    try {
      debugPrint('[CompanySync] Starting delta sync...');

      // Get all companies that need syncing
      final pendingCompanies = await _offlineController
          .getCompaniesNeedingSync();
      debugPrint(
        '[CompanySync] Found ${pendingCompanies.length} companies to sync',
      );

      for (final company in pendingCompanies) {
        try {
          switch (company.syncStatus) {
            case CompanySyncStatus.newRecord:
              // Create on server
              final serverId = await _apiService.createCompany(
                company.toSyncPayload(),
              );
              await _offlineController.markAsSynced(
                company.id,
                serverId,
                sent: company,
              );
              createdCount++;
              debugPrint(
                '[CompanySync] Created: ${company.companyName} -> $serverId',
              );
              break;

            case CompanySyncStatus.updated:
              // Update on server (needs serverId)
              if (company.serverId != null) {
                await _apiService.updateCompany(
                  company.serverId!,
                  company.toSyncPayload(),
                );
                await _offlineController.markAsSynced(
                  company.id,
                  company.serverId!,
                  sent: company,
                );
                updatedCount++;
                debugPrint('[CompanySync] Updated: ${company.companyName}');
              } else {
                // No serverId, treat as new
                final serverId = await _apiService.createCompany(
                  company.toSyncPayload(),
                );
                await _offlineController.markAsSynced(
                  company.id,
                  serverId,
                  sent: company,
                );
                createdCount++;
              }
              break;

            case CompanySyncStatus.deleted:
              // Delete from server (if it exists there)
              if (company.serverId != null) {
                await _apiService.deleteCompany(company.serverId!);
              }
              // Permanently remove from local DB
              await _offlineController.permanentlyDelete(company.id);
              deletedCount++;
              debugPrint('[CompanySync] Deleted: ${company.companyName}');
              break;

            case CompanySyncStatus.synced:
              // Already synced, skip
              break;
          }
        } catch (e) {
          debugPrint('[CompanySync] Failed to sync ${company.companyName}: $e');
          failedCount++;
        }
      }

      // Before the download: if that fails, other devices must still know.
      if (createdCount > 0 || updatedCount > 0 || deletedCount > 0) {
        SyncSignalService.instance.bump(dirtyEntities: const {'companies'});
      }

      // Step 2: Pull changes from server
      final downloadedCount = await _pullServerChanges();

      stopwatch.stop();
      _lastSyncTime = DateTime.now();
      SyncPullGate.instance.commit('companies');
      _status = CompanySyncServiceStatus.success;
      notifyListeners();

      final result = CompanySyncResult(
        success: true,
        createdCount: createdCount,
        updatedCount: updatedCount,
        deletedCount: deletedCount,
        downloadedCount: downloadedCount,
        failedCount: failedCount,
        duration: stopwatch.elapsed,
      );

      debugPrint('[CompanySync] $result');

      // If there were failures, retry after a short delay. LiveSync has its own
      // retry with a growing delay; a second one every 10 s only cost reads.
      if (failedCount > 0 && !SyncCostGate.liveSyncOwnsReconnect) {
        debugPrint(
          '[CompanySync] $failedCount items failed, scheduling retry...',
        );
        Future.delayed(const Duration(seconds: 10), () => syncNow());
      }

      return result;
    } catch (e) {
      stopwatch.stop();
      _lastError = e.toString();
      _status = CompanySyncServiceStatus.failed;
      notifyListeners();

      debugPrint('[CompanySync] Sync failed: $e');
      return CompanySyncResult(
        success: false,
        errorMessage: e.toString(),
        failedCount: failedCount,
        duration: stopwatch.elapsed,
      );
    } finally {
      _isSyncing = false;
    }
  }

  // Pull changes from server (delta via SyncQueryHelper when local has rows).
  Future<int> _pullServerChanges() async {
    try {
      final localCount = await _offlineController.getTotalCount();
      final lastSync = SyncQueryHelper.pullSince(
        localCount: localCount,
        lastSync: _lastSyncTime,
      );
      if (localCount == 0 && _lastSyncTime != null) {
        debugPrint(
          '[CompanySync] Local companies empty — forcing full pull '
          '(discarded cursor=$_lastSyncTime)',
        );
      }

      final serverCompanies = lastSync == null
          ? await _apiService.getCompanies()
          : await _apiService.getCompaniesSince(lastSync);
      debugPrint(
        '[CompanySync] Received ${serverCompanies.length} companies from server '
        '(since=$lastSync)',
      );

      if (serverCompanies.isNotEmpty) {
        await _offlineController.importFromServer(serverCompanies);
        return serverCompanies.length;
      }

      return 0;
    } catch (e) {
      debugPrint('[CompanySync] Failed to pull server changes: $e');
      rethrow;
    }
  }

  // Force a full sync (re-download all from server)
  Future<CompanySyncResult> forceFullSync() async {
    try {
      // First upload any local changes. Without a cursor (first sync after
      // sign-in) this also downloads every company, so that is not repeated.
      final hadCursor = SyncQueryHelper.effectiveSince(_lastSyncTime) != null;
      final synced = await syncNow();
      if (!hadCursor && synced.success && synced.downloadedCount > 0) {
        return synced;
      }

      // Then download all from server
      final serverCompanies = await _apiService.getCompanies();
      debugPrint(
        '[CompanySync] Downloaded ${serverCompanies.length} companies from server',
      );

      await _offlineController.importFromServer(serverCompanies);

      _lastSyncTime = DateTime.now();
      SyncPullGate.instance.commit('companies');
      notifyListeners();

      return CompanySyncResult(
        success: true,
        downloadedCount: serverCompanies.length,
        duration: Duration.zero,
      );
    } catch (e) {
      debugPrint('[CompanySync] forceFullSync failed: $e');
      return CompanySyncResult(
        success: false,
        errorMessage: e.toString(),
        duration: Duration.zero,
      );
    }
  }

  // Get count of pending syncs
  Future<int> getPendingSyncCount() async {
    return await _offlineController.getUnsyncedCount();
  }
}
