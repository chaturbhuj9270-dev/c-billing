import 'package:flutter/foundation.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/import_index.dart';
import '../../../../core/database/local_import.dart';
import '../../../../core/database/local_store.dart';
import '../../../../core/services/dashboard_refresh_service.dart';
import '../../../../core/services/local_database.dart';
import '../../domain/utils/supplier_ledger_math.dart';
import '../entities/supplier_entity.dart';
import '../entities/supplier_transaction_entity.dart';

/// Sole writer for supplier ledger rows and [SupplierEntity.pendingPayable].
///
/// Customer AR ledger stays on its own controller — do not reuse it here.
class SupplierTransactionOfflineController extends ChangeNotifier {
  static SupplierTransactionOfflineController? _instance;

  final AppDatabase _db;

  SupplierTransactionOfflineController._(this._db);

  static SupplierTransactionOfflineController get instance {
    _instance ??= SupplierTransactionOfflineController._(
      LocalDatabase.instance.db,
    );
    return _instance!;
  }

  @visibleForTesting
  static void resetInstance() {
    _instance = null;
  }

  /// Raise payable for one purchase invoice total.
  ///
  /// Bulk-purchase-ready: pass a single [invoiceReferenceId] (purchase id or
  /// future batch/invoice id) and the **invoice total** once — never per line.
  /// Returns null when the same reference was already posted (no double-count).
  Future<SupplierTransactionEntity?> addPurchaseTransaction({
    required String supplierId,
    required String supplierName,
    required double amount,
    required String invoiceReferenceId,
    String referenceType = 'purchase',
    String? description,
    DateTime? transactionDate,
  }) async {
    if (amount <= SupplierLedgerMath.epsilon) return null;
    final ref = invoiceReferenceId.trim();
    if (ref.isEmpty) return null;

    final now = DateTime.now();
    final existingRefs = await _purchaseReferenceIdsForSupplier(
      supplierId,
      postedAt: transactionDate ?? now,
    );
    if (!SupplierLedgerMath.shouldPostPurchase(
      existingPurchaseReferenceIds: existingRefs,
      invoiceReferenceId: ref,
    )) {
      debugPrint(
        '[SupplierLedger] Skip duplicate purchase post for $ref',
      );
      return null;
    }

    final supplier = await _getSupplierByIdOrServerId(supplierId);
    final current = supplier?.pendingPayable ?? 0.0;
    final newPending = SupplierLedgerMath.afterPurchase(current, amount);

    final transaction = SupplierTransactionEntity.purchase(
      supplierId: supplierId,
      supplierName: supplierName,
      amount: amount,
      balanceAfter: newPending,
      invoiceReferenceId: ref,
      referenceType: referenceType,
      description: description,
      transactionDate: transactionDate ?? now,
    );

    await _db.transaction(() async {
      await _db.saveSupplierTransaction(transaction);
      if (supplier != null) {
        await _applyPending(supplier, newPending);
      }
    });

    debugPrint(
      '[SupplierLedger] Purchase +$amount → payable $newPending ($ref)',
    );
    notifyListeners();
    DashboardRefreshService.instance.notifyDataChanged(DataChangeType.supplier);
    return transaction;
  }

  /// Record a payment to the supplier (Cash / UPI / Bank). Partial or full.
  Future<SupplierTransactionEntity> addPaymentTransaction({
    required String supplierId,
    required String supplierName,
    required double amount,
    String? description,
    String? paymentMethod,
    DateTime? transactionDate,
  }) async {
    final supplier = await _getSupplierByIdOrServerId(supplierId);
    final current = supplier?.pendingPayable ?? 0.0;
    if (!SupplierLedgerMath.canRecordPayment(
      pendingPayable: current,
      paymentAmount: amount,
    )) {
      throw StateError(
        'Payment must be > 0 and cannot exceed pending payable '
        '(${current.toStringAsFixed(2)})',
      );
    }

    final newPending = SupplierLedgerMath.afterPayment(current, amount);
    final now = DateTime.now();
    final method = SupplierLedgerMath.normalizePaymentMethod(paymentMethod);

    final transaction = SupplierTransactionEntity.payment(
      supplierId: supplierId,
      supplierName: supplierName,
      amount: amount,
      balanceAfter: newPending,
      description: description,
      paymentMethod: method,
      transactionDate: transactionDate ?? now,
    );

    await _db.transaction(() async {
      await _db.saveSupplierTransaction(transaction);
      if (supplier != null) {
        await _applyPending(supplier, newPending);
      }
    });

    debugPrint(
      '[SupplierLedger] Payment -$amount ($method) → payable $newPending',
    );
    notifyListeners();
    DashboardRefreshService.instance.notifyDataChanged(DataChangeType.supplier);
    return transaction;
  }

