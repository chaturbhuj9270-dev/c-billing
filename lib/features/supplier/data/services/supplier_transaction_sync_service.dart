import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/services/dashboard_refresh_service.dart';
import '../../../../core/services/sync_cost_gate.dart';
import '../../../../core/services/sync_cost_policy.dart';
import '../../../../core/services/sync_query_helper.dart';
import '../../../../core/services/sync_pull_gate.dart';
import '../../../../core/services/sync_signal_service.dart';
import '../../offline/controllers/supplier_transaction_offline_controller.dart';
import '../../offline/entities/supplier_transaction_entity.dart';
import 'supplier_transaction_api_service.dart';

enum SupplierTxnSyncServiceStatus { idle, syncing, success, failed }

class SupplierTransactionSyncResult {
  final bool success;
  final int uploadedCount;
  final int downloadedCount;
  final int failedCount;
  final String? errorMessage;
  final Duration duration;

  SupplierTransactionSyncResult({
    required this.success,
    this.uploadedCount = 0,
    this.downloadedCount = 0,
    this.failedCount = 0,
    this.errorMessage,
    required this.duration,
  });
}

/// Bidirectional sync for supplier ledger (LiveSync-driven; no blind polling).
class SupplierTransactionSyncService extends ChangeNotifier {
  static SupplierTransactionSyncService? _instance;

  final SupplierTransactionOfflineController _offlineController;
  final SupplierTransactionApiService _apiService;
  final Connectivity _connectivity;

  SupplierTxnSyncServiceStatus _status = SupplierTxnSyncServiceStatus.idle;
  DateTime? _lastSyncTime;
  String? _lastError;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _isSyncing = false;
  bool _initialized = false;

  SupplierTransactionSyncService._({
    SupplierTransactionOfflineController? offlineController,
    SupplierTransactionApiService? apiService,
    Connectivity? connectivity,
  }) : _offlineController =
           offlineController ?? SupplierTransactionOfflineController.instance,
       _apiService = apiService ?? SupplierTransactionApiService.instance,
       _connectivity = connectivity ?? Connectivity();

  static SupplierTransactionSyncService get instance {
    _instance ??= SupplierTransactionSyncService._();
    return _instance!;
  }

  @visibleForTesting
  static void resetInstance() {
    _instance = null;
  }

  SupplierTxnSyncServiceStatus get status => _status;
  DateTime? get lastSyncTime => _lastSyncTime;
  String? get lastError => _lastError;
  bool get isSyncing => _status == SupplierTxnSyncServiceStatus.syncing;

  void initialize({bool runInitialSync = true}) {
    if (_initialized) return;
    _initialized = true;

    _connectivitySubscription?.cancel();
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen((
      result,
    ) {
      if (_isConnected(result)) {
        if (!SyncCostPolicy.allowPerServiceConnectivitySync(
          liveSyncOwnsReconnect: SyncCostGate.liveSyncOwnsReconnect,
        )) {
          return;
        }
        Future.delayed(const Duration(seconds: 3), () {
          if (!_isSyncing) syncNow();
        });
      }
    });

    if (runInitialSync) {
      _checkAndSync();
    }
  }

  void resetSyncState() {
    _lastSyncTime = null;
    _lastError = null;
    _isSyncing = false;
    _status = SupplierTxnSyncServiceStatus.idle;
  }

  void adoptPullCursor(DateTime? cursor) {
    _lastSyncTime = cursor;
  }

