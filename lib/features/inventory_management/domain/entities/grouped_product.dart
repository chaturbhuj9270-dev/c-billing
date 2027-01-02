import 'package:intl/intl.dart';

import '../../../../core/services/pack_unit_conversion.dart';
import '../../../../core/utils/money_format.dart';
import '../../../../core/utils/product_id_matching.dart';

// Represents a single batch/variant entry for a grouped product Each sub-entry has distinct company, price, sell price, purchase date, etc.
class ProductSubEntry {
  final String productId;
  final String productName;
  final String companyName;
  final double purchasePrice;
  final double salesPrice;
  final double stockQuantity;
  final DateTime purchaseDate;
  final String? supplierName;
  final String? modelName;
  final int? batchId;
  final DateTime? expiryDate;

  /// Batch or lot number printed by the maker, when it was entered.
  final String? batchNumber;

  /// Stock / base unit (Kg, Tablet, Pcs…).
  final String? unit;

  /// Pack container when bulk buy is configured (Bag, Strip, Box).
  final String? packUnit;
  final int unitsPerPack;

  /// Mid unit (Bottle) when nested pack is configured.
  final String? innerUnit;
  final int? innerUnitsPerPack;
  final double? baseQtyPerInner;

  /// Product min-stock alert level when set on the catalog row.
  final int? minStockLevel;

  /// Catalog product code (index number) when set.
  final int indexNo;

  /// Manufacturer / app barcode when set.
  final String? barcode;

  /// Medical compartment / section when set (product-level).
  final String? storageLocation;

  const ProductSubEntry({
    required this.productId,
    required this.productName,
    required this.companyName,
    required this.purchasePrice,
    required this.salesPrice,
    required this.stockQuantity,
    required this.purchaseDate,
    this.supplierName,
    this.modelName,
    this.batchId,
    this.expiryDate,
    this.batchNumber,
    this.unit,
    this.packUnit,
    this.unitsPerPack = 1,
    this.innerUnit,
    this.innerUnitsPerPack,
    this.baseQtyPerInner,
    this.minStockLevel,
    this.indexNo = 0,
    this.barcode,
    this.storageLocation,
  });

  String get unitLabel {
    final u = unit?.trim();
    if (u != null && u.isNotEmpty) return u;
    return 'pcs';
  }

  String get stockQtyText {
    final v = stockQuantity;
    if (v == v.roundToDouble()) return v.toInt().toString();
    return v.toStringAsFixed(2);
  }

  /// Compact pack hint for UI, e.g. "1 Bag" (null when not packed).
  String? get packHint {
    if (!PackUnitConversion.hasPack(
      packUnit: packUnit,
      unitsPerPack: unitsPerPack,
    )) {
      return null;
    }
    final n = PackUnitConversion.normalizeUnitsPerPack(unitsPerPack);
    final packs = (stockQuantity / n).floor();
    final loose = stockQuantity - (packs * n);
    final pack = packUnit!.trim();
    if (loose.abs() < 1e-9) return '$packs $pack';
    final looseText = loose == loose.roundToDouble()
        ? loose.toInt().toString()
        : loose.toStringAsFixed(1);
    return '$packs $pack + $looseText';
  }

  /// e.g. "100 Kg" or "100 Kg (2 Bag)".
  String get stockWithUnit => PackUnitConversion.formatStockLabel(
    baseStock: stockQuantity,
    baseUnit: unitLabel,
    packUnit: packUnit,
    unitsPerPack: unitsPerPack,
  );

  String get formattedDate => DateFormat('dd MMM yyyy').format(purchaseDate);

  // Check if this batch is expired
  bool get isExpired {
    if (expiryDate == null) return false;
    return expiryDate!.isBefore(DateTime.now());
  }

  // Check if this batch is expiring soon (within 30 days)
  bool get isExpiringSoon {
    if (expiryDate == null) return false;
    final now = DateTime.now();
    final thirtyDaysFromNow = now.add(const Duration(days: 30));
    return expiryDate!.isAfter(now) && expiryDate!.isBefore(thirtyDaysFromNow);
  }
}

// Represents a group of products that share the same name but differ in company, price, batch, etc.
class GroupedProduct {
  // The common product name (grouping key)
  final String productName;

  // All individual sub-entries (batches/variants) for this product name
  final List<ProductSubEntry> subEntries;

  const GroupedProduct({required this.productName, required this.subEntries});

  // Grand total stock across all sub-entries
  double get totalStock =>
      subEntries.fold<double>(0.0, (total, e) => total + e.stockQuantity);

  /// Dominant stock unit for the group (first non-empty).
  String get unitLabel {
    for (final e in subEntries) {
      final u = e.unit?.trim();
      if (u != null && u.isNotEmpty) return u;
    }
    return 'pcs';
  }