  /// Credit pending payable for a purchase return (not a Cash/UPI/Bank payment).
  ///
  /// Idempotent on [returnReferenceId] — duplicate posts for the same return
  /// are skipped. Amount must be > 0 and ≤ current pending payable.
  Future<SupplierTransactionEntity?> addPurchaseReturnCreditTransaction({
    required String supplierId,
    required String supplierName,
    required double amount,
    required String returnReferenceId,
    String? description,
    DateTime? transactionDate,
  }) async {
    if (amount <= SupplierLedgerMath.epsilon) return null;
    final ref = returnReferenceId.trim();
    if (ref.isEmpty) return null;

    final aliases = await _aliasesForSupplierKey(supplierId);
    final existing = (await _db.loadSupplierTransactions()).any((tx) {
      if (tx.syncStatus == SupplierTransactionSyncStatus.deleted) return false;
      if (tx.transactionType !=
          SupplierTransactionType.purchaseReturnCredit) {
        return false;
      }
      if (tx.referenceId != ref) return false;
      return aliases.contains(tx.supplierId) || tx.supplierId == supplierId;
    });
    if (existing) {
      debugPrint(
        '[SupplierLedger] Skip duplicate purchase-return credit for $ref',
      );
      return null;
    }

    final supplier = await _getSupplierByIdOrServerId(supplierId);
    final current = supplier?.pendingPayable ?? 0.0;
    if (!SupplierLedgerMath.canRecordPayment(
      pendingPayable: current,
      paymentAmount: amount,
    )) {
      throw StateError(
        'Return credit must be > 0 and cannot exceed pending payable '
        '(${current.toStringAsFixed(2)})',
      );
    }

    final newPending = SupplierLedgerMath.afterPayment(current, amount);
    final now = DateTime.now();
    final transaction = SupplierTransactionEntity.purchaseReturnCredit(
      supplierId: supplierId,
      supplierName: supplierName,
      amount: amount,
      balanceAfter: newPending,
      returnReferenceId: ref,
      description: description ?? 'Purchase return credit',
      transactionDate: transactionDate ?? now,
    );

    await _db.transaction(() async {
      await _db.saveSupplierTransaction(transaction);
      if (supplier != null) {
        await _applyPending(supplier, newPending);
      }
    });

    debugPrint(
      '[SupplierLedger] Return credit -$amount → payable $newPending ($ref)',
    );
    notifyListeners();
    DashboardRefreshService.instance.notifyDataChanged(DataChangeType.supplier);
    return transaction;
  }

  Future<List<SupplierTransactionEntity>> getTransactionsBySupplierId(
    String supplierId,
  ) async {
    final aliases = await _aliasesForSupplierKey(supplierId);
    final rows = (await _db.loadSupplierTransactions()).where((tx) {
      if (tx.syncStatus == SupplierTransactionSyncStatus.deleted) return false;
      return aliases.contains(tx.supplierId) || tx.supplierId == supplierId;
    }).toList();
    rows.sort((a, b) => _inLedgerOrder(b, a));
    return rows;
  }

  static int _inLedgerOrder(
    SupplierTransactionEntity a,
    SupplierTransactionEntity b,
  ) {
    final c = SupplierLedgerMath.compareLedgerOrder(
      dateA: a.transactionDate,
      createdA: a.createdAt,
      dateB: b.transactionDate,
      createdB: b.createdAt,
    );
    return c != 0 ? c : a.id.compareTo(b.id);
  }

