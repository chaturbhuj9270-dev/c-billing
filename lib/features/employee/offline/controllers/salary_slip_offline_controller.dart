import 'package:flutter/foundation.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/local_store.dart';
import '../../../../core/services/local_database.dart';
import '../../../../core/services/sync_sent_check.dart';
import '../entities/salary_slip_entity.dart';

/// Offline-first CRUD for salary slips. Never writes customer ledger.
class SalarySlipOfflineController extends ChangeNotifier {
  static SalarySlipOfflineController? _instance;

  final AppDatabase _db;

  SalarySlipOfflineController._(this._db);

  static SalarySlipOfflineController get instance {
    _instance ??= SalarySlipOfflineController._(LocalDatabase.instance.db);
    return _instance!;
  }

  @visibleForTesting
  static void resetInstance() {
    _instance = null;
  }

  static int _newestFirst(SalarySlipEntity a, SalarySlipEntity b) {
    final byPeriod = (b.periodYear * 100 + b.periodMonth)
        .compareTo(a.periodYear * 100 + a.periodMonth);
    return byPeriod != 0 ? byPeriod : b.createdAt.compareTo(a.createdAt);
  }

  Future<SalarySlipEntity> addSalarySlip(SalarySlipEntity slip) async {
    await _db.saveSalarySlip(slip);
    notifyListeners();
    return slip;
  }

  Future<SalarySlipEntity> importFromServer(SalarySlipEntity slip) async {
    final serverId = slip.serverId;
    if (serverId == null) {
      for (final row in await _db.loadSalarySlips()) {
        if (row.serverId == null) {
          slip.id = row.id;
          break;
        }
      }
    } else {
      final existing = await _db.loadSalarySlipByServerId(serverId);
      if (existing != null) slip.id = existing.id;
    }
    await _db.saveSalarySlip(slip);
    notifyListeners();
    return slip;
  }

  Future<List<SalarySlipEntity>> getAllSalarySlips() async {
    final slips = (await _db.loadSalarySlips())
        .where((s) => s.syncStatus != SalarySlipSyncStatus.deleted)
        .toList();
    slips.sort(_newestFirst);
    return slips;
  }

  Future<List<SalarySlipEntity>> getByEmployee(String employeeId) async {
    final slips = (await _db.loadSalarySlips())
        .where(
          (s) =>
              s.employeeId == employeeId &&
              s.syncStatus != SalarySlipSyncStatus.deleted,
        )
        .toList();
    slips.sort(_newestFirst);
    return slips;
  }

  Future<List<SalarySlipEntity>> getByPeriodRange({
    required DateTime start,
    required DateTime end,
  }) async {
    final startKey = start.year * 100 + start.month;
    final endKey = end.year * 100 + end.month;
    final slips = await _db.loadSalarySlipsInPeriod(startKey, endKey);
    slips.sort(_newestFirst);
    return slips;
  }

  Future<SalarySlipEntity?> getById(int id) async {
    return _db.loadSalarySlipById(id);
  }

  Future<SalarySlipEntity?> getByServerId(String serverId) =>
      _db.loadSalarySlipByServerId(serverId);

  Future<SalarySlipEntity?> updateSalarySlip(SalarySlipEntity updated) async {
    final existing = await getById(updated.id);
    if (existing == null) return null;

    SalarySlipSyncStatus newStatus;
    switch (existing.syncStatus) {
      case SalarySlipSyncStatus.newRecord:
        newStatus = SalarySlipSyncStatus.newRecord;
        break;
      case SalarySlipSyncStatus.synced:
      case SalarySlipSyncStatus.updated:
        newStatus = SalarySlipSyncStatus.updated;
        break;
      case SalarySlipSyncStatus.deleted:
        newStatus = SalarySlipSyncStatus.deleted;
        break;
    }

    final next = updated.copyWith(
      syncStatus: newStatus,
      updatedAt: DateTime.now(),
    )..id = existing.id;
    next.serverId = existing.serverId ?? next.serverId;
    await _db.saveSalarySlip(next);
    notifyListeners();
    return next;
  }

  Future<bool> softDelete(int id) async {
    final existing = await getById(id);
    if (existing == null) return false;
    // Always kept until the next sync, also when it was never synced: its
    // first upload may be running, and then the server copy must go too.
    final deleted = existing.copyWith(
      syncStatus: SalarySlipSyncStatus.deleted,
      updatedAt: DateTime.now(),
    )..id = existing.id;
    await _db.saveSalarySlip(deleted);
    notifyListeners();
    return true;
  }

  Future<void> hardDelete(int id) async {
    await _db.deleteSalarySlipById(id);
    notifyListeners();
  }

  /// [sent]: the record as uploaded. If it was edited meanwhile, it keeps
  /// waiting so the edit is uploaded too.
  Future<void> markAsSynced(int id, String serverId, {SalarySlipEntity? sent}) async {
    await _db.transaction(() async {
      final existing = await getById(id);
      if (existing == null) return;

      final isSame = sent == null ||
          sameContentAsSent(sent.toSyncPayload(), existing.toSyncPayload());
      final status = existing.syncStatus == SalarySlipSyncStatus.deleted
          ? SalarySlipSyncStatus.deleted
          : (isSame ? SalarySlipSyncStatus.synced : SalarySlipSyncStatus.updated);
      final synced = existing.copyWith(
        serverId: serverId,
        syncStatus: status,
        updatedAt: DateTime.now(),
      )..id = existing.id;
      await _db.saveSalarySlip(synced);
    });
  }

  Future<List<SalarySlipEntity>> getPendingSync() async {
    return (await _db.loadSalarySlips())
        .where((s) => s.syncStatus != SalarySlipSyncStatus.synced)
        .toList();
  }
}