  String? get packUnit {
    for (final e in subEntries) {
      final p = e.packUnit?.trim();
      if (p != null && p.isNotEmpty && e.unitsPerPack > 1) return p;
    }
    return null;
  }

  int get unitsPerPack {
    for (final e in subEntries) {
      if (e.packUnit != null &&
          e.packUnit!.trim().isNotEmpty &&
          e.unitsPerPack > 1) {
        return e.unitsPerPack;
      }
    }
    return 1;
  }

  String? get innerUnit {
    for (final e in subEntries) {
      final inner = e.innerUnit?.trim();
      if (inner != null &&
          inner.isNotEmpty &&
          (e.innerUnitsPerPack ?? 0) > 0 &&
          (e.baseQtyPerInner ?? 0) > 0) {
        return inner;
      }
    }
    return null;
  }

  int? get innerUnitsPerPack {
    for (final e in subEntries) {
      if (e.innerUnit != null &&
          e.innerUnit!.trim().isNotEmpty &&
          (e.innerUnitsPerPack ?? 0) > 0 &&
          (e.baseQtyPerInner ?? 0) > 0) {
        return e.innerUnitsPerPack;
      }
    }
    return null;
  }

  double? get baseQtyPerInner {
    for (final e in subEntries) {
      if (e.innerUnit != null &&
          e.innerUnit!.trim().isNotEmpty &&
          (e.innerUnitsPerPack ?? 0) > 0 &&
          (e.baseQtyPerInner ?? 0) > 0) {
        return e.baseQtyPerInner;
      }
    }
    return null;
  }

  String get totalStockQtyText {
    final v = totalStock;
    if (v == v.roundToDouble()) return v.toInt().toString();
    return v.toStringAsFixed(2);
  }

  String? get packHint {
    if (!PackUnitConversion.hasPack(
      packUnit: packUnit,
      unitsPerPack: unitsPerPack,
    )) {
      return null;
    }
    final n = PackUnitConversion.normalizeUnitsPerPack(unitsPerPack);
    final packs = (totalStock / n).floor();
    final loose = totalStock - (packs * n);
    final pack = packUnit!.trim();
    if (loose.abs() < 1e-9) return '$packs $pack';
    final looseText = loose == loose.roundToDouble()
        ? loose.toInt().toString()
        : loose.toStringAsFixed(1);
    return '$packs $pack + $looseText';
  }

  /// e.g. "100 Kg (2 Bag)" for sugar bought in bags.
  String get totalStockWithUnit => PackUnitConversion.formatStockLabel(
    baseStock: totalStock,
    baseUnit: unitLabel,
    packUnit: packUnit,
    unitsPerPack: unitsPerPack,
  );

  // Number of distinct variants/batches
  int get variantCount => subEntries.length;

  // Whether this group has multiple distinct sub-entries
  bool get hasMultipleVariants => subEntries.length > 1;

  // Lowest purchase price among all sub-entries
  double get minPurchasePrice =>
      subEntries.map((e) => e.purchasePrice).reduce((a, b) => a < b ? a : b);

  // Highest purchase price among all sub-entries
  double get maxPurchasePrice =>
      subEntries.map((e) => e.purchasePrice).reduce((a, b) => a > b ? a : b);

  // Lowest sales price among all sub-entries
  double get minSalesPrice =>
      subEntries.map((e) => e.salesPrice).reduce((a, b) => a < b ? a : b);

  // Highest sales price among all sub-entries
  double get maxSalesPrice =>
      subEntries.map((e) => e.salesPrice).reduce((a, b) => a > b ? a : b);

  // Total stock value across all sub-entries (based on purchase price)
  double get totalStockValue => subEntries.fold<double>(
    0.0,
    (total, e) => total + (e.stockQuantity * e.purchasePrice),
  );

  // Unique company names
  Set<String> get companies =>
      subEntries.map((e) => e.companyName).where((c) => c.isNotEmpty).toSet();

  /// First non-zero catalog [ProductSubEntry.indexNo] (product code).
  int get indexNo {
    for (final e in subEntries) {
      if (e.indexNo > 0) return e.indexNo;
    }
    return 0;
  }

  /// First non-empty barcode among sub-entries.
  String? get barcode {
    for (final e in subEntries) {
      final b = e.barcode?.trim();
      if (b != null && b.isNotEmpty) return b;
    }
    return null;
  }

  /// First non-empty product-level storage compartment among sub-entries.
  String? get storageLocation {
    for (final e in subEntries) {
      final loc = e.storageLocation?.trim();
      if (loc != null && loc.isNotEmpty) return loc;
    }
    return null;
  }

  /// Compact stock-card product-code value: catalog index, else barcode, else null.
  String? get productCodeBadge {
    if (indexNo > 0) return '$indexNo';
    return barcode;
  }