  Future<double> getPendingPayable(String supplierId) async {
    final supplier = await _getSupplierByIdOrServerId(supplierId);
    return supplier?.pendingPayable ?? 0.0;
  }

  /// Sum of payment amounts (lifetime) for display "Paid".
  Future<double> getTotalPaid(String supplierId) async {
    final rows = await getTransactionsBySupplierId(supplierId);
    return rows
        .where((tx) => tx.transactionType == SupplierTransactionType.payment)
        .fold<double>(0.0, (sum, tx) => sum + tx.amount);
  }

  Future<double> recomputePendingPayable(String supplierId) async {
    final supplier = await _getSupplierByIdOrServerId(supplierId);
    if (supplier == null) return 0.0;

    final aliases = await _aliasesForSupplierKey(supplierId);
    final rows = (await _db.loadSupplierTransactions()).where((tx) {
      if (tx.syncStatus == SupplierTransactionSyncStatus.deleted) return false;
      return aliases.contains(tx.supplierId) || tx.supplierId == supplierId;
    }).toList();
    rows.sort(_inLedgerOrder);

    var pending = 0.0;
    var wroteRow = false;
    for (final tx in rows) {
      switch (tx.transactionType) {
        case SupplierTransactionType.purchaseCreated:
          pending = SupplierLedgerMath.afterPurchase(pending, tx.amount);
          break;
        case SupplierTransactionType.payment:
        case SupplierTransactionType.purchaseReturnCredit:
          pending = SupplierLedgerMath.afterPayment(pending, tx.amount);
          break;
        case SupplierTransactionType.adjustment:
          pending += tx.amount;
          break;
      }
      // Only persist when the running balance actually changed — avoids Drift
      // tableUpdates that re-trigger LiveSync while every row is already synced.
      if ((tx.balanceAfter - pending).abs() > SupplierLedgerMath.epsilon) {
        tx.balanceAfter = pending;
        await _db.saveSupplierTransaction(tx);
        wroteRow = true;
      }
    }

    final nextPending =
        pending <= SupplierLedgerMath.epsilon ? 0.0 : pending;
    final pendingChanged = await _applyPending(supplier, nextPending);
    if (wroteRow || pendingChanged) {
      notifyListeners();
    }
    return nextPending;
  }

  Future<List<SupplierTransactionEntity>> getTransactionsNeedingPush() async {
    return (await _db.loadSupplierTransactions()).where((tx) {
      return tx.syncStatus == SupplierTransactionSyncStatus.newRecord ||
          tx.syncStatus == SupplierTransactionSyncStatus.updated ||
          tx.syncStatus == SupplierTransactionSyncStatus.deleted;
    }).toList();
  }

  Future<int> getUnsyncedCount() async {
    return (await getTransactionsNeedingPush()).length;
  }

  Future<int> getTotalCount() async {
    return (await _db.loadSupplierTransactions())
        .where((tx) => tx.syncStatus != SupplierTransactionSyncStatus.deleted)
        .length;
  }

  Future<void> permanentlyDelete(int id) async {
    await _db.deleteSupplierTransactionById(id);
  }

  Future<void> updateWithServerResponse(
    int localId,
    Map<String, dynamic> serverResponse,
  ) async {
    await _db.transaction(() async {
      for (final tx in await _db.loadSupplierTransactions()) {
        if (tx.id != localId) continue;
        tx.serverId = serverResponse['id'] as String?;
        // Deleted while it was uploaded: the delete still has to be sent.
        if (tx.syncStatus != SupplierTransactionSyncStatus.deleted) {
          tx.syncStatus = SupplierTransactionSyncStatus.synced;
        }
        tx.updatedAt = DateTime.now();
        await _db.saveSupplierTransaction(tx);
        return;
      }
    });
  }

  Future<String?> resolveFirebaseSupplierId(String supplierKey) async {
    final supplier = await _getSupplierByIdOrServerId(supplierKey);
    final serverId = supplier?.serverId;
    if (serverId != null && serverId.isNotEmpty) return serverId;
    return null;
  }

