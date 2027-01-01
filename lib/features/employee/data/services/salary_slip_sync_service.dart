import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import 'package:c_billing/core/access/access_control_service.dart';
import 'package:c_billing/core/access/tenant_context.dart';
import 'package:c_billing/core/database/local_import.dart';
import 'package:c_billing/core/services/sync_cost_gate.dart';
import 'package:c_billing/core/services/sync_cost_policy.dart';
import 'package:c_billing/core/services/sync_query_helper.dart';
import 'package:c_billing/core/services/sync_pull_gate.dart';
import 'package:c_billing/core/services/sync_signal_service.dart';

import '../../offline/controllers/salary_slip_offline_controller.dart';
import '../../offline/entities/salary_slip_entity.dart';

enum SalarySlipSyncServiceStatus { idle, syncing, success, failed }

/// Delta sync for salary_slips. Owner-only (Firestore rules). LiveSync-driven.
class SalarySlipSyncService extends ChangeNotifier {
  static SalarySlipSyncService? _instance;

  final SalarySlipOfflineController _offlineController;
  final FirebaseFirestore _firestore;
  final Connectivity _connectivity;

  SalarySlipSyncServiceStatus _status = SalarySlipSyncServiceStatus.idle;
  DateTime? _lastSyncTime;
  String? _lastError;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _isSyncing = false;
  bool _initialized = false;

  SalarySlipSyncService._({
    SalarySlipOfflineController? offlineController,
    FirebaseFirestore? firestore,
    Connectivity? connectivity,
  })  : _offlineController =
            offlineController ?? SalarySlipOfflineController.instance,
        _firestore = firestore ?? FirebaseFirestore.instance,
        _connectivity = connectivity ?? Connectivity();

  static SalarySlipSyncService get instance {
    _instance ??= SalarySlipSyncService._();
    return _instance!;
  }

  SalarySlipSyncServiceStatus get status => _status;
  DateTime? get lastSyncTime => _lastSyncTime;
  String? get lastError => _lastError;
  bool get isSyncing => _status == SalarySlipSyncServiceStatus.syncing;

  String? get _userId => TenantContext.dataOwnerIdOrNull;

  CollectionReference<Map<String, dynamic>> get _collection {
    if (_userId == null) {
      throw Exception('User not authenticated');
    }
    return _firestore
        .collection('users')
        .doc(_userId)
        .collection('salary_slips');
  }

  void initialize({bool runInitialSync = true}) {
    if (_initialized) return;
    _initialized = true;

    _connectivitySubscription?.cancel();
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen((
      results,
    ) {
      if (_isConnected(results)) {
        if (!SyncCostPolicy.allowPerServiceConnectivitySync(
          liveSyncOwnsReconnect: SyncCostGate.liveSyncOwnsReconnect,
        )) {
          return;
        }
        syncNow();
      }
    });

    if (runInitialSync) {
      syncNow();
    }
  }

  void resetSyncState() {
    _lastSyncTime = null;
    _lastError = null;
    _isSyncing = false;
    _status = SalarySlipSyncServiceStatus.idle;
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

  Future<void> syncNow() async {
    if (_isSyncing) return;
    // Firestore rules allow only the shop owner; skip for staff sessions.
    if (!AccessControlService.instance.isOwner) return;

    final connectivityResult = await _connectivity.checkConnectivity();
    if (!_isConnected(connectivityResult)) return;
    if (_userId == null) return;

    _isSyncing = true;
    _status = SalarySlipSyncServiceStatus.syncing;
    notifyListeners();

    var created = 0;
    var updated = 0;
    var deleted = 0;

    try {
      final pending = await _offlineController.getPendingSync();
      for (final slip in pending) {
        try {
          switch (slip.syncStatus) {
            case SalarySlipSyncStatus.newRecord:
              final docRef = await _collection.add(slip.toSyncPayload());
              await _offlineController.markAsSynced(slip.id, docRef.id, sent: slip);
              created++;
              break;
            case SalarySlipSyncStatus.updated:
              if (slip.serverId != null) {
                await _collection
                    .doc(slip.serverId)
                    .update(slip.toSyncPayload());
                await _offlineController.markAsSynced(
                  slip.id,
                  slip.serverId!, sent: slip);
                updated++;
              }
              break;
            case SalarySlipSyncStatus.deleted:
              if (slip.serverId != null) {
                await _collection.doc(slip.serverId).delete();
              }
              await _offlineController.hardDelete(slip.id);
              deleted++;
              break;
            case SalarySlipSyncStatus.synced:
              break;
          }
        } catch (e) {
          debugPrint('[SalarySlipSync] push failed ${slip.id}: $e');
        }
      }

      try {
        final localCount =
            (await _offlineController.getAllSalarySlips()).length;
        final since = SyncQueryHelper.pullSince(
          localCount: localCount,
          lastSync: _lastSyncTime,
        );
        final serverDocs = await SyncQueryHelper.fetchChanged(
          _collection,
          since: since,
        );
        for (final data in serverDocs) {
          try {
            final docId = data['id'] as String?;
            if (docId == null) continue;
            final existing = await _offlineController.getByServerId(docId);
            final remote = SalarySlipEntity.fromServer(data);
            if (existing == null) {
              await _offlineController.importFromServer(remote);
            } else if (existing.syncStatus == SalarySlipSyncStatus.synced &&
                remote.updatedAt.isAfter(existing.updatedAt)) {
              await _offlineController.importFromServer(remote);
            }
          } catch (e) {
            debugPrint('[SalarySlipSync] skip bad doc ${data['id']}: $e');
          }
        }
        SyncPullGate.instance.commit('salary_slips');
      } catch (e) {
        debugPrint('[SalarySlipSync] download error: $e');
      }

      _lastSyncTime = DateTime.now();
      _lastError = null;
      _status = SalarySlipSyncServiceStatus.success;

      // Only own changes: signalling a download made two devices wake each
      // other again and again.
      if (created > 0 || updated > 0 || deleted > 0) {
        SyncSignalService.instance.bump(dirtyEntities: const {'salary_slips'});
      }
      notifyListeners();
    } catch (e) {
      _lastError = e.toString();
      _status = SalarySlipSyncServiceStatus.failed;
      notifyListeners();
    } finally {
      _isSyncing = false;
    }
  }

  Future<void> forceFullSync() async {
    if (!AccessControlService.instance.isOwner) return;
    if (_userId == null) {
      throw StateError('Salary slip sync: no user id');
    }
    final serverDocs = await SyncQueryHelper.fetchChanged(_collection);
    await LocalImport.rows(serverDocs, (data, _) async {
      await _offlineController.importFromServer(
        SalarySlipEntity.fromServer(data),
      );
    });
    _lastSyncTime = DateTime.now();
    SyncPullGate.instance.commit('salary_slips');
  }
}