  /// Compact stock-card location badge value (null when unset).
  String? get storageLocationBadge => storageLocation;

  // Price range display string for purchase price
  String get purchasePriceRange {
    if (minPurchasePrice == maxPurchasePrice) {
      return MoneyFormat.rupee(minPurchasePrice);
    }
    return '${MoneyFormat.rupee(minPurchasePrice)} - ${MoneyFormat.rupee(maxPurchasePrice)}';
  }

  // Price range display string for sales price
  String get salesPriceRange {
    if (minSalesPrice == maxSalesPrice) {
      return MoneyFormat.rupee(minSalesPrice);
    }
    return '${MoneyFormat.rupee(minSalesPrice)} - ${MoneyFormat.rupee(maxSalesPrice)}';
  }

  /// Effective low-stock threshold: lowest set [ProductSubEntry.minStockLevel],
  /// else [fallback] (Availability default 10).
  int lowStockThreshold({int fallback = 10}) {
    final levels = subEntries
        .map((e) => e.minStockLevel)
        .whereType<int>()
        .where((l) => l > 0);
    if (levels.isEmpty) return fallback;
    return levels.reduce((a, b) => a < b ? a : b);
  }

  // Check if low stock (total)
  bool isLowStock({int threshold = 10}) =>
      totalStock <= lowStockThreshold(fallback: threshold);

  // Count of expired batches with remaining stock
  int get expiredBatchCount =>
      subEntries.where((e) => e.isExpired && e.stockQuantity > 0).length;

  // Total expired stock quantity
  double get expiredStockCount => subEntries
      .where((e) => e.isExpired)
      .fold<double>(0.0, (total, e) => total + e.stockQuantity);

  // Count of batches expiring soon (within 30 days)
  int get expiringSoonBatchCount =>
      subEntries.where((e) => e.isExpiringSoon && e.stockQuantity > 0).length;

  // Check if any batch has expired stock
  bool get hasExpiredStock => expiredBatchCount > 0;