  Future<void> importFromServer(
    List<Map<String, dynamic>> serverTransactions,
  ) async {
    if (serverTransactions.isEmpty) return;

    final supplierNames = <String, String>{};
    final uniqueSupplierIds = serverTransactions
        .map((t) => t['supplierId'] as String?)
        .where((id) => id != null && id.isNotEmpty)
        .toSet();

    for (final sid in uniqueSupplierIds) {
      final supplier = await _getSupplierByIdOrServerId(sid!);
      if (supplier != null) {
        supplierNames[sid] = supplier.fullName;
      }
    }

    late final ImportIndex<SupplierTransactionEntity> index;
    late final List<SupplierTransactionEntity> unsynced;
    Future<void> save(SupplierTransactionEntity tx) async {
      await _db.saveSupplierTransaction(tx);
      index.put(tx);
    }

    await LocalImport.rows(
      serverTransactions,
      (data, later) async {
        final serverId = data['id'] as String?;
        if (serverId == null) return;

        var existing = index.first(0, serverId);
        if (later && existing != null) {
          // The shop may have changed or deleted it since the import began.
          existing = await _db.loadSupplierTransactionById(existing.id);
          if (existing == null) return;
        }

        final supplierId = data['supplierId'] as String? ?? '';
        final supplierName = supplierNames[supplierId] ??
            (data['supplierName'] as String?) ??
            'Supplier';

        if (existing != null) {
          if (existing.syncStatus == SupplierTransactionSyncStatus.synced) {
            final incoming = SupplierTransactionEntity.fromJson({
              ...data,
              'id': serverId,
            });
            incoming.id = existing.id;
            incoming.supplierName = supplierName;
            await save(incoming);
          }
        } else {
          var twin = await _findUnsyncedTwin(data, unsynced);
          if (later && twin != null) {
            // Uploaded meanwhile: it is on the server under its own id.
            twin = await _db.loadSupplierTransactionById(twin.id);
            if (twin?.serverId != null) twin = null;
          }
          if (twin != null) {
            twin.serverId = serverId;
            twin.syncStatus = SupplierTransactionSyncStatus.synced;
            twin.updatedAt = DateTime.now();
            await save(twin);
          } else {
            final entity = SupplierTransactionEntity.fromJson({
              ...data,
              'id': serverId,
            });
            entity.supplierName = supplierName;
            if (entity.amount.abs() > SupplierLedgerMath.epsilon) {
              await save(entity);
            }
          }
        }
      },
      db: _db,
      prepare: () async {
        // One table read for the whole import (see ImportIndex).
        final rows = await _db.loadSupplierTransactions();
        index = ImportIndex<SupplierTransactionEntity>(
          rows,
          idOf: (tx) => tx.id,
          keysOf: (tx) => [tx.serverId],
        );
        // Linking a twin sets its serverId, which takes it out of this search.
        unsynced = rows
            .where(
              (tx) =>
                  tx.syncStatus == SupplierTransactionSyncStatus.newRecord &&
                  tx.serverId == null,
            )
            .toList();
      },
    );

    await LocalImport.rows(uniqueSupplierIds, (sid, _) async {
      try {
        await recomputePendingPayable(sid!);
      } catch (e) {
        debugPrint('[SupplierLedger] Recompute failed for $sid: $e');
      }
    });

    notifyListeners();
    DashboardRefreshService.instance.notifyDataChanged(DataChangeType.supplier);
  }