  void invalidatePullCursor() {
    _lastSyncTime = null;
  }

  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    super.dispose();
  }

  bool _isConnected(List<ConnectivityResult> results) {
    return results.any((r) => r != ConnectivityResult.none);
  }

  Future<void> _checkAndSync() async {
    final results = await _connectivity.checkConnectivity();
    if (_isConnected(results)) {
      await syncNow();
    }
  }

  Future<bool> isOnline() async {
    final results = await _connectivity.checkConnectivity();
    return _isConnected(results);
  }

  Future<SupplierTransactionSyncResult> syncNow() async {
    if (_isSyncing) {
      return SupplierTransactionSyncResult(
        success: false,
        errorMessage: 'Sync already in progress',
        duration: Duration.zero,
      );
    }
    if (!_apiService.isAuthenticated) {
      return SupplierTransactionSyncResult(
        success: false,
        errorMessage: 'User not authenticated',
        duration: Duration.zero,
      );
    }

    _isSyncing = true;
    final startTime = DateTime.now();
    _status = SupplierTxnSyncServiceStatus.syncing;
    _lastError = null;
    notifyListeners();

    int uploadedCount = 0;
    int downloadedCount = 0;
    int failedCount = 0;

    try {
      if (!await isOnline()) {
        throw Exception('No internet connection');
      }

      final pushResult = await _pushLocalChanges();
      uploadedCount = pushResult['uploaded'] ?? 0;
      failedCount = pushResult['failed'] ?? 0;
      // Before the download: if that fails, other devices must still know.
      if (uploadedCount > 0) {
        SyncSignalService.instance.bump(
          dirtyEntities: const {'supplier_transactions'},
        );
      }

      downloadedCount = await _pullServerChanges();

      _status = SupplierTxnSyncServiceStatus.success;
      _lastSyncTime = DateTime.now();
      SyncPullGate.instance.commit('supplier_transactions');
      _lastError = null;
      notifyListeners();
      if (uploadedCount > 0 || downloadedCount > 0) {
        DashboardRefreshService.instance.notifyDataChanged(
          DataChangeType.supplier,
        );
      }

      return SupplierTransactionSyncResult(
        success: true,
        uploadedCount: uploadedCount,
        downloadedCount: downloadedCount,
        failedCount: failedCount,
        duration: DateTime.now().difference(startTime),
      );
    } catch (e) {
      _status = SupplierTxnSyncServiceStatus.failed;
      _lastError = e.toString();
      notifyListeners();
      return SupplierTransactionSyncResult(
        success: false,
        uploadedCount: uploadedCount,
        downloadedCount: downloadedCount,
        failedCount: failedCount,
        errorMessage: e.toString(),
        duration: DateTime.now().difference(startTime),
      );
    } finally {
      _isSyncing = false;
    }
  }

  Future<Map<String, int>> _pushLocalChanges() async {
    int uploaded = 0;
    int failed = 0;
    final needingPush = await _offlineController.getTransactionsNeedingPush();

    for (final transaction in needingPush) {
      try {
        if (transaction.syncStatus == SupplierTransactionSyncStatus.deleted) {
          if (transaction.serverId != null) {
            await _apiService.deleteTransaction(transaction.serverId!);
          }
          await _offlineController.permanentlyDelete(transaction.id);
        } else if (transaction.serverId == null) {
          final payload = await _convertToServerPayload(transaction);
          if (payload == null) continue;
          final response = await _apiService.createTransaction(payload);
          await _offlineController.updateWithServerResponse(
            transaction.id,
            response,
          );
        }
        uploaded++;
      } catch (e) {
        debugPrint(
          '[SupplierTransactionSync] Failed tx ${transaction.id}: $e',
        );
        failed++;
      }
    }
    return {'uploaded': uploaded, 'failed': failed};
  }

  Future<int> _pullServerChanges() async {
    final localCount = await _offlineController.getTotalCount();
    final lastSync = SyncQueryHelper.pullSince(
      localCount: localCount,
      lastSync: _lastSyncTime,
    );
    final serverTransactions = await _apiService.getTransactions(
      updatedSince: lastSync,
    );
    if (serverTransactions.isNotEmpty) {
      await _offlineController.importFromServer(serverTransactions);
    }
    return serverTransactions.length;
  }

  Future<SupplierTransactionSyncResult> forceFullRefresh() async {
    for (var i = 0; i < 25 && _isSyncing; i++) {
      await Future.delayed(const Duration(milliseconds: 200));
    }
    if (_isSyncing) {
      return SupplierTransactionSyncResult(
        success: false,
        errorMessage: 'Sync already in progress',
        duration: Duration.zero,
      );
    }

    _isSyncing = true;
    _lastSyncTime = null;
    final startTime = DateTime.now();
    _status = SupplierTxnSyncServiceStatus.syncing;
    _lastError = null;
    notifyListeners();

    try {
      final serverTransactions = await _apiService.getTransactions();
      await _offlineController.importFromServer(serverTransactions);
      _status = SupplierTxnSyncServiceStatus.success;
      _lastSyncTime = DateTime.now();
      SyncPullGate.instance.commit('supplier_transactions');
      notifyListeners();
      if (serverTransactions.isNotEmpty) {
        DashboardRefreshService.instance.notifyDataChanged(
          DataChangeType.supplier,
        );
      }
      return SupplierTransactionSyncResult(
        success: true,
        downloadedCount: serverTransactions.length,
        duration: DateTime.now().difference(startTime),
      );
    } catch (e) {
      _status = SupplierTxnSyncServiceStatus.failed;
      _lastError = e.toString();
      notifyListeners();
      return SupplierTransactionSyncResult(
        success: false,
        errorMessage: e.toString(),
        duration: DateTime.now().difference(startTime),
      );
    } finally {
      _isSyncing = false;
    }
  }

  Future<int> getPendingSyncCount() async {
    return _offlineController.getUnsyncedCount();
  }

  Future<Map<String, dynamic>?> _convertToServerPayload(
    SupplierTransactionEntity transaction,
  ) async {
    final firebaseSupplierId = await _offlineController
        .resolveFirebaseSupplierId(transaction.supplierId);
    if (firebaseSupplierId == null || firebaseSupplierId.isEmpty) {
      return null;
    }

    String serverType;
    switch (transaction.transactionType) {
      case SupplierTransactionType.payment:
        serverType = 'PAID';
        break;
      case SupplierTransactionType.purchaseCreated:
        serverType = 'PURCHASE';
        break;
      case SupplierTransactionType.adjustment:
        serverType = 'ADJUSTED';
        break;
      case SupplierTransactionType.purchaseReturnCredit:
        serverType = 'PURCHASE_RETURN_CREDIT';
        break;
    }

    String? paymentMode;
    if (transaction.paymentMethod != null) {
      switch (transaction.paymentMethod!.toUpperCase()) {
        case 'CASH':
          paymentMode = 'CASH';
          break;
        case 'UPI':
          paymentMode = 'UPI';
          break;
        case 'BANK':
        case 'BANK TRANSFER':
        case 'ONLINE':
          paymentMode = 'BANK';
          break;
        default:
          paymentMode = transaction.paymentMethod!.toUpperCase();
      }
    }

    return {
      'supplierId': firebaseSupplierId,
      'supplierName': transaction.supplierName,
      'purchaseId': transaction.referenceId,
      'referenceId': transaction.referenceId,
      'referenceType': transaction.referenceType,
      'amount': transaction.amount,
      'transactionType': serverType,
      'paymentMode': paymentMode,
      'paymentMethod': transaction.paymentMethod,
      'balanceAfterTransaction': transaction.balanceAfter,
      'balanceAfter': transaction.balanceAfter,
      'notes': transaction.description,
      'description': transaction.description,
      'transactionDate': transaction.transactionDate.toIso8601String(),
      'createdAt': transaction.createdAt.toIso8601String(),
      'updatedAt': transaction.updatedAt.toIso8601String(),
    };
  }
}