  // Build grouped products from a flat list of products + batch data.
  // Groups by resolved catalog product id when the batch can be matched;
  // otherwise by normalized product name. Products without batch data appear
  // as their own groups so every catalog row stays visible.
  /// [productById] enriches batch rows with product unit / pack (Bag→Kg, Strip→Tablet)
  /// and catalog meta (indexNo / barcode / storageLocation). Prefer indexing via
  /// [productLookupKeys] (`id` + `local_<driftId>` + `serverId`). [productByNormalizedName]
  /// is a name fallback when batch productId diverged after sync.
  static List<GroupedProduct> buildFromBatches(
    List<dynamic> batches, {
    List<dynamic>? productsWithoutBatches,
    Map<String, dynamic>? productById,
    Map<String, dynamic>? productByNormalizedName,
  }) {
    final Map<String, List<ProductSubEntry>> groups = {};
    final representedProductIds = <String>{};

    String groupKeyFor({required String normalizedName, dynamic product}) {
      final resolvedId = (product?.id as String?)?.trim() ?? '';
      if (resolvedId.isNotEmpty) return 'id:$resolvedId';
      return 'name:$normalizedName';
    }

    for (final batch in batches) {
      final name = (batch.productName as String).trim();
      final normalizedName = name.toLowerCase();
      final productId = batch.productId as String;
      final product = resolveProductForBatchLookup(
        batchProductId: productId,
        normalizedProductName: normalizedName,
        batchCompanyName: batch.companyName as String?,
        productById: productById,
        productByNormalizedName: productByNormalizedName,
        catalogProducts: productsWithoutBatches,
      );
      final resolvedId = (product?.id as String?)?.trim() ?? '';
      if (resolvedId.isNotEmpty) representedProductIds.add(resolvedId);

      final batchUnit = (batch.unit as String?)?.trim();
      final productUnit = (product?.unit as String?)?.trim();
      final productPack = (product?.packUnit as String?)?.trim();
      final productUpp = (product?.unitsPerPack as int?) ?? 1;
      final productInner = (product?.innerUnit as String?)?.trim();
      final productInnerCount = product?.innerUnitsPerPack as int?;
      final productBasePerInner = (product?.baseQtyPerInner as num?)
          ?.toDouble();
      final resolvedUnit = (batchUnit != null && batchUnit.isNotEmpty)
          ? batchUnit
          : ((productUnit != null && productUnit.isNotEmpty)
                ? productUnit
                : null);

      final productIndex = (product?.indexNo as int?) ?? 0;
      final productBarcode = (product?.barcode as String?)?.trim();
      final productStorage = (product?.storageLocation as String?)?.trim();

      final entry = ProductSubEntry(
        productId: productId,
        productName: name,
        companyName: (batch.companyName as String?) ?? '',
        purchasePrice: (batch.purchasePrice as double?) ?? 0.0,
        salesPrice: (batch.sellingPrice as double?) ?? 0.0,
        stockQuantity: (batch.quantityRemaining as num?)?.toDouble() ?? 0.0,
        purchaseDate: batch.purchaseDate as DateTime,
        supplierName: batch.supplierName as String?,
        modelName: (batch.modelName as String?)?.isNotEmpty == true
            ? batch.modelName as String
            : null,
        batchId: batch.id as int?,
        expiryDate: batch.expiryDate as DateTime?,
        batchNumber: (batch.batchNumber as String?)?.trim(),
        unit: resolvedUnit,
        packUnit: (productPack != null && productPack.isNotEmpty)
            ? productPack
            : null,
        unitsPerPack: productUpp < 1 ? 1 : productUpp,
        innerUnit: (productInner != null && productInner.isNotEmpty)
            ? productInner
            : null,
        innerUnitsPerPack: productInnerCount,
        baseQtyPerInner: productBasePerInner,
        minStockLevel: (product?.minStockLevel as int?),
        indexNo: productIndex,
        barcode: (productBarcode != null && productBarcode.isNotEmpty)
            ? productBarcode
            : null,
        storageLocation: (productStorage != null && productStorage.isNotEmpty)
            ? productStorage
            : null,
      );

      groups
          .putIfAbsent(
            groupKeyFor(normalizedName: normalizedName, product: product),
            () => [],
          )
          .add(entry);
    }

    // Add every catalog product that no resolved open batch already represents.
    // Callers pass the full catalog here so a reused local id, a consumed
    // batch, or a same-name neighbour cannot hide the row. Catalog currentStock
    // is used only for these unmatched rows.
    if (productsWithoutBatches != null) {
      for (final product in productsWithoutBatches) {
        final name = (product.name as String).trim();
        final normalizedName = name.toLowerCase();
        final catalogId = (product.id as String?)?.trim() ?? '';
        final key = groupKeyFor(
          normalizedName: normalizedName,
          product: product,
        );

        final alreadyListed =
            (catalogId.isNotEmpty &&
                representedProductIds.contains(catalogId)) ||
            groups.containsKey(key) ||
            (catalogId.isEmpty && groups.containsKey('name:$normalizedName'));
        if (!alreadyListed) {
          final productUnit = (product.unit as String?)?.trim();
          final productPack = (product.packUnit as String?)?.trim();
          final productUpp = (product.unitsPerPack as int?) ?? 1;
          final productInner = (product.innerUnit as String?)?.trim();
          final productInnerCount = product.innerUnitsPerPack as int?;
          final productBasePerInner = (product.baseQtyPerInner as num?)
              ?.toDouble();
          final productIndex = (product.indexNo as int?) ?? 0;
          final productBarcode = (product.barcode as String?)?.trim();
          final productStorage = (product.storageLocation as String?)?.trim();
          groups[key] = [
            ProductSubEntry(
              productId: product.id as String,
              productName: name,
              companyName: (product.companyName as String?) ?? '',
              purchasePrice: (product.purchasePrice as double?) ?? 0.0,
              salesPrice: (product.salesPrice as double?) ?? 0.0,
              stockQuantity: (product.currentStock as num?)?.toDouble() ?? 0.0,
              purchaseDate: (product.createdAt as DateTime?) ?? DateTime.now(),
              unit: (productUnit != null && productUnit.isNotEmpty)
                  ? productUnit
                  : null,
              packUnit: (productPack != null && productPack.isNotEmpty)
                  ? productPack
                  : null,
              unitsPerPack: productUpp < 1 ? 1 : productUpp,
              innerUnit: (productInner != null && productInner.isNotEmpty)
                  ? productInner
                  : null,
              innerUnitsPerPack: productInnerCount,
              baseQtyPerInner: productBasePerInner,
              minStockLevel: (product.minStockLevel as int?),
              indexNo: productIndex,
              barcode: (productBarcode != null && productBarcode.isNotEmpty)
                  ? productBarcode
                  : null,
              storageLocation:
                  (productStorage != null && productStorage.isNotEmpty)
                  ? productStorage
                  : null,
            ),
          ];
        }
      }
    }

    // Sort groups alphabetically by product name
    final grouped = groups.values.toList()
      ..sort(
        (a, b) => a.first.productName.toLowerCase().compareTo(
          b.first.productName.toLowerCase(),
        ),
      );

    return grouped.map((entries) {
      // Sort sub-entries by purchase date (oldest first for FIFO display)
      entries.sort((a, b) => a.purchaseDate.compareTo(b.purchaseDate));
      return GroupedProduct(
        productName: entries.first.productName,
        subEntries: entries,
      );
    }).toList();
  }
}
