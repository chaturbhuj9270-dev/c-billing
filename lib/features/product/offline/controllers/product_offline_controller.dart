import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import '../../../../core/database/app_database.dart';
import '../../../../core/database/import_index.dart';
import '../../../../core/database/local_import.dart';
import '../../../../core/database/local_store.dart';
import '../../../../core/services/local_database.dart';
import '../../../../core/services/purchase_settings_service.dart';
import '../../../../core/services/purchase_unit_link.dart';
import '../../../../core/services/unit_catalog_service.dart' show ProductUomConversion;
import '../../../../core/services/unit_chain.dart';
import '../../../../core/utils/list_ordering.dart';
import '../../../../core/utils/qty.dart';
import '../../../../core/services/sync_sent_check.dart';
import '../../../inventory_management/offline/controllers/purchase_batch_offline_controller.dart';
import '../entities/product_entity.dart';

// Helper to parse DateTime from Firestore Timestamp or ISO8601 string
DateTime? _parseDateTime(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

// Controller for handling offline-first Product CRUD operations All UI reads should go through this controller (never directly from API) Key features: - Immediate local saves (no...
class ProductOfflineController extends ChangeNotifier {
  static ProductOfflineController? _instance;

  AppDatabase get _db => LocalDatabase.instance.db;

  ProductOfflineController._();

  static ProductOfflineController get instance {
    _instance ??= ProductOfflineController._();
    return _instance!;
  }

  List<ProductEntity> _byName(Iterable<ProductEntity> products) {
    final list = products.toList();
    list.sort((a, b) => a.name.compareTo(b.name));
    return list;
  }

  /// Newest product first for browse/list; search keeps name order via [_byName].
  List<ProductEntity> _newestFirst(Iterable<ProductEntity> products) {
    final list = products.toList();
    list.sort(
      (a, b) => ListOrdering.newestCreatedFirst(
        a.createdAt,
        b.createdAt,
        tieBreak: () => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      ),
    );
    return list;
  }

  Future<ProductEntity?> _findById(int id) => _db.loadProductById(id);

  Future<ProductEntity?> findDuplicateProduct(
    String name,
    String companyName, {
    String? size,
    String? color,
  }) async {
    final normalizedName = name.trim().toLowerCase();
    final normalizedCompany = companyName.trim().toLowerCase();
    final normalizedSize = (size ?? '').trim().toLowerCase();
    final normalizedColor = (color ?? '').trim().toLowerCase();

    for (final product in await _db.loadProducts()) {
      if (product.syncStatus == SyncStatus.deleted) continue;
      if (product.name.trim().toLowerCase() == normalizedName &&
          product.companyName.trim().toLowerCase() == normalizedCompany &&
          (product.size ?? '').trim().toLowerCase() == normalizedSize &&
          (product.color ?? '').trim().toLowerCase() == normalizedColor) {
        return product;
      }
    }
    return null;
  }

  Future<int> _getNextIndexNo() async => await _db.maxProductIndexNo() + 1;

  Future<ProductEntity> addProduct({
    int indexNo = 0,
    required String name,
    String companyName = '',
    String category = '',
    String? barcode,
    required double purchasePrice,
    required double salesPrice,
    double currentStock = 0,
    String? unit,
    bool isActive = true,
    String? description,
    String? imageUrl,
    int? minStockLevel,
    bool skipDuplicateCheck = false,
    String? defaultSupplierId,
    String? defaultSupplierName,
    double cgstPercent = 0.0,
    double sgstPercent = 0.0,
    String? hsnCode,
    bool? purchaseTaxInclusive,
    bool? saleTaxInclusive,
    String? customFieldsJson,
    String? size,
    String? color,
    double? mrp,
    String? composition,
    String? drugSchedule,
    String? storageLocation,
    String? packUnit,
    int unitsPerPack = 1,
    double? packSalesPrice,
    String? innerUnit,
    int? innerUnitsPerPack,
    double? baseQtyPerInner,
    String? defaultPurchaseUnit,
    String? defaultSalesUnit,
    String? uomConversionsJson,
  }) async {
    debugPrint('[ProductOffline] Adding product: $name');

    if (!skipDuplicateCheck) {
      final existingProduct = await findDuplicateProduct(
        name,
        companyName,
        size: size,
        color: color,
      );
      if (existingProduct != null) {
        debugPrint(
          '[ProductOffline] Duplicate product found: ${existingProduct.name} (${existingProduct.companyName})',
        );
        throw Exception(
          'Product "${name.trim()}" ${companyName.isNotEmpty ? "from $companyName " : ""}already exists',
        );
      }
    }

    final effectiveIndexNo = indexNo > 0 ? indexNo : await _getNextIndexNo();
    debugPrint('[ProductOffline] Assigned product code: $effectiveIndexNo');

    final product = ProductEntity.create(
      indexNo: effectiveIndexNo,
      name: name,
      companyName: companyName,
      category: category,
      barcode: barcode,
      purchasePrice: purchasePrice,
      salesPrice: salesPrice,
      currentStock: currentStock,
      unit: unit,
      isActive: isActive,
      syncStatus: SyncStatus.newRecord,
      description: description,
      imageUrl: imageUrl,
      minStockLevel: minStockLevel,
      defaultSupplierId: defaultSupplierId,
      defaultSupplierName: defaultSupplierName,
      cgstPercent: cgstPercent,
      sgstPercent: sgstPercent,
      hsnCode: hsnCode,
      purchaseTaxInclusive: purchaseTaxInclusive,
      saleTaxInclusive: saleTaxInclusive,
      customFieldsJson: customFieldsJson,
      size: size,
      color: color,
      mrp: mrp,
      composition: composition,
      drugSchedule: drugSchedule,
      storageLocation: storageLocation,
      packUnit: packUnit,
      unitsPerPack: unitsPerPack < 1 ? 1 : unitsPerPack,
      packSalesPrice: packSalesPrice,
      innerUnit: innerUnit,
      innerUnitsPerPack: innerUnitsPerPack,
      baseQtyPerInner: baseQtyPerInner,
      defaultPurchaseUnit: defaultPurchaseUnit,
      defaultSalesUnit: defaultSalesUnit,
      uomConversionsJson: uomConversionsJson,
    );

    await _db.saveProduct(product);

    // Opening stock without a purchase: create a FIFO batch so sale/Availability
    // see the same qty as product.currentStock (existing PurchaseBatch helper).
    if (Qty.isPositive(currentStock)) {
      try {
        await PurchaseBatchOfflineController.instance
            .ensureOpeningStockBatchForProduct(product);
      } catch (e) {
        debugPrint(
          '[ProductOffline] Opening stock batch skipped for ${product.id}: $e',
        );
      }
    }

    debugPrint('[ProductOffline] Product saved with ID: ${product.id}');
    notifyListeners();
    return product;
  }

  Future<List<ProductEntity>> getAllProducts() async {
    return _newestFirst(
      (await _db.loadProducts()).where(
        (product) => product.syncStatus != SyncStatus.deleted,
      ),
    );
  }

  /// Purchase price per product id (server id and `local_` id), for every
  /// product that is not deleted. Reads just those columns.
  Future<Map<String, double>> getPurchasePricesById() async {
    final prices = <String, double>{};
    for (final row in await _db.loadProductPurchasePrices()) {
      final serverId = row.serverId;
      // Rows come newest first and an older one wins, as in a loop over
      // [getAllProducts].
      if (serverId != null) prices[serverId] = row.price;
      prices['local_${row.id}'] = row.price;
    }
    return prices;
  }

  /// Fires after every saved change to products, without reading them.
  Stream<void> get productChanges =>
      _db.tableUpdates(TableUpdateQuery.onTable(_db.productRecords));

  Stream<List<ProductEntity>> watchAllProducts() {
    return _db.watchProducts().map(
      (rows) => _newestFirst(
        rows.where((product) => product.syncStatus != SyncStatus.deleted),
      ),
    );
  }

  Future<ProductEntity?> getProductById(int id) => _findById(id);

  Future<ProductEntity?> getProductByServerId(String serverId) =>
      _db.loadProductByServerId(serverId);

  Future<ProductEntity?> getProductByBarcode(String barcode) async {
    final needle = barcode.trim();
    if (needle.isEmpty) return null;
    final needleLower = needle.toLowerCase();

    ProductEntity? exact;
    ProductEntity? caseInsensitive;
    for (final product in await _db.loadProductsWithBarcode()) {
      if (product.syncStatus == SyncStatus.deleted) continue;
      final stored = (product.barcode ?? '').trim();
      if (stored.isEmpty) continue;
      if (stored == needle) {
        exact = product;
        break;
      }
      if (caseInsensitive == null && stored.toLowerCase() == needleLower) {
        caseInsensitive = product;
      }
    }
    return exact ?? caseInsensitive;
  }

  Future<ProductEntity?> getProductByIndexNo(int indexNo) async {
    for (final product in await _db.loadProducts()) {
      if (product.indexNo == indexNo &&
          product.syncStatus != SyncStatus.deleted) {
        return product;
      }
    }
    return null;
  }

  Future<List<ProductEntity>> searchByName(String query) async {
    if (query.isEmpty) return getAllProducts();
    final needle = query.toLowerCase();
    return _byName(
      (await _db.loadProducts()).where(
        (product) =>
            product.syncStatus != SyncStatus.deleted &&
            product.name.toLowerCase().contains(needle),
      ),
    );
  }

  Future<List<ProductEntity>> searchProducts(String query) async {
    if (query.isEmpty) return getAllProducts();
    final needle = query.toLowerCase();
    return _byName(
      (await _db.loadProducts()).where((product) {
        if (product.syncStatus == SyncStatus.deleted) return false;
        final barcode = product.barcode ?? '';
        return product.name.toLowerCase().contains(needle) ||
            barcode.contains(query);
      }),
    );
  }

  Future<List<ProductEntity>> getProductsByCategory(String category) async {
    return _byName(
      (await _db.loadProducts()).where(
        (product) =>
            product.syncStatus != SyncStatus.deleted &&
            product.category == category,
      ),
    );
  }

  Future<List<ProductEntity>> getLowStockProducts() async {
    final products = await getAllProducts();
    return products.where((product) {
      if (product.minStockLevel == null) return false;
      return product.currentStock <= product.minStockLevel!;
    }).toList();
  }

  Future<ProductEntity?> updateProduct({
    required int id,
    int? indexNo,
    String? name,
    String? companyName,
    String? category,
    String? barcode,
    double? purchasePrice,
    double? salesPrice,
    double? currentStock,
    String? unit,
    bool? isActive,
    String? description,
    String? imageUrl,
    int? minStockLevel,
    double? cgstPercent,
    double? sgstPercent,
    String? hsnCode,
    bool? purchaseTaxInclusive,
    bool? saleTaxInclusive,
    bool clearPurchaseTaxInclusive = false,
    bool clearSaleTaxInclusive = false,
    String? customFieldsJson,
    String? size,
    String? color,
    double? mrp,
    String? composition,
    String? drugSchedule,
    String? storageLocation,
    String? packUnit,
    int? unitsPerPack,
    double? packSalesPrice,
    String? innerUnit,
    int? innerUnitsPerPack,
    double? baseQtyPerInner,
    String? defaultPurchaseUnit,
    String? defaultSalesUnit,
    String? uomConversionsJson,
    bool updateVariantFields = false,
    /// With [updateVariantFields]: the caller only knows the pack (a purchase),
    /// so size/colour/MRP/medical fields and other unit settings are kept.
    bool packFieldsOnly = false,
    /// Nested levels from the purchase form; null = keep the saved ones.
    List<ProductUomConversion>? unitLevels,
    /// Sale prices of the saved nested levels (edit purchase), by unit name.
    Map<String, double?> levelSalesPrices = const {},
    /// Bought in one unit, sold in another: remembers both units. With a new
    /// [unit] on a product that has no stock, its old pack settings go away.
    PurchaseUnitLink? purchaseLink,
    /// When true, assign [storageLocation] even if null (clears compartment).
    bool updateStorageLocation = false,
    /// When true, assign [drugSchedule] even if null (no schedule).
    bool updateDrugSchedule = false,
    bool clearUnit = false,
    bool clearDescription = false,
    bool clearMinStockLevel = false,
  }) async {
    final existing = await _findById(id);
    if (existing == null) {
      debugPrint('[ProductOffline] Product not found: $id');
      return null;
    }

    final SyncStatus newSyncStatus;
    switch (existing.syncStatus) {
      case SyncStatus.newRecord:
        newSyncStatus = SyncStatus.newRecord;
        break;
      case SyncStatus.synced:
      case SyncStatus.updated:
        newSyncStatus = SyncStatus.updated;
        break;
      case SyncStatus.deleted:
        newSyncStatus = SyncStatus.deleted;
        break;
    }

    final updated = existing.copyWith(
      indexNo: indexNo,
      name: name,
      companyName: companyName,
      category: category,
      barcode: barcode,
      purchasePrice: purchasePrice,
      salesPrice: salesPrice,
      currentStock: currentStock,
      unit: unit,
      isActive: isActive,
      description: description,
      imageUrl: imageUrl,
      minStockLevel: minStockLevel,
      clearUnit: clearUnit,
      clearDescription: clearDescription,
      clearMinStockLevel: clearMinStockLevel,
      cgstPercent: cgstPercent,
      sgstPercent: sgstPercent,
      hsnCode: hsnCode,
      purchaseTaxInclusive: purchaseTaxInclusive,
      saleTaxInclusive: saleTaxInclusive,
      clearPurchaseTaxInclusive: clearPurchaseTaxInclusive,
      clearSaleTaxInclusive: clearSaleTaxInclusive,
      customFieldsJson: customFieldsJson,
      syncStatus: newSyncStatus,
      updatedAt: DateTime.now(),
    );
    // Assign vertical fields directly so empty values can clear previous data
    // (copyWith treats null as "keep existing").
    if (updateVariantFields && packFieldsOnly) {
      final units = (unitsPerPack == null || unitsPerPack < 1)
          ? 1
          : unitsPerPack;
      final merged = UnitChain.mergeAfterPurchase(
        oldStockUnit: existing.unit,
        oldPackUnit: existing.packUnit,
        oldInnerUnit: existing.innerUnit,
        oldBaseQtyPerInner: existing.baseQtyPerInner,
        oldDefaultPurchaseUnit: existing.defaultPurchaseUnit,
        oldDefaultSalesUnit: existing.defaultSalesUnit,
        oldUomConversionsJson: existing.uomConversionsJson,
        stockUnit: unit,
        packUnit: packUnit,
        unitsPerPack: units,
        innerUnit: innerUnit,
        innerUnitsPerPack: innerUnitsPerPack,
        baseQtyPerInner: baseQtyPerInner,
        levels: unitLevels,
        levelSalesPrices: levelSalesPrices,
        defaultSalesUnit: defaultSalesUnit,
      );
      updated.unit = unit;
      updated.packUnit = packUnit;
      updated.unitsPerPack = units;
      updated.packSalesPrice = packSalesPrice;
      updated.innerUnit = merged.innerUnit;
      updated.innerUnitsPerPack = merged.innerUnitsPerPack;
      updated.baseQtyPerInner = merged.baseQtyPerInner;
      updated.defaultPurchaseUnit = merged.defaultPurchaseUnit;
      updated.defaultSalesUnit = merged.defaultSalesUnit;
      updated.uomConversionsJson = merged.uomConversionsJson;
    } else if (updateVariantFields) {
      updated.size = size;
      updated.color = color;
      updated.mrp = mrp;
      updated.composition = composition;
      updated.drugSchedule = drugSchedule;
      updated.unit = unit;
      updated.packUnit = packUnit;
      updated.unitsPerPack =
          (unitsPerPack == null || unitsPerPack < 1) ? 1 : unitsPerPack;
      updated.packSalesPrice = packSalesPrice;
      updated.innerUnit = innerUnit;
      updated.innerUnitsPerPack = innerUnitsPerPack;
      updated.baseQtyPerInner = baseQtyPerInner;
      updated.defaultPurchaseUnit = defaultPurchaseUnit;
      updated.defaultSalesUnit = defaultSalesUnit;
      updated.uomConversionsJson = uomConversionsJson;
    }
    if (updateDrugSchedule) updated.drugSchedule = drugSchedule;
    if (purchaseLink != null) {
      final newStockUnit = !updateVariantFields &&
          (existing.unit ?? '').trim().isNotEmpty &&
          !PurchaseSettingsService.unitNamesMatch(
            existing.unit!,
            updated.unit ?? '',
          );
      final linked = purchaseLink.applyTo(
        oldStockUnit: existing.unit,
        stockUnit: updated.unit ?? '',
        defaultPurchaseUnit: updated.defaultPurchaseUnit,
        uomConversionsJson: newStockUnit ? null : updated.uomConversionsJson,
      );
      if (newStockUnit) {
        updated.packUnit = null;
        updated.unitsPerPack = 1;
        updated.packSalesPrice = null;
        updated.innerUnit = null;
        updated.innerUnitsPerPack = null;
        updated.baseQtyPerInner = null;
        updated.defaultSalesUnit = null;
      }
      updated.defaultPurchaseUnit = linked.defaultPurchaseUnit;
      updated.uomConversionsJson = linked.uomConversionsJson;
    }
    // Compartment is opt-in: product edit / pack updates must not wipe a
    // medical storageLocation unless the caller asked to update it.
    if (updateStorageLocation) {
      updated.storageLocation = storageLocation;
    }

    await _db.saveProduct(updated);

    debugPrint(
      '[ProductOffline] Product updated: ${updated.id}, syncStatus: ${updated.syncStatus}',
    );
    notifyListeners();
    return updated;
  }

  Future<ProductEntity?> updateStock(int id, double newQuantity) async {
    return updateProduct(id: id, currentStock: newQuantity);
  }

  Future<ProductEntity?> adjustStock(int id, double adjustment) async {
    final existing = await _findById(id);
    if (existing == null) return null;

    // Never allow negative stock from adjustments (billing / corrections).
    final newQuantity =
        (existing.currentStock + adjustment).clamp(0.0, double.maxFinite);
    return updateProduct(id: id, currentStock: newQuantity);
  }

  Future<ProductEntity?> decrementStock(
    String productServerId,
    double quantity,
  ) async {
    final existing = await getProductByServerId(productServerId);

    if (existing == null) {
      debugPrint(
        '[ProductOffline] Cannot decrement stock: product not found with serverId: $productServerId',
      );
      return null;
    }

    final newQuantity =
        (existing.currentStock - quantity).clamp(0.0, double.maxFinite);
    debugPrint(
      '[ProductOffline] Decrementing stock for ${existing.name}: ${existing.currentStock} - $quantity = $newQuantity',
    );
    return updateProduct(id: existing.id, currentStock: newQuantity);
  }

  Future<ProductEntity?> incrementStock(
    String productServerId,
    double quantity,
  ) async {
    final existing = await getProductByServerId(productServerId);

    if (existing == null) {
      debugPrint(
        '[ProductOffline] Cannot increment stock: product not found with serverId: $productServerId',
      );
      return null;
    }

    final newQuantity = existing.currentStock + quantity;
    debugPrint(
      '[ProductOffline] Incrementing stock for ${existing.name}: ${existing.currentStock} + $quantity = $newQuantity',
    );
    return updateProduct(id: existing.id, currentStock: newQuantity);
  }

  Future<void> deleteProduct(int id) async {
    final existing = await _findById(id);
    if (existing == null) return;

    // Always kept until the next sync, also when it was never synced: its
    // first upload may be running, and then the server copy must go too.
    debugPrint('[ProductOffline] Soft deleting product: $id');
    final updated = existing.copyWith(
      syncStatus: SyncStatus.deleted,
      updatedAt: DateTime.now(),
    );
    await _db.saveProduct(updated);

    notifyListeners();
  }

  Future<void> permanentlyDelete(int id) async {
    await _db.deleteProductById(id);
    notifyListeners();
  }

  Future<List<ProductEntity>> getProductsNeedingSync() =>
      _db.loadProductsNeedingSync();

  Future<List<ProductEntity>> getNewProducts() async {
    return (await _db.loadProductsNeedingSync())
        .where((product) => product.syncStatus == SyncStatus.newRecord)
        .toList();
  }

  Future<List<ProductEntity>> getUpdatedProducts() async {
    return (await _db.loadProductsNeedingSync())
        .where((product) => product.syncStatus == SyncStatus.updated)
        .toList();
  }

  Future<List<ProductEntity>> getDeletedProducts() async {
    return (await _db.loadProductsNeedingSync())
        .where((product) => product.syncStatus == SyncStatus.deleted)
        .toList();
  }

  Future<int> getUnsyncedCount() async {
    return (await getProductsNeedingSync()).length;
  }

  /// [sent]: the record as uploaded. If it was edited meanwhile, it keeps
  /// waiting so the edit is uploaded too.
  Future<void> markAsSynced(int id, {String? serverId, ProductEntity? sent}) async {
    await _db.transaction(() async {
      final existing = await _findById(id);
      if (existing == null) return;

      final isSame = sent == null ||
          sameContentAsSent(sent.toSyncPayload(), existing.toSyncPayload());
      final status = existing.syncStatus == SyncStatus.deleted
          ? SyncStatus.deleted
          : (isSame ? SyncStatus.synced : SyncStatus.updated);

      final updated = existing.copyWith(
        serverId: serverId ?? existing.serverId,
        syncStatus: status,
      );

      await _db.saveProduct(updated);
    });
  }

  Future<int> importFromServer(
    List<Map<String, dynamic>> serverProducts,
  ) async {
    var imported = 0;
    if (serverProducts.isEmpty) return 0;

    late final ImportIndex<ProductEntity> index;
    Future<void> save(ProductEntity product) async {
      await _db.saveProduct(product);
      index.put(product);
    }

    await LocalImport.rows(
      serverProducts,
      (productData, later) async {
        final serverId = productData['id'] as String?;
        if (serverId == null) return;

        ProductEntity? existing = index.first(0, serverId);
        if (later && existing != null) {
          // The shop may have changed or deleted it since the import began.
          existing = await _db.loadProductById(existing.id);
          if (existing == null) return;
        }

        if (existing == null) {
          final name = (productData['name'] ?? '').toString();
          final companyName = (productData['companyName'] ?? '').toString();
          if (name.isNotEmpty) {
            existing = index.first(
              1,
              '${name.toLowerCase()}\n${companyName.toLowerCase()}',
            );
            if (later && existing != null) {
              // The shop may have changed or deleted it since the import began.
              existing = await _db.loadProductById(existing.id);
              if (existing == null) return;
            }
            if (existing != null && existing.serverId == null) {
              existing.serverId = serverId;
              existing.syncStatus = SyncStatus.synced;
              await save(existing);
              imported++;
              return;
            }
          }
        }

        if (existing != null) {
          if (existing.syncStatus == SyncStatus.synced) {
            final serverUpdatedAt = _parseDateTime(productData['updatedAt']);
            if (serverUpdatedAt != null &&
                serverUpdatedAt.isAfter(existing.updatedAt)) {
              final updated = ProductEntity.fromServer(productData);
              updated.id = existing.id;
              await save(updated);
              imported++;
            }
          }
        } else {
          final newProduct = ProductEntity.fromServer(productData);
          await save(newProduct);
          imported++;
        }
      },
      db: _db,
      prepare: () async {
        // One table read for the whole import (see ImportIndex).
        index = ImportIndex<ProductEntity>(
          await _db.loadProducts(),
          idOf: (p) => p.id,
          keysOf: (p) => [
            p.serverId,
            '${p.name.toLowerCase()}\n${p.companyName.toLowerCase()}',
          ],
        );
      },
    );

    if (imported > 0) {
      notifyListeners();
    }

    debugPrint('[ProductOffline] Imported $imported products from server');
    return imported;
  }

  /// [sent]: the record as uploaded. If it was edited meanwhile, it keeps
  /// waiting so the edit is uploaded too.
  Future<void> updateWithServerResponse(
    int localId,
    Map<String, dynamic> serverResponse, {
    ProductEntity? sent,
  }) async {
    await _db.transaction(() async {
      final existing = await _findById(localId);
      if (existing == null) return;

      final isSame = sent == null ||
          sameContentAsSent(sent.toSyncPayload(), existing.toSyncPayload());
      final status = existing.syncStatus == SyncStatus.deleted
          ? SyncStatus.deleted
          : (isSame ? SyncStatus.synced : SyncStatus.updated);

      final updated = existing.copyWith(
        serverId: serverResponse['id'] as String?,
        syncStatus: status,
      );

      await _db.saveProduct(updated);
    });
  }

  Future<int> clearDeletedRecords() async {
    // A product the server still has keeps waiting until its delete is sent.
    final deleted = (await getDeletedProducts())
        .where((product) => product.serverId == null)
        .toList();
    if (deleted.isEmpty) return 0;

    await _db.transaction(() async {
      for (final entity in deleted) {
        await _db.deleteProductById(entity.id);
      }
    });

    notifyListeners();
    return deleted.length;
  }

  Future<int> getTotalCount() => _db.countActiveProducts();

  Future<double> getTotalStockValue() async {
    final products = await getAllProducts();
    return products.fold<double>(
      0,
      (total, product) =>
          total + (product.purchasePrice * product.currentStock),
    );
  }

  Future<List<String>> getAllCategories() async {
    final products = await getAllProducts();
    final categories = products
        .map((product) => product.category)
        .where((category) => category.isNotEmpty)
        .toSet()
        .toList();
    categories.sort();
    return categories;
  }
}
