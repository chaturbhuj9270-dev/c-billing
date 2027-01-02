import 'package:drift/drift.dart';

import '../../features/billing/offline/entities/bill_entity.dart';
import '../../features/company/offline/entities/company_entity.dart';
import '../../features/customer/offline/entities/customer_entity.dart';
import '../../features/customer/offline/entities/customer_transaction_entity.dart';
import '../../features/event_order/offline/entities/event_order_entity.dart';
import '../../features/employee/offline/entities/salary_slip_entity.dart';
import '../../features/expense/offline/entities/expense_entity.dart';
import '../../features/inventory_management/offline/entities/purchase_batch_entity.dart';
import '../../features/inventory_management/offline/entities/purchase_entity.dart';
import '../../features/inventory_management/offline/entities/stock_ledger_entity.dart';
import '../../features/product/offline/entities/product_entity.dart';
import '../../features/quotation/offline/entities/quotation_entity.dart';
import '../../features/shop/offline/entities/shop_image_cache_entity.dart';
import '../../features/supplier/offline/entities/supplier_entity.dart';
import '../../features/supplier/offline/entities/supplier_transaction_entity.dart';
import '../../features/event_order/domain/entities/event_order.dart';
import '../notifications/notification_rules.dart' show StockItem;
import 'app_database.dart';
import 'entity_mappers.dart';

extension LocalStore on AppDatabase {
  Future<int> saveCompany(CompanyEntity entity) =>
      _save(companyRecords, companyCompanion(entity), (id) => entity.id = id);

  Future<List<CompanyEntity>> loadCompanies() async {
    final rows = await select(companyRecords).get();
    return rows.map(companyFromRecord).toList();
  }

