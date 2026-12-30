import 'package:flutter/foundation.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/local_import.dart';
import '../../../../core/database/local_store.dart';
import '../../../../core/services/local_database.dart';
import '../../../../core/services/sync_sent_check.dart';
import '../../domain/utils/purchase_tax_calculator.dart';
import '../../../billing/domain/entities/bill_tax_settings.dart';
import '../../../supplier/domain/utils/supplier_ledger_math.dart';
import '../../../supplier/offline/controllers/supplier_transaction_offline_controller.dart';
import '../entities/purchase_entity.dart';

// Offline-first controller for Purchase CRUD operations. All operations go to the local database first, then sync in the background.
class PurchaseOfflineController extends ChangeNotifier {
  static PurchaseOfflineController? _instance;

  final AppDatabase _db;

  PurchaseOfflineController._(this._db);

  static PurchaseOfflineController get instance {
    _instance ??= PurchaseOfflineController._(LocalDatabase.instance.db);
    return _instance!;
  }

  @visibleForTesting
  static void resetInstance() {
    _instance = null;
  }

  List<PurchaseEntity> _newestFirst(Iterable<PurchaseEntity> purchases) {
    final list = purchases.toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  Future<PurchaseEntity?> _findById(int id) => _db.loadPurchaseById(id);

  Future<PurchaseEntity> addPurchase({
    required String productId,
    required String productName,
    String? supplierId,
    String? supplierName,
    String? companyId,
    String? companyName,
    required double quantity,
    required String unit,
    required double purchasePrice,
    required double salesPrice,
    DateTime? productionDate,
    DateTime? expiryDate,
    int? warrantyMonths,
    String? notes,
    bool isGstApplied = false,
    bool isInterstate = false,
    double cgstPercent = 0,
    double sgstPercent = 0,
    double otherTaxPercent = 0,
    String otherTaxName = '',
    GstMode gstMode = GstMode.excludeGst,
    String? hsnCode,
    String? supplierGstin,
    bool claimItc = true,
    PurchaseTaxResult? taxSnapshot,
  }) async {
    final tax = taxSnapshot ??
        PurchaseTaxCalculator.calculate(
          quantity: quantity,
          purchasePrice: purchasePrice,
          cgstPercent: cgstPercent,
          sgstPercent: sgstPercent,
          isInterstate: isInterstate,
          isGstApplied: isGstApplied,
          otherTaxPercent: otherTaxPercent,
          otherTaxName: otherTaxName,
          gstMode: gstMode,
          hsnCode: hsnCode,
          supplierGstin: supplierGstin,
        );

    final purchase = PurchaseEntity.create(
      productId: productId,
      productName: productName,
      supplierId: supplierId,
      supplierName: supplierName,
      companyId: companyId,
      companyName: companyName,
      quantity: quantity,
      unit: unit,
      purchasePrice: purchasePrice,
      salesPrice: salesPrice,
      productionDate: productionDate,
      expiryDate: expiryDate,
      warrantyMonths: warrantyMonths,
      notes: notes,
      tax: tax,
      claimItc: claimItc,
      syncStatus: PurchaseSyncStatus.newRecord,
    );

    await _db.savePurchase(purchase);

    // One payable increase per purchase document (invoice total) — never
    // per line for a future bulk bill. Supplier ledger only (not customer AR).
    await _postSupplierPayableForPurchase(purchase);

    debugPrint(
      '[PurchaseOffline] Purchase added: ${purchase.id}, product: ${purchase.productName}, status: NEW',
    );
    notifyListeners();
    return purchase;
  }

  Future<void> _postSupplierPayableForPurchase(PurchaseEntity purchase) async {
    final supplierId = purchase.supplierId?.trim();
    if (supplierId == null || supplierId.isEmpty) return;
    final amount = purchase.displayTotalAmount;
    if (amount <= SupplierLedgerMath.epsilon) return;
    try {
      final ref = SupplierLedgerMath.purchaseLineReference(
        purchase.id,
        serverId: purchase.serverId,
      );
      await SupplierTransactionOfflineController.instance.addPurchaseTransaction(
        supplierId: supplierId,
        supplierName: purchase.supplierName?.trim().isNotEmpty == true
            ? purchase.supplierName!.trim()
            : 'Supplier',
        amount: amount,
        invoiceReferenceId: ref,
        referenceType: 'purchase',
        description:
            'Purchase: ${purchase.productName} × ${purchase.quantity}',
        transactionDate: purchase.createdAt,
      );
    } catch (e) {
      debugPrint('[PurchaseOffline] Supplier ledger post failed: $e');
    }
  }

  Future<List<PurchaseEntity>> getAllPurchases() async {
    return _newestFirst(await _db.loadActivePurchases());
  }

  Stream<List<PurchaseEntity>> watchAllPurchases() {
    return _db.watchPurchases().map(
      (rows) => _newestFirst(
        rows.where(
          (purchase) => purchase.syncStatus != PurchaseSyncStatus.deleted,
        ),
      ),
    );
  }

  Future<PurchaseEntity?> getPurchaseById(int id) => _findById(id);

  Future<PurchaseEntity?> getPurchaseByServerId(String serverId) =>
      _db.loadPurchaseByServerId(serverId);

  Future<List<PurchaseEntity>> getPurchasesByProductId(String productId) async {
    return _newestFirst(await _db.loadPurchasesByProductId(productId));
  }

  Future<List<PurchaseEntity>> getPurchasesBySupplierId(
    String supplierId,
  ) async {
    return _newestFirst(await _db.loadPurchasesBySupplierId(supplierId));
  }

  Future<List<PurchaseEntity>> getPurchasesByCompanyId(String companyId) async {
    return _newestFirst(await _db.loadPurchasesByCompanyId(companyId));
  }

  Future<List<PurchaseEntity>> getRecentPurchases({int limit = 50}) async {
    return (await getAllPurchases()).take(limit).toList();
  }

  Future<PurchaseEntity?> updatePurchase({
    required int id,
    double? quantity,
    String? unit,
    double? purchasePrice,
    double? salesPrice,
    DateTime? productionDate,
    DateTime? expiryDate,
    int? warrantyMonths,
    String? notes,
    bool? isGstApplied,
    bool? isInterstate,
    double? cgstPercent,
    double? sgstPercent,
    double? otherTaxPercent,
    String? otherTaxName,
    GstMode? gstMode,
    String? hsnCode,
    String? supplierGstin,
    PurchaseTaxResult? taxSnapshot,
  }) async {
    final existing = await _findById(id);
    if (existing == null) {
      debugPrint('[PurchaseOffline] Purchase not found: $id');
      return null;
    }

    final PurchaseSyncStatus newSyncStatus;
    switch (existing.syncStatus) {
      case PurchaseSyncStatus.newRecord:
        newSyncStatus = PurchaseSyncStatus.newRecord;
        break;
      case PurchaseSyncStatus.synced:
      case PurchaseSyncStatus.updated:
        newSyncStatus = PurchaseSyncStatus.updated;
        break;
      case PurchaseSyncStatus.deleted:
        newSyncStatus = PurchaseSyncStatus.deleted;
        break;
    }

    final newQuantity = quantity ?? existing.quantity;
    final newPrice = purchasePrice ?? existing.purchasePrice;
    // Never wipe tax on qty/price update — recompute from stored (or new) rates.
    final tax = taxSnapshot ??
        PurchaseTaxCalculator.calculate(
          quantity: newQuantity,
          purchasePrice: newPrice,
          cgstPercent: cgstPercent ?? existing.cgstPercent,
          sgstPercent: sgstPercent ?? existing.sgstPercent,
          isInterstate: isInterstate ?? existing.isInterstate,
          isGstApplied: isGstApplied ?? existing.isGstApplied,
          otherTaxPercent: otherTaxPercent ?? existing.otherTaxPercent,
          otherTaxName: otherTaxName ?? existing.otherTaxName ?? '',
          gstMode: gstMode ??
              (existing.isTaxInclusive
                  ? GstMode.includeGst
                  : (existing.isGstApplied
                      ? GstMode.excludeGst
                      : GstMode.noGst)),
          hsnCode: hsnCode ?? existing.hsnCode,
          supplierGstin: supplierGstin ?? existing.supplierGstin,
        );

    final updated = existing.copyWith(
      quantity: newQuantity,
      unit: unit,
      purchasePrice: newPrice,
      salesPrice: salesPrice,
      totalAmount: tax.totalAmount,
      productionDate: productionDate,
      expiryDate: expiryDate,
      warrantyMonths: warrantyMonths,
      notes: notes,
      isGstApplied: tax.isGstApplied,
      isTaxInclusive: tax.isTaxInclusive,
      isInterstate: tax.isInterstate,
      taxableValue: tax.taxableValue,
      cgstPercent: tax.cgstPercent,
      sgstPercent: tax.sgstPercent,
      igstPercent: tax.igstPercent,
      otherTaxPercent: tax.otherTaxPercent,
      otherTaxName: tax.otherTaxName,
      cgstAmount: tax.cgstAmount,
      sgstAmount: tax.sgstAmount,
      igstAmount: tax.igstAmount,
      otherTaxAmount: tax.otherTaxAmount,
      totalTaxAmount: tax.totalTaxAmount,
      hsnCode: tax.hsnCode,
      supplierGstin: tax.supplierGstin,
      syncStatus: newSyncStatus,
      updatedAt: DateTime.now(),
    );

    await _db.savePurchase(updated);

    debugPrint(
      '[PurchaseOffline] Purchase updated: ${updated.id}, syncStatus: ${updated.syncStatus}',
    );
    notifyListeners();
    return updated;
  }

  Future<void> deletePurchase(int id) async {
    final existing = await _findById(id);
    if (existing == null) {
      debugPrint('[PurchaseOffline] Purchase not found for delete: $id');
      return;
    }

    // Always kept until the next sync, also when it was never synced: its
    // first upload may be running, and then the server copy must go too.
    final deleted = existing.copyWith(
      syncStatus: PurchaseSyncStatus.deleted,
      updatedAt: DateTime.now(),
    );
    await _db.savePurchase(deleted);
    debugPrint('[PurchaseOffline] Purchase marked for deletion: $id');

    notifyListeners();
  }

  Future<void> permanentlyDelete(int id) async {
    await _db.deletePurchaseById(id);
    debugPrint('[PurchaseOffline] Purchase permanently deleted: $id');
    notifyListeners();
  }

  Future<List<PurchaseEntity>> getPurchasesNeedingSync() async {
    return _db.loadPurchasesNeedingSync();
  }

  Future<int> getUnsyncedCount() async {
    return (await getPurchasesNeedingSync()).length;
  }

  /// [sent]: the record as uploaded. If it was edited meanwhile, it keeps
  /// waiting so the edit is uploaded too.
  Future<void> markAsSynced(int id, String serverId, {PurchaseEntity? sent}) async {
    await _db.transaction(() async {
      final existing = await _findById(id);
      if (existing == null) return;

      final isSame = sent == null ||
          sameContentAsSent(sent.toSyncPayload(), existing.toSyncPayload());
      final status = existing.syncStatus == PurchaseSyncStatus.deleted
          ? PurchaseSyncStatus.deleted
          : (isSame ? PurchaseSyncStatus.synced : PurchaseSyncStatus.updated);

      final synced = existing.copyWith(
        serverId: serverId,
        syncStatus: status,
      );

      await _db.savePurchase(synced);

      debugPrint('[PurchaseOffline] Purchase marked as synced: $id -> $serverId');
    });
  }

  Future<void> importFromServer(
    List<Map<String, dynamic>> serverPurchases,
  ) async {
    await LocalImport.rows(
      serverPurchases,
      (data, _) async {
        final serverId = data['id'] as String?;
        if (serverId == null) return;

        PurchaseEntity? existing = await _db.loadPurchaseByServerId(serverId);

        if (existing == null) {
          final productId = data['productId'] as String? ?? '';
          final quantity = (data['quantity'] as num?)?.toDouble() ?? 0.0;
          final purchasePrice =
              (data['purchasePrice'] as num?)?.toDouble() ?? 0.0;

          if (productId.isNotEmpty) {
            existing = await _db.loadPurchaseTwin(
              productId: productId,
              quantity: quantity,
              purchasePrice: purchasePrice,
            );

            if (existing != null && existing.serverId == null) {
              existing.serverId = serverId;
              existing.syncStatus = PurchaseSyncStatus.synced;
              await _db.savePurchase(existing);
              return;
            }
          }
        }

        if (existing == null) {
          final purchase = PurchaseEntity.fromServer(data);
          await _db.savePurchase(purchase);
        } else if (existing.syncStatus == PurchaseSyncStatus.synced) {
          final updated = PurchaseEntity.fromServer(data);
          updated.id = existing.id;
          await _db.savePurchase(updated);
        }
      },
      db: _db,
    );

    debugPrint(
      '[PurchaseOffline] Imported ${serverPurchases.length} purchases from server',
    );
    notifyListeners();
  }

  Future<int> getTotalCount() => _db.countActivePurchases();

  Future<List<PurchaseEntity>> getPurchasesByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) {
    // Inclusive createdAt range, deleted purchases excluded. Same as before.
    return _db.loadPurchasesInDateRange(startDate, endDate);
  }

  Future<double> getTotalPurchaseAmount({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final purchases = await _db.loadPurchasesExclusiveRange(
      start: startDate,
      end: endDate,
    );
    return purchases.fold<double>(
      0.0,
      (total, purchase) => total + purchase.displayTotalAmount,
    );
  }

  Future<void> clearAll() async {
    await _db.clearPurchases();
    debugPrint('[PurchaseOffline] All purchases cleared');
    notifyListeners();
  }
}