  Future<SupplierTransactionEntity?> _findUnsyncedTwin(
    Map<String, dynamic> data,
    List<SupplierTransactionEntity> unsynced,
  ) async {
    final supplierId = (data['supplierId'] as String?) ?? '';
    final amount = (data['amount'] as num?)?.toDouble();
    if (amount == null || supplierId.isEmpty) return null;

    final serverType =
        (data['transactionType'] as String?)?.toUpperCase() ?? '';
    final SupplierTransactionType? expected = switch (serverType) {
      'PAID' || 'PAYMENT' || 'RECEIVED' => SupplierTransactionType.payment,
      'PURCHASE' ||
      'PURCHASE_CREATED' ||
      'BILL_GENERATED' =>
        SupplierTransactionType.purchaseCreated,
      'ADJUSTED' || 'ADJUSTMENT' => SupplierTransactionType.adjustment,
      'PURCHASE_RETURN' ||
      'PURCHASE_RETURN_CREDIT' ||
      'RETURN_CREDIT' =>
        SupplierTransactionType.purchaseReturnCredit,
      _ => null,
    };
    if (expected == null) return null;

    final ref = (data['referenceId'] ?? data['purchaseId']) as String?;
    if (unsynced.isEmpty) return null;
    final aliases = await _aliasesForSupplierKey(supplierId);

    for (final tx in unsynced) {
      if (tx.syncStatus != SupplierTransactionSyncStatus.newRecord) continue;
      if (tx.serverId != null) continue;
      if (tx.transactionType != expected) continue;
      if (!aliases.contains(tx.supplierId) && tx.supplierId != supplierId) {
        continue;
      }
      if ((tx.amount - amount).abs() > 0.05) continue;
      if (ref != null && ref.isNotEmpty) {
        final localRef = tx.referenceId;
        if (localRef != null &&
            localRef != ref &&
            localRef != 'local_$ref' &&
            ref != 'local_$localRef') {
          continue;
        }
      }
      return tx;
    }
    return null;
  }

  /// References of purchases that are already on this supplier's ledger.
  ///
  /// A number like local_5 counts only when it was posted at [postedAt]: after
  /// a new sign-in the phone starts counting again, and an old local_5 made
  /// the ledger skip a new purchase. Paying it then went below zero.
  Future<Set<String>> _purchaseReferenceIdsForSupplier(
    String supplierId, {
    required DateTime postedAt,
  }) async {
    final aliases = await _aliasesForSupplierKey(supplierId);
    final refs = <String>{};
    for (final tx in await _db.loadSupplierTransactions()) {
      if (tx.syncStatus == SupplierTransactionSyncStatus.deleted) continue;
      if (tx.transactionType != SupplierTransactionType.purchaseCreated) {
        continue;
      }
      if (!aliases.contains(tx.supplierId) && tx.supplierId != supplierId) {
        continue;
      }
      final ref = tx.referenceId;
      if (ref == null || ref.isEmpty) continue;
      if (SupplierLedgerMath.isSamePurchasePost(
        referenceId: ref,
        existingPostedAt: tx.transactionDate,
        postedAt: postedAt,
      )) {
        refs.add(ref);
      }
    }
    return refs;
  }

  /// Writes [pending] onto the supplier profile when it changed.
  ///
  /// Returns false when the value was already correct so callers (and LiveSync
  /// Drift watchers) do not re-dirty a synced supplier on every ledger recompute.
  Future<bool> _applyPending(SupplierEntity supplier, double pending) async {
    final next = pending <= SupplierLedgerMath.epsilon ? 0.0 : pending;
    if (!SupplierLedgerMath.pendingPayableNeedsWrite(
      supplier.pendingPayable,
      next,
    )) {
      return false;
    }
    supplier.pendingPayable = next;
    supplier.updatedAt = DateTime.now();
    if (supplier.syncStatus == SupplierSyncStatus.synced) {
      supplier.syncStatus = SupplierSyncStatus.updated;
    }
    await _db.saveSupplier(supplier);
    return true;
  }

  Future<SupplierEntity?> _getSupplierByIdOrServerId(String key) async {
    if (key.isEmpty) return null;
    final all = await _db.loadSuppliers();
    for (final s in all) {
      if (s.syncStatus == SupplierSyncStatus.deleted) continue;
      if (s.serverId == key) return s;
      if ('local_${s.id}' == key) return s;
      if ('${s.id}' == key) return s;
    }
    final asInt = int.tryParse(key);
    if (asInt != null) {
      for (final s in all) {
        if (s.id == asInt) return s;
      }
    }
    return null;
  }

  Future<Set<String>> _aliasesForSupplierKey(String key) async {
    final aliases = <String>{key};
    final supplier = await _getSupplierByIdOrServerId(key);
    if (supplier != null) {
      final serverId = supplier.serverId;
      if (serverId != null && serverId.isNotEmpty) aliases.add(serverId);
      aliases.add('local_${supplier.id}');
      aliases.add('${supplier.id}');
    }
    return aliases;
  }
}