  Future<CompanyEntity?> loadCompanyById(int id) async {
    final row = await (select(
      companyRecords,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : companyFromRecord(row);
  }

  /// First Company with this server id (table order).
  Future<CompanyEntity?> loadCompanyByServerId(String serverId) async {
    final rows = await (select(companyRecords)
          ..where((t) => t.serverId.equals(serverId))
          ..orderBy([(t) => OrderingTerm.asc(t.id)])
          ..limit(1))
        .get();
    return rows.isEmpty ? null : companyFromRecord(rows.first);
  }

  Stream<List<CompanyEntity>> watchCompanies() {
    return select(companyRecords).watch().map(
      (rows) => rows.map(companyFromRecord).toList(),
    );
  }

  Future<bool> deleteCompanyById(int id) {
    return (delete(companyRecords)..where((t) => t.id.equals(id))).go().then(
      (count) => count > 0,
    );
  }

  Future<void> clearCompanies() => delete(companyRecords).go();

  Future<int> countActiveCompanies() async {
    final count = companyRecords.id.count();
    final query = selectOnly(companyRecords)
      ..addColumns([count])
      ..where(companyRecords.syncStatus.equals(CompanySyncStatus.deleted.index).not());
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<int> countCompanies() async {
    final count = companyRecords.id.count();
    final query = selectOnly(companyRecords)..addColumns([count]);
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  Future<int> saveCustomer(CustomerEntity entity) => _save(
    customerRecords,
    customerCompanion(entity),
    (id) => entity.id = id,
  );

  Future<List<CustomerEntity>> loadCustomers() async {
    final rows = await select(customerRecords).get();
    return rows.map(customerFromRecord).toList();
  }

  Future<CustomerEntity?> loadCustomerById(int id) async {
    final row = await (select(
      customerRecords,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : customerFromRecord(row);
  }

  /// First customer whose server id matches, same as the previous table scan.
  Future<CustomerEntity?> loadCustomerByServerId(String serverId) async {
    final rows = await (select(customerRecords)
          ..where((t) => t.serverId.equals(serverId))
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    if (rows.isEmpty) return null;
    return customerFromRecord(rows.first);
  }

  Future<List<CustomerEntity>> loadCustomersByMobile(String mobile) async {
    final rows = await (select(customerRecords)
          ..where((t) => t.mobile.lower().equals(mobile.toLowerCase()))
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    return rows.map(customerFromRecord).toList();
  }

  Future<List<CustomerEntity>> loadUnsyncedCustomers() async {
    final rows = await (select(customerRecords)
          ..where((t) => t.isSynced.equals(false))
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    return rows.map(customerFromRecord).toList();
  }

  Stream<List<CustomerEntity>> watchCustomers() {
    return select(customerRecords).watch().map(
      (rows) => rows.map(customerFromRecord).toList(),
    );
  }

  Future<bool> deleteCustomerById(int id) {
    return (delete(customerRecords)..where((t) => t.id.equals(id))).go().then(
      (count) => count > 0,
    );
  }

  Future<void> clearCustomers() => delete(customerRecords).go();

  Future<int> countActiveCustomers() async {
    final count = customerRecords.id.count();
    final query = selectOnly(customerRecords)
      ..addColumns([count])
      ..where(customerRecords.isDeleted.equals(false));
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<int> countCustomers() async {
    final count = customerRecords.id.count();
    final query = selectOnly(customerRecords)..addColumns([count]);
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<int> saveSupplier(SupplierEntity entity) => _save(
    supplierRecords,
    supplierCompanion(entity),
    (id) => entity.id = id,
  );

  Future<List<SupplierEntity>> loadSuppliers() async {
    final rows = await select(supplierRecords).get();
    return rows.map(supplierFromRecord).toList();
  }

  Future<SupplierEntity?> loadSupplierById(int id) async {
    final row = await (select(
      supplierRecords,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : supplierFromRecord(row);
  }

  /// First Supplier with this server id (table order).
  Future<SupplierEntity?> loadSupplierByServerId(String serverId) async {
    final rows = await (select(supplierRecords)
          ..where((t) => t.serverId.equals(serverId))
          ..orderBy([(t) => OrderingTerm.asc(t.id)])
          ..limit(1))
        .get();
    return rows.isEmpty ? null : supplierFromRecord(rows.first);
  }

  Stream<List<SupplierEntity>> watchSuppliers() {
    return select(supplierRecords).watch().map(
      (rows) => rows.map(supplierFromRecord).toList(),
    );
  }

  Future<bool> deleteSupplierById(int id) {
    return (delete(supplierRecords)..where((t) => t.id.equals(id))).go().then(
      (count) => count > 0,
    );
  }

  Future<void> clearSuppliers() => delete(supplierRecords).go();

  Future<int> countActiveSuppliers() async {
    final count = supplierRecords.id.count();
    final query = selectOnly(supplierRecords)
      ..addColumns([count])
      ..where(supplierRecords.syncStatus.equals(SupplierSyncStatus.deleted.index).not());
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<int> countSuppliers() async {
    final count = supplierRecords.id.count();
    final query = selectOnly(supplierRecords)..addColumns([count]);
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<int> saveProduct(ProductEntity entity) =>
      _save(productRecords, productCompanion(entity), (id) => entity.id = id);

  Future<List<ProductEntity>> loadProducts() async {
    final rows = await select(productRecords).get();
    return rows.map(productFromRecord).toList();
  }

  /// Id and purchase price of the products that are not deleted, newest first.
  Future<List<({int id, String? serverId, double price})>>
  loadProductPurchasePrices() async {
    final t = productRecords;
    final query = selectOnly(t)
      ..addColumns([t.id, t.serverId, t.purchasePrice])
      ..where(t.syncStatus.equals(SyncStatus.deleted.index).not())
      ..orderBy([OrderingTerm.desc(t.createdAt), OrderingTerm.asc(t.id)]);
    return [
      for (final row in await query.get())
        (
          id: row.read(t.id)!,
          serverId: row.read(t.serverId),
          price: row.read(t.purchasePrice)!,
        ),
    ];
  }

  Future<ProductEntity?> loadProductById(int id) async {
    final row = await (select(
      productRecords,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : productFromRecord(row);
  }

  /// First Product with this server id (table order).
  Future<ProductEntity?> loadProductByServerId(String serverId) async {
    final rows = await (select(productRecords)
          ..where((t) => t.serverId.equals(serverId))
          ..orderBy([(t) => OrderingTerm.asc(t.id)])
          ..limit(1))
        .get();
    return rows.isEmpty ? null : productFromRecord(rows.first);
  }

  /// Products that carry a barcode (callers apply the exact match rule).
  Future<List<ProductEntity>> loadProductsWithBarcode() async {
    final rows = await (select(productRecords)
          ..where((t) => t.barcode.isNotNull() & t.barcode.equals('').not())
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    return rows.map(productFromRecord).toList();
  }

  Future<List<ProductEntity>> loadProductsNeedingSync() async {
    final rows = await (select(productRecords)
          ..where((t) => t.syncStatus.equals(SyncStatus.synced.index).not())
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    return rows.map(productFromRecord).toList();
  }

  /// Highest index number of non-deleted products (0 when there are none).
  Future<int> maxProductIndexNo() async {
    final highest = productRecords.indexNo.max();
    final query = selectOnly(productRecords)
      ..addColumns([highest])
      ..where(
        productRecords.syncStatus.equals(SyncStatus.deleted.index).not(),
      );
    return (await query.getSingle()).read(highest) ?? 0;
  }

  Stream<List<ProductEntity>> watchProducts() {
    return select(productRecords).watch().map(
      (rows) => rows.map(productFromRecord).toList(),
    );
  }

  Future<bool> deleteProductById(int id) {
    return (delete(productRecords)..where((t) => t.id.equals(id))).go().then(
      (count) => count > 0,
    );
  }

  Future<void> clearProducts() => delete(productRecords).go();

  Future<int> countActiveProducts() async {
    final count = productRecords.id.count();
    final query = selectOnly(productRecords)
      ..addColumns([count])
      ..where(productRecords.syncStatus.equals(SyncStatus.deleted.index).not());
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<int> countProducts() async {
    final count = productRecords.id.count();
    final query = selectOnly(productRecords)..addColumns([count]);
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<int> savePurchase(PurchaseEntity entity) => _save(
    purchaseRecords,
    purchaseCompanion(entity),
    (id) => entity.id = id,
  );

  Future<List<PurchaseEntity>> loadPurchases() async {
    final rows = await select(purchaseRecords).get();
    return rows.map(purchaseFromRecord).toList();
  }

  Future<PurchaseEntity?> loadPurchaseById(int id) async {
    final row = await (select(
      purchaseRecords,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : purchaseFromRecord(row);
  }

  /// First row with [serverId], matching the previous full-table scan.
  Future<PurchaseEntity?> loadPurchaseByServerId(String serverId) async {
    final rows = await (select(purchaseRecords)
          ..where((t) => t.serverId.equals(serverId))
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    if (rows.isEmpty) return null;
    return purchaseFromRecord(rows.first);
  }

  /// First purchase with the same product, quantity, and price, including
  /// deleted rows, matching the previous full-table twin scan.
  Future<PurchaseEntity?> loadPurchaseTwin({
    required String productId,
    required double quantity,
    required double purchasePrice,
  }) async {
    final rows = await (select(purchaseRecords)
          ..where(
            (t) =>
                t.productId.equals(productId) &
                t.quantity.equals(quantity) &
                t.purchasePrice.equals(purchasePrice),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    if (rows.isEmpty) return null;
    return purchaseFromRecord(rows.first);
  }

  /// Non-deleted purchases whose [createdAt] is in the inclusive range.
  /// Same predicate as the previous in-memory filter. Order is unspecified.
  Future<List<PurchaseEntity>> loadPurchasesInDateRange(
    DateTime start,
    DateTime end,
  ) async {
    final query = select(purchaseRecords)
      ..where(
        (t) =>
            t.syncStatus.equals(PurchaseSyncStatus.deleted.index).not() &
            t.createdAt.isBiggerOrEqualValue(start) &
            t.createdAt.isSmallerOrEqualValue(end),
      );
    final rows = await query.get();
    return rows.map(purchaseFromRecord).toList();
  }

  Future<List<PurchaseEntity>> loadActivePurchases() async {
    final query = select(purchaseRecords)
      ..where(
        (t) => t.syncStatus.equals(PurchaseSyncStatus.deleted.index).not(),
      );
    final rows = await query.get();
    return rows.map(purchaseFromRecord).toList();
  }

  Future<List<PurchaseEntity>> loadPurchasesByProductId(String productId) async {
    final query = select(purchaseRecords)
      ..where(
        (t) =>
            t.productId.equals(productId) &
            t.syncStatus.equals(PurchaseSyncStatus.deleted.index).not(),
      );
    final rows = await query.get();
    return rows.map(purchaseFromRecord).toList();
  }

  Future<List<PurchaseEntity>> loadPurchasesBySupplierId(
    String supplierId,
  ) async {
    final query = select(purchaseRecords)
      ..where(
        (t) =>
            t.supplierId.equals(supplierId) &
            t.syncStatus.equals(PurchaseSyncStatus.deleted.index).not(),
      );
    final rows = await query.get();
    return rows.map(purchaseFromRecord).toList();
  }

  Future<List<PurchaseEntity>> loadPurchasesByCompanyId(String companyId) async {
    final query = select(purchaseRecords)
      ..where(
        (t) =>
            t.companyId.equals(companyId) &
            t.syncStatus.equals(PurchaseSyncStatus.deleted.index).not(),
      );
    final rows = await query.get();
    return rows.map(purchaseFromRecord).toList();
  }

  Future<List<PurchaseEntity>> loadPurchasesNeedingSync() async {
    final query = select(purchaseRecords)
      ..where(
        (t) => t.syncStatus.equals(PurchaseSyncStatus.synced.index).not(),
      );
    final rows = await query.get();
    return rows.map(purchaseFromRecord).toList();
  }

  /// Exclusive createdAt bounds: createdAt > start and createdAt < end.
  Future<List<PurchaseEntity>> loadPurchasesExclusiveRange({
    DateTime? start,
    DateTime? end,
  }) async {
    final query = select(purchaseRecords)
      ..where((t) {
        var expr = t.syncStatus.equals(PurchaseSyncStatus.deleted.index).not();
        if (start != null) {
          expr = expr & t.createdAt.isBiggerThanValue(start);
        }
        if (end != null) {
          expr = expr & t.createdAt.isSmallerThanValue(end);
        }
        return expr;
      })
      ..orderBy([(t) => OrderingTerm.asc(t.id)]);
    final rows = await query.get();
    return rows.map(purchaseFromRecord).toList();
  }

  Future<int> countActivePurchases() async {
    final count = purchaseRecords.id.count();
    final query = selectOnly(purchaseRecords)
      ..addColumns([count])
      ..where(
        purchaseRecords.syncStatus
            .equals(PurchaseSyncStatus.deleted.index)
            .not(),
      );
    return (await query.getSingle()).read(count) ?? 0;
  }

  Stream<List<PurchaseEntity>> watchPurchases() {
    return select(purchaseRecords).watch().map(
      (rows) => rows.map(purchaseFromRecord).toList(),
    );
  }

  Future<bool> deletePurchaseById(int id) {
    return (delete(purchaseRecords)..where((t) => t.id.equals(id))).go().then(
      (count) => count > 0,
    );
  }

  Future<void> clearPurchases() => delete(purchaseRecords).go();

  Future<int> countPurchases() async {
    final count = purchaseRecords.id.count();
    final query = selectOnly(purchaseRecords)..addColumns([count]);
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<int> saveBatch(PurchaseBatchEntity entity) =>
      _save(purchaseBatchRecords, batchCompanion(entity), (id) => entity.id = id);

  Future<List<PurchaseBatchEntity>> loadBatches() async {
    final rows = await select(purchaseBatchRecords).get();
    return rows.map(batchFromRecord).toList();
  }

  /// Batches that still have stock, deleted ones excluded, in table order.
  Future<List<PurchaseBatchEntity>> loadOpenBatches() async {
    final rows = await (select(purchaseBatchRecords)
          ..where(
            (t) =>
                t.isConsumed.equals(false) &
                t.syncStatus.equals(BatchSyncStatus.deleted.index).not(),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    return rows.map(batchFromRecord).toList();
  }

  Future<PurchaseBatchEntity?> loadBatchById(int id) async {
    final row = await (select(
      purchaseBatchRecords,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : batchFromRecord(row);
  }

  /// First Batch with this server id (table order).
  Future<PurchaseBatchEntity?> loadBatchByServerId(String serverId) async {
    final rows = await (select(purchaseBatchRecords)
          ..where((t) => t.serverId.equals(serverId))
          ..orderBy([(t) => OrderingTerm.asc(t.id)])
          ..limit(1))
        .get();
    return rows.isEmpty ? null : batchFromRecord(rows.first);
  }

  /// Rows that could belong to a product: same id form, or a name containing
  /// [productName]. A superset only: callers must still apply
  /// batchBelongsToProduct, which owns the matching rules.
  Future<List<PurchaseBatchEntity>> loadBatchCandidates({
    required Set<String> productIds,
    String? productName,
  }) async {
    final name = productName?.trim().toLowerCase() ?? '';
    // SQLite lower() only folds ASCII. For names with other cased letters
    // (e.g. accented Latin) read everything, as before.
    final foldsLikeDart = name.runes.every((rune) {
      final char = String.fromCharCode(rune);
      return rune < 128 || char.toUpperCase() == char.toLowerCase();
    });
    if (!foldsLikeDart) return loadBatches();
    final rows = await (select(purchaseBatchRecords)
          ..where((t) {
            final byId = t.productId.trim().isIn(productIds);
            if (name.isEmpty) return byId;
            return byId |
                FunctionCallExpression<int>('instr', [
                  t.productName.lower(),
                  Variable.withString(name),
                ]).isBiggerThanValue(0);
          })
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    return rows.map(batchFromRecord).toList();
  }

  Future<List<PurchaseBatchEntity>> loadBatchesNeedingSync() async {
    final rows = await (select(purchaseBatchRecords)
          ..where((t) => t.syncStatus.equals(BatchSyncStatus.synced.index).not())
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    return rows.map(batchFromRecord).toList();
  }

  Stream<List<PurchaseBatchEntity>> watchBatches() {
    return select(purchaseBatchRecords).watch().map(
      (rows) => rows.map(batchFromRecord).toList(),
    );
  }

  Future<bool> deleteBatchById(int id) {
    return (delete(purchaseBatchRecords)..where((t) => t.id.equals(id)))
        .go()
        .then((count) => count > 0);
  }

  Future<int> deleteBatchesByIds(List<int> ids) {
    if (ids.isEmpty) return Future.value(0);
    return (delete(purchaseBatchRecords)..where((t) => t.id.isIn(ids))).go();
  }

  Future<void> clearBatches() => delete(purchaseBatchRecords).go();

  Future<int> countBatches() async {
    final count = purchaseBatchRecords.id.count();
    final query = selectOnly(purchaseBatchRecords)..addColumns([count]);
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<int> saveLedger(StockLedgerEntity entity) =>
      _save(stockLedgerRecords, ledgerCompanion(entity), (id) => entity.id = id);

  Future<List<StockLedgerEntity>> loadLedger() async {
    final rows = await select(stockLedgerRecords).get();
    return rows.map(ledgerFromRecord).toList();
  }

  Future<StockLedgerEntity?> loadLedgerById(int id) async {
    final row = await (select(
      stockLedgerRecords,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : ledgerFromRecord(row);
  }

  /// First Ledger with this server id (table order).
  Future<StockLedgerEntity?> loadLedgerByServerId(String serverId) async {
    final rows = await (select(stockLedgerRecords)
          ..where((t) => t.serverId.equals(serverId))
          ..orderBy([(t) => OrderingTerm.asc(t.id)])
          ..limit(1))
        .get();
    return rows.isEmpty ? null : ledgerFromRecord(rows.first);
  }

  /// Stock ledger rows narrowed in SQL. Date bounds are inclusive and stored
  /// in whole seconds, so callers keep their exact date check.
  Future<List<StockLedgerEntity>> loadLedgerMatching({
    Set<LedgerTransactionType>? types,
    DateTime? from,
    DateTime? to,
    String? productId,
    String? productUniqueKey,
    String? batchId,
    String? referenceId,
    bool needingSync = false,
  }) async {
    final rows = await (select(stockLedgerRecords)
          ..where((t) {
            Expression<bool> match = const Constant(true);
            if (types != null) {
              match &= t.ledgerType.isIn([for (final x in types) x.index]);
            }
            if (from != null) {
              match &= t.transactionDate.isBiggerOrEqualValue(from);
            }
            if (to != null) {
              match &= t.transactionDate.isSmallerOrEqualValue(to);
            }
            if (productId != null) match &= t.productId.equals(productId);
            if (productUniqueKey != null) {
              match &= t.productUniqueKey.equals(productUniqueKey);
            }
            if (batchId != null) match &= t.batchId.equals(batchId);
            if (referenceId != null) match &= t.referenceId.equals(referenceId);
            if (needingSync) {
              match &= t.syncStatus.equals(LedgerSyncStatus.synced.index).not();
            }
            return match;
          })
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    return rows.map(ledgerFromRecord).toList();
  }

  /// Ledger rows already linked to any of [serverIds], in table order.
  Future<List<StockLedgerEntity>> loadLedgerByServerIds(
    List<String> serverIds,
  ) async {
    final found = <StockLedgerEntity>[];
    for (var i = 0; i < serverIds.length; i += 500) {
      final chunk = serverIds.skip(i).take(500);
      final rows = await (select(
        stockLedgerRecords,
      )..where((t) => t.serverId.isIn(chunk))).get();
      found.addAll(rows.map(ledgerFromRecord));
    }
    return found..sort((a, b) => a.id.compareTo(b.id));
  }

  Stream<List<StockLedgerEntity>> watchLedger() {
    return select(stockLedgerRecords).watch().map(
      (rows) => rows.map(ledgerFromRecord).toList(),
    );
  }

  Future<bool> deleteLedgerById(int id) {
    return (delete(stockLedgerRecords)..where((t) => t.id.equals(id)))
        .go()
        .then((count) => count > 0);
  }

  Future<void> clearLedger() => delete(stockLedgerRecords).go();

  Future<int> countLedger() async {
    final count = stockLedgerRecords.id.count();
    final query = selectOnly(stockLedgerRecords)..addColumns([count]);
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<int> saveBill(BillEntity entity) =>
      _save(billRecords, billCompanion(entity), (id) => entity.id = id);

  Future<List<BillEntity>> loadBills() async {
    final rows = await select(billRecords).get();
    return rows.map(billFromRecord).toList();
  }

  Future<BillEntity?> loadBillById(int id) async {
    final row = await (select(
      billRecords,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : billFromRecord(row);
  }

  /// First row with [serverId], matching the previous full-table scan order.
  Future<BillEntity?> loadBillByServerId(String serverId) async {
    final rows = await (select(billRecords)
          ..where((t) => t.serverId.equals(serverId))
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    if (rows.isEmpty) return null;
    return billFromRecord(rows.first);
  }

  /// Non-deleted bills, newest [createdAt] first.
  Future<List<BillEntity>> loadActiveBills() async {
    final query = select(billRecords)
      ..where((t) => t.syncStatus.equals(BillSyncStatus.deleted.index).not())
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]);
    final rows = await query.get();
    return rows.map(billFromRecord).toList();
  }

  /// Lines (JSON) of every non-deleted bill, newest [createdAt] first, without
  /// building the bills themselves.
  Future<List<String>> loadActiveBillLines() async {
    final query = selectOnly(billRecords)
      ..addColumns([billRecords.itemsJson])
      ..where(billRecords.syncStatus.equals(BillSyncStatus.deleted.index).not())
      ..orderBy([OrderingTerm.desc(billRecords.createdAt)]);
    final rows = await query.get();
    return [for (final row in rows) row.read(billRecords.itemsJson) ?? ''];
  }

  Future<int> countActiveBills() async {
    final count = billRecords.id.count();
    final query = selectOnly(billRecords)
      ..addColumns([count])
      ..where(billRecords.syncStatus.equals(BillSyncStatus.deleted.index).not());
    return (await query.getSingle()).read(count) ?? 0;
  }

  /// Bills whose status is not fully synced, including rows marked deleted.
  Future<List<BillEntity>> loadUnsyncedBills() async {
    final query = select(billRecords)
      ..where((t) => t.syncStatus.equals(BillSyncStatus.synced.index).not());
    final rows = await query.get();
    return rows.map(billFromRecord).toList();
  }

  Future<int> countUnsyncedBills() async {
    final count = billRecords.id.count();
    final query = selectOnly(billRecords)
      ..addColumns([count])
      ..where(billRecords.syncStatus.equals(BillSyncStatus.synced.index).not());
    return (await query.getSingle()).read(count) ?? 0;
  }

  /// Inclusive [start, end] on billDate, deleted bills excluded, newest first.
  /// Same predicate as the previous in-memory filter.
  Future<List<BillEntity>> loadBillsInDateRange(
    DateTime start,
    DateTime end,
  ) async {
    final query = select(billRecords)
      ..where(
        (t) =>
            t.syncStatus.equals(BillSyncStatus.deleted.index).not() &
            t.billDate.isBiggerOrEqualValue(start) &
            t.billDate.isSmallerOrEqualValue(end),
      )
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]);
    final rows = await query.get();
    return rows.map(billFromRecord).toList();
  }

  /// Bills created in the second [second]. More than one only when two devices
  /// billed at the same moment.
  Future<List<BillEntity>> loadBillsCreatedAt(DateTime second) async {
    final rows =
        await (select(billRecords)..where(
              (t) =>
                  t.syncStatus.equals(BillSyncStatus.deleted.index).not() &
                  t.createdAt.equals(second),
            ))
            .get();
    return rows.map(billFromRecord).toList();
  }

  /// In how many of the newest [maxBills] non-deleted bills since [since] each
  /// product name (lower case) was sold.
  /// Fully returned lines do not count. Counted in SQL, so no bill is decoded.
  Future<Map<String, int>> countBillsPerProductName(
    DateTime since, {
    int maxBills = 2000,
  }) async {
    final rows = await customSelect(
      '''
SELECT LOWER(TRIM(json_extract(line.value, '\$.productName'))) AS name,
       COUNT(DISTINCT b.id) AS bills
FROM (SELECT id, items_json FROM bills
      WHERE sync_status <> ? AND bill_date >= ?
      ORDER BY bill_date DESC LIMIT ?) b,
     json_each(CASE WHEN json_valid(b.items_json) THEN b.items_json
                    ELSE '[]' END) line
WHERE json_extract(line.value, '\$.quantity') >
      COALESCE(json_extract(line.value, '\$.returnedQuantity'), 0)
GROUP BY name''',
      variables: [
        Variable.withInt(BillSyncStatus.deleted.index),
        Variable.withDateTime(since),
        Variable.withInt(maxBills),
      ],
      readsFrom: {billRecords},
    ).get();
    final counts = <String, int>{};
    for (final row in rows) {
      final name = row.read<String?>('name')?.toLowerCase() ?? '';
      if (name.isEmpty) continue;
      counts[name] = (counts[name] ?? 0) + row.read<int>('bills');
    }
    return counts;
  }

  /// billDate or returnDate in the inclusive range. Deleted bills excluded.
  /// Non-deleted bills for any of [customerIds], newest [createdAt] first.
  Future<List<BillEntity>> loadBillsForCustomerKeys(
    Set<String> customerIds,
  ) async {
    if (customerIds.isEmpty) return const [];
    final query = select(billRecords)
      ..where(
        (t) =>
            t.customerId.isIn(customerIds) &
            t.syncStatus.equals(BillSyncStatus.deleted.index).not(),
      )
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]);
    final rows = await query.get();
    return rows.map(billFromRecord).toList();
  }

  /// billDate or returnDate in the inclusive range. Deleted bills excluded.
  Future<List<BillEntity>> loadBillsForGstPeriod(
    DateTime start,
    DateTime end,
  ) async {
    final query = select(billRecords)
      ..where((t) {
        final inBillDate =
            t.billDate.isBiggerOrEqualValue(start) &
            t.billDate.isSmallerOrEqualValue(end);
        final inReturnDate =
            t.returnDate.isNotNull() &
            t.returnDate.isBiggerOrEqualValue(start) &
            t.returnDate.isSmallerOrEqualValue(end);
        return t.syncStatus.equals(BillSyncStatus.deleted.index).not() &
            (inBillDate | inReturnDate);
      })
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]);
    final rows = await query.get();
    return rows.map(billFromRecord).toList();
  }

  /// Exclusive bounds match getTotalSales: billDate > start and billDate < end.
  Future<List<BillEntity>> loadActiveBillsExclusiveRange({
    DateTime? start,
    DateTime? end,
  }) async {
    final query = select(billRecords)
      ..where((t) {
        var expr = t.syncStatus.equals(BillSyncStatus.deleted.index).not();
        if (start != null) {
          expr = expr & t.billDate.isBiggerThanValue(start);
        }
        if (end != null) {
          expr = expr & t.billDate.isSmallerThanValue(end);
        }
        return expr;
      })
      ..orderBy([(t) => OrderingTerm.asc(t.id)]);
    final rows = await query.get();
    return rows.map(billFromRecord).toList();
  }

  Future<List<BillEntity>> loadBillsWithPendingAmount() async {
    final query = select(billRecords)
      ..where(
        (t) =>
            t.syncStatus.equals(BillSyncStatus.deleted.index).not() &
            t.pendingAmount.isBiggerThanValue(0),
      );
    final rows = await query.get();
    return rows.map(billFromRecord).toList();
  }

  Future<List<BillEntity>> loadPendingPaymentBills() async {
    final query = select(billRecords)
      ..where(
        (t) =>
            t.syncStatus.equals(BillSyncStatus.deleted.index).not() &
            (t.paymentStatus.equals(BillPaymentStatus.pending.index) |
                t.paymentStatus.equals(BillPaymentStatus.partiallyPaid.index)),
      )
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]);
    final rows = await query.get();
    return rows.map(billFromRecord).toList();
  }

  /// Bills with a balance due for any of [customerIds], filtered in SQL so only
  /// those rows are read and decoded (the database runs on the UI isolate).
  Future<List<BillEntity>> loadOpenBillsForCustomers(
    Set<String> customerIds,
  ) async {
    if (customerIds.isEmpty) return const [];
    final query = select(billRecords)
      ..where(
        (t) =>
            t.customerId.isIn(customerIds) &
            t.pendingAmount.isBiggerThanValue(0.009) &
            t.syncStatus.equals(BillSyncStatus.deleted.index).not(),
      );
    final rows = await query.get();
    return rows.map(billFromRecord).toList();
  }

  Stream<List<BillEntity>> watchBills() {
    final query = select(billRecords)
      ..where((t) => t.syncStatus.equals(BillSyncStatus.deleted.index).not());
    return query.watch().map((rows) => rows.map(billFromRecord).toList());
  }

  /// One bill, again after each change. Null once the row is gone.
  Stream<BillEntity?> watchBillById(int id) =>
      (select(billRecords)..where((t) => t.id.equals(id)))
          .watchSingleOrNull()
          .map((row) => row == null ? null : billFromRecord(row));

  Future<bool> deleteBillById(int id) {
    return (delete(billRecords)..where((t) => t.id.equals(id))).go().then(
      (count) => count > 0,
    );
  }

  Future<void> clearBills() => delete(billRecords).go();

  Future<int> countBills() async {
    final count = billRecords.id.count();
    final query = selectOnly(billRecords)..addColumns([count]);
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<int> saveEventOrder(EventOrderEntity entity) => _save(
    eventOrderRecords,
    eventOrderCompanion(entity),
    (id) => entity.id = id,
  );

  Future<List<EventOrderEntity>> loadEventOrders() async {
    final rows = await select(eventOrderRecords).get();
    return rows.map(eventOrderFromRecord).toList();
  }

  /// Orders still to be delivered, for reminders.
  Future<List<EventOrderEntity>> loadOrdersToRemind() async {
    final query = select(eventOrderRecords)
      ..where(
        (t) =>
            t.status.isIn([
              OrderStatus.delivered.index,
              OrderStatus.cancelled.index,
              OrderStatus.convertedToBill.index,
            ]).not() &
            t.syncStatus.equals(EventOrderSyncStatus.deleted.index).not(),
      );
    return (await query.get()).map(eventOrderFromRecord).toList();
  }

  /// Stock of every active product, counted like the dashboard low stock list:
  /// open batches, or the product's own stock when it has none.
  Future<List<StockItem>> loadStockItems() async {
    final batches = await customSelect(
      'SELECT product_id, SUM(quantity_remaining) AS stock '
      'FROM purchase_batches WHERE is_consumed = 0 AND sync_status <> ? '
      'GROUP BY product_id',
      variables: [Variable.withInt(BatchSyncStatus.deleted.index)],
      readsFrom: {purchaseBatchRecords},
    ).get();
    final stockById = {
      for (final row in batches)
        row.read<String>('product_id'): row.read<double>('stock'),
    };
    final p = productRecords;
    final query = selectOnly(p)
      ..addColumns([
        p.id,
        p.serverId,
        p.name,
        p.currentStock,
        p.unit,
        p.minStockLevel,
      ])
      ..where(
        p.isActive.equals(true) &
            p.syncStatus.equals(SyncStatus.deleted.index).not(),
      );
    return [
      for (final row in await query.get())
        () {
          final localId = row.read(p.id)!;
          final serverId = row.read(p.serverId);
          final stocks = [
            for (final id in {?serverId, '$localId', 'local_$localId'})
              ?stockById[id],
          ];
          return StockItem(
            key: serverId ?? 'local_$localId',
            oldKey: serverId == null ? null : 'local_$localId',
            name: row.read(p.name)!,
            stock: stocks.isEmpty
                ? row.read(p.currentStock)!
                : stocks.reduce((a, b) => a + b),
            unit: row.read(p.unit) ?? '',
            minLevel: row.read(p.minStockLevel),
          );
        }(),
    ];
  }

  /// Event orders with a balance due for any of [customerIds], filtered in SQL.
  Future<List<EventOrderEntity>> loadOpenEventOrdersForCustomers(
    Set<String> customerIds,
  ) async {
    if (customerIds.isEmpty) return const [];
    final query = select(eventOrderRecords)
      ..where(
        (t) =>
            t.customerId.isIn(customerIds) &
            t.remainingAmount.isBiggerThanValue(0.009) &
            t.syncStatus.equals(EventOrderSyncStatus.deleted.index).not(),
      );
    final rows = await query.get();
    return rows.map(eventOrderFromRecord).toList();
  }

  Future<EventOrderEntity?> loadEventOrderById(int id) async {
    final row = await (select(
      eventOrderRecords,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : eventOrderFromRecord(row);
  }

  /// First EventOrder with this server id (table order).
  Future<EventOrderEntity?> loadEventOrderByServerId(String serverId) async {
    final rows = await (select(eventOrderRecords)
          ..where((t) => t.serverId.equals(serverId))
          ..orderBy([(t) => OrderingTerm.asc(t.id)])
          ..limit(1))
        .get();
    return rows.isEmpty ? null : eventOrderFromRecord(rows.first);
  }

  Stream<List<EventOrderEntity>> watchEventOrders() {
    return select(eventOrderRecords).watch().map(
      (rows) => rows.map(eventOrderFromRecord).toList(),
    );
  }

  Future<bool> deleteEventOrderById(int id) {
    return (delete(eventOrderRecords)..where((t) => t.id.equals(id))).go().then(
      (count) => count > 0,
    );
  }

  Future<int> deleteEventOrdersByIds(List<int> ids) {
    if (ids.isEmpty) return Future.value(0);
    return (delete(eventOrderRecords)..where((t) => t.id.isIn(ids))).go();
  }

  Future<void> clearEventOrders() => delete(eventOrderRecords).go();

  Future<int> countEventOrders() async {
    final count = eventOrderRecords.id.count();
    final query = selectOnly(eventOrderRecords)..addColumns([count]);
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<int> saveQuotation(QuotationEntity entity) => _save(
    quotationRecords,
    quotationCompanion(entity),
    (id) => entity.id = id,
  );

  Future<List<QuotationEntity>> loadQuotations() async {
    final rows = await select(quotationRecords).get();
    return rows.map(quotationFromRecord).toList();
  }

  Stream<List<QuotationEntity>> watchQuotations() {
    return select(quotationRecords).watch().map(
      (rows) => rows.map(quotationFromRecord).toList(),
    );
  }

  Future<bool> deleteQuotationById(int id) {
    return (delete(quotationRecords)..where((t) => t.id.equals(id))).go().then(
      (count) => count > 0,
    );
  }

  Future<void> clearQuotations() => delete(quotationRecords).go();

  Future<int> countQuotations() async {
    final count = quotationRecords.id.count();
    final query = selectOnly(quotationRecords)..addColumns([count]);
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<int> saveExpense(ExpenseEntity entity) =>
      _save(expenseRecords, expenseCompanion(entity), (id) => entity.id = id);

  Future<List<ExpenseEntity>> loadExpenses() async {
    final rows = await select(expenseRecords).get();
    return rows.map(expenseFromRecord).toList();
  }

  Future<ExpenseEntity?> loadExpenseById(int id) async {
    final row = await (select(
      expenseRecords,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : expenseFromRecord(row);
  }

  Future<ExpenseEntity?> loadExpenseByServerId(String serverId) async {
    final rows = await (select(expenseRecords)
          ..where((t) => t.serverId.equals(serverId))
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    if (rows.isEmpty) return null;
    return expenseFromRecord(rows.first);
  }

  Future<List<ExpenseEntity>> loadActiveExpenses() async {
    final query = select(expenseRecords)
      ..where(
        (t) => t.syncStatus.equals(ExpenseSyncStatus.deleted.index).not(),
      )
      ..orderBy([(t) => OrderingTerm.asc(t.id)]);
    final rows = await query.get();
    return rows.map(expenseFromRecord).toList();
  }

  Future<List<ExpenseEntity>> loadExpensesByCategory(int category) async {
    final query = select(expenseRecords)
      ..where(
        (t) =>
            t.category.equals(category) &
            t.syncStatus.equals(ExpenseSyncStatus.deleted.index).not(),
      );
    final rows = await query.get();
    return rows.map(expenseFromRecord).toList();
  }

  Future<List<ExpenseEntity>> loadExpensesNeedingSync() async {
    final query = select(expenseRecords)
      ..where((t) => t.syncStatus.equals(ExpenseSyncStatus.synced.index).not());
    final rows = await query.get();
    return rows.map(expenseFromRecord).toList();
  }

  Future<int> countActiveExpenses() async {
    final count = expenseRecords.id.count();
    final query = selectOnly(expenseRecords)
      ..addColumns([count])
      ..where(
        expenseRecords.syncStatus.equals(ExpenseSyncStatus.deleted.index).not(),
      );
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<int> countExpensesNeedingSync() async {
    final count = expenseRecords.id.count();
    final query = selectOnly(expenseRecords)
      ..addColumns([count])
      ..where(
        expenseRecords.syncStatus.equals(ExpenseSyncStatus.synced.index).not(),
      );
    return (await query.getSingle()).read(count) ?? 0;
  }

  /// Non-deleted expenses whose date is in the inclusive range.
  Future<List<ExpenseEntity>> loadExpensesInDateRange(
    DateTime start,
    DateTime end,
  ) async {
    final query = select(expenseRecords)
      ..where(
        (t) =>
            t.syncStatus.equals(ExpenseSyncStatus.deleted.index).not() &
            t.expenseDate.isBiggerOrEqualValue(start) &
            t.expenseDate.isSmallerOrEqualValue(end),
      )
      ..orderBy([(t) => OrderingTerm.asc(t.id)]);
    final rows = await query.get();
    return rows.map(expenseFromRecord).toList();
  }

  Stream<List<ExpenseEntity>> watchExpenses() {
    return select(expenseRecords).watch().map(
      (rows) => rows.map(expenseFromRecord).toList(),
    );
  }

  Future<bool> deleteExpenseById(int id) {
    return (delete(expenseRecords)..where((t) => t.id.equals(id))).go().then(
      (count) => count > 0,
    );
  }

  Future<void> clearExpenses() => delete(expenseRecords).go();

  Future<int> countExpenses() async {
    final count = expenseRecords.id.count();
    final query = selectOnly(expenseRecords)..addColumns([count]);
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<int> saveSalarySlip(SalarySlipEntity entity) => _save(
        salarySlipRecords,
        salarySlipCompanion(entity),
        (id) => entity.id = id,
      );

  Future<List<SalarySlipEntity>> loadSalarySlips() async {
    final rows = await select(salarySlipRecords).get();
    return rows.map(salarySlipFromRecord).toList();
  }

  Future<SalarySlipEntity?> loadSalarySlipById(int id) async {
    final row = await (select(
      salarySlipRecords,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : salarySlipFromRecord(row);
  }

  Future<SalarySlipEntity?> loadSalarySlipByServerId(String serverId) async {
    final rows = await (select(salarySlipRecords)
          ..where((t) => t.serverId.equals(serverId))
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    if (rows.isEmpty) return null;
    return salarySlipFromRecord(rows.first);
  }

  /// Non-deleted slips whose year/month key is in the inclusive range.
  Future<List<SalarySlipEntity>> loadSalarySlipsInPeriod(
    int startKey,
    int endKey,
  ) async {
    final startYear = startKey ~/ 100;
    final startMonth = startKey % 100;
    final endYear = endKey ~/ 100;
    final endMonth = endKey % 100;
    final query = select(salarySlipRecords)
      ..where((t) {
        final afterStart =
            t.periodYear.isBiggerThanValue(startYear) |
            (t.periodYear.equals(startYear) &
                t.periodMonth.isBiggerOrEqualValue(startMonth));
        final beforeEnd =
            t.periodYear.isSmallerThanValue(endYear) |
            (t.periodYear.equals(endYear) &
                t.periodMonth.isSmallerOrEqualValue(endMonth));
        return t.syncStatus.equals(SalarySlipSyncStatus.deleted.index).not() &
            afterStart &
            beforeEnd;
      });
    final rows = await query.get();
    return rows.map(salarySlipFromRecord).toList();
  }

  Stream<List<SalarySlipEntity>> watchSalarySlips() {
    return select(salarySlipRecords).watch().map(
      (rows) => rows.map(salarySlipFromRecord).toList(),
    );
  }

  Future<bool> deleteSalarySlipById(int id) {
    return (delete(salarySlipRecords)..where((t) => t.id.equals(id)))
        .go()
        .then((count) => count > 0);
  }

  Future<void> clearSalarySlips() => delete(salarySlipRecords).go();

  Future<int> countSalarySlips() async {
    final count = salarySlipRecords.id.count();
    final query = selectOnly(salarySlipRecords)..addColumns([count]);
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<int> saveShopImage(ShopImageCacheEntity entity) => _save(
    shopImageRecords,
    shopImageCompanion(entity),
    (id) => entity.id = id,
  );

  Future<List<ShopImageCacheEntity>> loadShopImages() async {
    final rows = await select(shopImageRecords).get();
    return rows.map(shopImageFromRecord).toList();
  }

  Stream<List<ShopImageCacheEntity>> watchShopImages() {
    return select(shopImageRecords).watch().map(
      (rows) => rows.map(shopImageFromRecord).toList(),
    );
  }

  Future<bool> deleteShopImageById(int id) {
    return (delete(shopImageRecords)..where((t) => t.id.equals(id))).go().then(
      (count) => count > 0,
    );
  }

  Future<int> deleteAllShopImages() => delete(shopImageRecords).go();

  Future<void> clearShopImages() => delete(shopImageRecords).go();

  Future<int> saveTransaction(CustomerTransactionEntity entity) => _save(
    customerTransactionRecords,
    transactionCompanion(entity),
    (id) => entity.id = id,
  );

  Future<List<CustomerTransactionEntity>> loadTransactions() async {
    final rows = await select(customerTransactionRecords).get();
    return rows.map(transactionFromRecord).toList();
  }

  /// Non-deleted ledger rows for any of [customerIds].
  Future<List<CustomerTransactionEntity>> loadTransactionsForCustomerKeys(
    Set<String> customerIds, {
    DateTime? start,
    DateTime? end,
  }) async {
    if (customerIds.isEmpty) return const [];
    final query = select(customerTransactionRecords)
      ..where((t) {
        var expr =
            t.customerId.isIn(customerIds) &
            t.syncStatus.equals(TransactionSyncStatus.deleted.index).not();
        if (start != null) {
          expr = expr & t.transactionDate.isBiggerOrEqualValue(start);
        }
        if (end != null) {
          expr = expr & t.transactionDate.isSmallerOrEqualValue(end);
        }
        return expr;
      })
      ..orderBy([(t) => OrderingTerm.asc(t.id)]);
    final rows = await query.get();
    return rows.map(transactionFromRecord).toList();
  }

  /// Non-deleted rows whose reference id is one of [referenceIds].
  Future<List<CustomerTransactionEntity>> loadTransactionsByReferenceIds(
    Set<String> referenceIds,
  ) async {
    if (referenceIds.isEmpty) return const [];
    final query = select(customerTransactionRecords)
      ..where(
        (t) =>
            t.referenceId.isIn(referenceIds) &
            t.syncStatus.equals(TransactionSyncStatus.deleted.index).not(),
      )
      ..orderBy([(t) => OrderingTerm.asc(t.id)]);
    final rows = await query.get();
    return rows.map(transactionFromRecord).toList();
  }

  /// Highest local id, 0 when there are no rows.
  Future<int> newestTransactionId() async {
    final newest = customerTransactionRecords.id.max();
    final query = selectOnly(customerTransactionRecords)..addColumns([newest]);
    return (await query.getSingle()).read(newest) ?? 0;
  }

  /// New local rows with no server id, used to link a pulled cloud txn.
  Future<List<CustomerTransactionEntity>> loadUnsyncedTwinCandidates(
    Set<String> customerIds,
  ) async {
    if (customerIds.isEmpty) return const [];
    final query = select(customerTransactionRecords)
      ..where(
        (t) =>
            t.customerId.isIn(customerIds) &
            t.syncStatus.equals(TransactionSyncStatus.newRecord.index) &
            t.serverId.isNull(),
      )
      ..orderBy([(t) => OrderingTerm.asc(t.id)]);
    final rows = await query.get();
    return rows.map(transactionFromRecord).toList();
  }

  Future<CustomerTransactionEntity?> loadTransactionById(int id) async {
    final row = await (select(
      customerTransactionRecords,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : transactionFromRecord(row);
  }

  /// First row with [serverId], matching the previous full-table scan.
  Future<CustomerTransactionEntity?> loadTransactionByServerId(
    String serverId,
  ) async {
    final rows = await (select(customerTransactionRecords)
          ..where((t) => t.serverId.equals(serverId))
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    if (rows.isEmpty) return null;
    return transactionFromRecord(rows.first);
  }

  Future<List<CustomerTransactionEntity>> loadActiveTransactions() async {
    final query = select(customerTransactionRecords)
      ..where(
        (t) => t.syncStatus.equals(TransactionSyncStatus.deleted.index).not(),
      )
      ..orderBy([(t) => OrderingTerm.asc(t.id)]);
    final rows = await query.get();
    return rows.map(transactionFromRecord).toList();
  }

  Future<List<CustomerTransactionEntity>> loadTransactionsNeedingPush() async {
    final query = select(customerTransactionRecords)
      ..where(
        (t) => t.syncStatus.equals(TransactionSyncStatus.synced.index).not(),
      );
    final rows = await query.get();
    return rows.map(transactionFromRecord).toList();
  }

  Future<int> countActiveTransactions() async {
    final count = customerTransactionRecords.id.count();
    final query = selectOnly(customerTransactionRecords)
      ..addColumns([count])
      ..where(
        customerTransactionRecords.syncStatus
            .equals(TransactionSyncStatus.deleted.index)
            .not(),
      );
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<int> countUnsyncedTransactions() async {
    final count = customerTransactionRecords.id.count();
    final query = selectOnly(customerTransactionRecords)
      ..addColumns([count])
      ..where(
        customerTransactionRecords.syncStatus
            .equals(TransactionSyncStatus.synced.index)
            .not(),
      );
    return (await query.getSingle()).read(count) ?? 0;
  }

  /// Payment rows in the inclusive date range, excluding deleted rows.
  /// Callers still apply the same amount > 0 rule as the dashboard.
  Future<List<CustomerTransactionEntity>> loadPaymentsInDateRange(
    DateTime start,
    DateTime end,
  ) async {
    final query = select(customerTransactionRecords)
      ..where(
        (t) =>
            t.syncStatus.equals(TransactionSyncStatus.deleted.index).not() &
            t.transactionType.equals(TransactionType.payment.index) &
            t.transactionDate.isBiggerOrEqualValue(start) &
            t.transactionDate.isSmallerOrEqualValue(end),
      )
      ..orderBy([(t) => OrderingTerm.asc(t.id)]);
    final rows = await query.get();
    return rows.map(transactionFromRecord).toList();
  }

  Stream<List<CustomerTransactionEntity>> watchTransactions() {
    return select(customerTransactionRecords).watch().map(
      (rows) => rows.map(transactionFromRecord).toList(),
    );
  }

  Future<bool> deleteTransactionById(int id) {
    return (delete(customerTransactionRecords)..where((t) => t.id.equals(id)))
        .go()
        .then((count) => count > 0);
  }

  Future<void> clearTransactions() => delete(customerTransactionRecords).go();

  Future<int> countTransactions() async {
    final count = customerTransactionRecords.id.count();
    final query = selectOnly(customerTransactionRecords)..addColumns([count]);
    return (await query.getSingle()).read(count) ?? 0;
  }

  Future<int> saveSupplierTransaction(SupplierTransactionEntity entity) =>
      _save(
        supplierTransactionRecords,
        supplierTransactionCompanion(entity),
        (id) => entity.id = id,
      );

  Future<List<SupplierTransactionEntity>> loadSupplierTransactions() async {
    final rows = await select(supplierTransactionRecords).get();
    return rows.map(supplierTransactionFromRecord).toList();
  }

  Future<SupplierTransactionEntity?> loadSupplierTransactionById(int id) async {
    final row = await (select(
      supplierTransactionRecords,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : supplierTransactionFromRecord(row);
  }

  Stream<List<SupplierTransactionEntity>> watchSupplierTransactions() {
    return select(supplierTransactionRecords).watch().map(
      (rows) => rows.map(supplierTransactionFromRecord).toList(),
    );
  }

  Future<bool> deleteSupplierTransactionById(int id) {
    return (delete(supplierTransactionRecords)..where((t) => t.id.equals(id)))
        .go()
        .then((count) => count > 0);
  }

  Future<void> clearSupplierTransactions() =>
      delete(supplierTransactionRecords).go();

  Future<int> _save<T extends Table, D>(
    TableInfo<T, D> table,
    Insertable<D> companion,
    void Function(int id) assignId,
  ) async {
    final insertedId = await into(table).insertOnConflictUpdate(companion);
    // When an existing row is updated, SQLite reports the id of the last
    // INSERT, which belongs to some other row. Keep the row's own id, so
    // saving the same object again cannot overwrite a different record.
    final ownId = companion.toColumns(false)['id'];
    final id = ownId is Variable<int> ? ownId.value ?? insertedId : insertedId;
    assignId(id);
    return id;
  }
}
