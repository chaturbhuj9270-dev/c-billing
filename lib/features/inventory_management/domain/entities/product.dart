import 'package:flutter/foundation.dart';
import 'package:c_billing/core/services/unit_catalog_service.dart'
    show ProductUomConversion;
import 'package:c_billing/core/services/unit_chain.dart';
import 'package:c_billing/core/utils/firestore_payload_compact.dart';
import 'package:c_billing/features/product/offline/entities/product_entity.dart';

class Product {
  final String id;
  /// Drift local row id when known (from [ProductEntity.id]). Used so stock
  /// grouping can index `local_<id>` after [id] has become a Firestore serverId.
  final int? localId;
  final int
  indexNo; // Unique index number for quick lookup (e.g., 101, 102, 103)
  final String name;
  final String companyName;
  final String category;
  final double purchasePrice;
  final double salesPrice;
  final double currentStock;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? defaultSupplierId;
  final String? defaultSupplierName;
  final double cgstPercent;
  final double sgstPercent;
  final String? hsnCode;
  final bool? purchaseTaxInclusive;
  final bool? saleTaxInclusive;
  final bool isSynced;
  final String? customFieldsJson;
  final String? unit; // Measurement unit (kg, ltr, pcs, etc.)
  final String? barcode; // Manufacturer or app-generated barcode / QR payload
  /// Garment size (e.g. S, M, L, 42)
  final String? size;
  /// Garment / item color
  final String? color;
  /// Maximum retail price (medical / regulated retail)
  final double? mrp;
  /// Drug / product composition (medical)
  final String? composition;
  /// Schedule H / H1 / X etc. (medical)
  final String? drugSchedule;
  /// Medical: compartment / rack / shelf where the product is stored.
  final String? storageLocation;
  /// Pack label when buying bulk / selling pack (e.g. Strip, Bag, Box).
  final String? packUnit;
  /// Base [unit] count in one pack (e.g. 10 tablets per strip). Stock is always base units.
  final int unitsPerPack;
  /// Sale price for one pack (independent of [salesPrice] per unit).
  final double? packSalesPrice;
  /// Mid unit inside pack (e.g. Bottle). Null = single-level pack.
  final String? innerUnit;
  /// Count of [innerUnit] per [packUnit] (bottles per box).
  final int? innerUnitsPerPack;
  /// Base stock qty in one inner unit.
  final double? baseQtyPerInner;
  /// Preferred purchase UOM (may differ from stock [unit]).
  final String? defaultPurchaseUnit;
  /// Preferred sales UOM (may differ from stock [unit]).
  final String? defaultSalesUnit;
  /// Alternate UOMs JSON (factor = stock units per 1 alternate).
  final String? uomConversionsJson;
  /// Low-stock alert threshold when set; Availability falls back to 10.
  final int? minStockLevel;

  Product({
    required this.id,
    this.localId,
    required this.indexNo,
    required this.name,
    required this.companyName,
    required this.category,
    required this.purchasePrice,
    required this.salesPrice,
    required this.currentStock,
    required this.createdAt,
    required this.updatedAt,
    this.defaultSupplierId,
    this.defaultSupplierName,
    this.cgstPercent = 0.0,
    this.sgstPercent = 0.0,
    this.hsnCode,
    this.purchaseTaxInclusive,
    this.saleTaxInclusive,
    this.isSynced = true,
    this.customFieldsJson,
    this.unit,
    this.barcode,
    this.size,
    this.color,
    this.mrp,
    this.composition,
    this.drugSchedule,
    this.storageLocation,
    this.packUnit,
    this.unitsPerPack = 1,
    this.packSalesPrice,
    this.innerUnit,
    this.innerUnitsPerPack,
    this.baseQtyPerInner,
    this.defaultPurchaseUnit,
    this.defaultSalesUnit,
    this.uomConversionsJson,
    this.minStockLevel,
  });

  bool get hasPackSell =>
      unitsPerPack > 1 && packUnit != null && packUnit!.trim().isNotEmpty;

  bool get hasNestedPack {
    final inner = innerUnit?.trim();
    final count = innerUnitsPerPack ?? 0;
    final qty = baseQtyPerInner ?? 0;
    return inner != null && inner.isNotEmpty && count > 0 && qty > 0;
  }

  /// Nested levels that can be sold between the master and the stock unit.
  List<UnitLevel> get midUnitLevels => UnitChain.midLevels(
        stockUnit: unit,
        packUnit: packUnit,
        unitsPerPack: unitsPerPack,
        innerUnit: innerUnit,
        innerUnitsPerPack: innerUnitsPerPack,
        baseQtyPerInner: baseQtyPerInner,
        uomConversionsJson: uomConversionsJson,
      );

  /// Second units a loose product is sold in (Feet for cable kept in Meter).
  List<ProductUomConversion> get linkedSaleUnits => hasPackSell
      ? const []
      : [
          for (final c in ProductUomConversion.decode(uomConversionsJson))
            if (c.isSaleUnit &&
                c.unit.toLowerCase() != (unit ?? '').trim().toLowerCase())
              c,
        ];

  ProductUomConversion? linkedUnitFor(String? sellUnit) {
    final wanted = sellUnit?.trim().toLowerCase() ?? '';
    for (final c in linkedSaleUnits) {
      if (c.unit.toLowerCase() == wanted) return c;
    }
    return null;
  }

  /// Inner unit to keep on a bill line sold in [sellUnit].
  ({String? unit, double? factor}) innerFor(String? sellUnit) {
    final linked = linkedUnitFor(sellUnit);
    return linked == null
        ? (unit: innerUnit, factor: baseQtyPerInner)
        : (unit: linked.unit, factor: linked.factorToStock);
  }

  /// Pack values for billing one line in [sellUnit].
  SalePack salePackFor(String? sellUnit) => UnitChain.salePack(
        sellUnit: sellUnit,
        mids: midUnitLevels,
        packUnit: packUnit,
        unitsPerPack: unitsPerPack,
        packSalesPrice: packSalesPrice,
      );

  /// Pack list price, or derived from unit price when pack price not set.
  double get effectivePackSalesPrice {
    if (packSalesPrice != null && packSalesPrice! > 0) return packSalesPrice!;
    final n = unitsPerPack < 1 ? 1 : unitsPerPack;
    return salesPrice * n;
  }

  /// Name with size/color for billing and lists.
  String get displayName => formatBillName(name, size: size, color: color);

  /// Builds a bill/list label with optional garment + medical lot details.
  static String formatBillName(
    String name, {
    String? size,
    String? color,
    String? batchNumber,
  }) {
    final parts = <String>[];
    if (size != null && size.trim().isNotEmpty) parts.add(size.trim());
    if (color != null && color.trim().isNotEmpty) parts.add(color.trim());
    var label = parts.isEmpty ? name : '$name (${parts.join(' / ')})';
    if (batchNumber != null && batchNumber.trim().isNotEmpty) {
      label = '$label · Lot ${batchNumber.trim()}';
    }
    return label;
  }

  // Factory constructor to create from ProductEntity (offline entity)
  factory Product.fromProductEntity(dynamic entity) {
    return Product(
      id: entity.serverId ?? 'local_${entity.id}',
      localId: entity.id is int ? entity.id as int : int.tryParse('${entity.id}'),
      indexNo: entity.indexNo ?? 0,
      name: entity.name ?? '',
      companyName: entity.companyName ?? '',
      category: entity.category ?? '',
      purchasePrice: entity.purchasePrice ?? 0.0,
      salesPrice: entity.salesPrice ?? 0.0,
      currentStock: entity.currentStock ?? 0,
      createdAt: entity.createdAt ?? DateTime.now(),
      updatedAt: entity.updatedAt ?? DateTime.now(),
      defaultSupplierId: entity.defaultSupplierId,
      defaultSupplierName: entity.defaultSupplierName,
      cgstPercent: (entity.cgstPercent as num?)?.toDouble() ?? 0.0,
      sgstPercent: (entity.sgstPercent as num?)?.toDouble() ?? 0.0,
      hsnCode: entity.hsnCode as String?,
      purchaseTaxInclusive: entity.purchaseTaxInclusive as bool?,
      saleTaxInclusive: entity.saleTaxInclusive as bool?,
      isSynced: entity.syncStatus == SyncStatus.synced,
      customFieldsJson: entity.customFieldsJson as String?,
      unit: entity.unit as String?,
      barcode: entity.barcode as String?,
      size: entity.size as String?,
      color: entity.color as String?,
      mrp: (entity.mrp as num?)?.toDouble(),
      composition: entity.composition as String?,
      drugSchedule: entity.drugSchedule as String?,
      storageLocation: entity.storageLocation as String?,
      packUnit: entity.packUnit as String?,
      unitsPerPack: (entity.unitsPerPack as int?) ?? 1,
      packSalesPrice: (entity.packSalesPrice as num?)?.toDouble(),
      innerUnit: entity.innerUnit as String?,
      innerUnitsPerPack: (entity.innerUnitsPerPack as int?),
      baseQtyPerInner: (entity.baseQtyPerInner as num?)?.toDouble(),
      defaultPurchaseUnit: entity.defaultPurchaseUnit as String?,
      defaultSalesUnit: entity.defaultSalesUnit as String?,
      uomConversionsJson: entity.uomConversionsJson as String?,
      minStockLevel: (entity.minStockLevel as num?)?.toInt(),
    );
  }
  factory Product.fromJson(Map<String, dynamic> json) {
    try {
      return Product(
        id: (json['id'] ?? '') as String,
        indexNo: (json['indexNo'] ?? 0) as int,
        name: (json['name'] ?? '') as String,
        companyName: (json['companyName'] ?? '') as String,
        category: (json['category'] ?? '') as String,
        purchasePrice: ((json['purchasePrice'] ?? 0) as num).toDouble(),
        salesPrice: ((json['salesPrice'] ?? 0) as num).toDouble(),
        currentStock: ((json['currentStock'] ?? 0) as num).toDouble(),
        createdAt: json['createdAt'] != null
            ? DateTime.parse(json['createdAt'] as String)
            : DateTime.now(),
        updatedAt: json['updatedAt'] != null
            ? DateTime.parse(json['updatedAt'] as String)
            : DateTime.now(),
        defaultSupplierId: json['defaultSupplierId'] as String?,
        defaultSupplierName: json['defaultSupplierName'] as String?,
        cgstPercent: ((json['cgstPercent'] ?? 0) as num).toDouble(),
        sgstPercent: ((json['sgstPercent'] ?? 0) as num).toDouble(),
        hsnCode: json['hsnCode'] as String?,
        purchaseTaxInclusive: json['purchaseTaxInclusive'] is bool
            ? json['purchaseTaxInclusive'] as bool
            : null,
        saleTaxInclusive: json['saleTaxInclusive'] is bool
            ? json['saleTaxInclusive'] as bool
            : null,
        customFieldsJson: json['customFieldsJson'] as String?,
        unit: json['unit'] as String?,
        barcode: json['barcode'] as String?,
        size: json['size'] as String?,
        color: json['color'] as String?,
        mrp: json['mrp'] != null ? (json['mrp'] as num).toDouble() : null,
        composition: json['composition'] as String?,
        drugSchedule: json['drugSchedule'] as String?,
        storageLocation: json['storageLocation'] as String?,
        packUnit: json['packUnit'] as String?,
        unitsPerPack: (json['unitsPerPack'] as num?)?.toInt() ?? 1,
        packSalesPrice: json['packSalesPrice'] != null
            ? (json['packSalesPrice'] as num).toDouble()
            : null,
        innerUnit: json['innerUnit'] as String?,
        innerUnitsPerPack: (json['innerUnitsPerPack'] as num?)?.toInt(),
        baseQtyPerInner: json['baseQtyPerInner'] != null
            ? (json['baseQtyPerInner'] as num).toDouble()
            : null,
        defaultPurchaseUnit: json['defaultPurchaseUnit'] as String?,
        defaultSalesUnit: json['defaultSalesUnit'] as String?,
        uomConversionsJson: json['uomConversionsJson'] as String?,
        minStockLevel: (json['minStockLevel'] as num?)?.toInt(),
      );
    } catch (e) {
      debugPrint('[ERROR] Failed to parse Product from JSON: $json');
      debugPrint('[ERROR] Error details: $e');
      // Return a default product to prevent crashes
      return Product(
        id: json['id']?.toString() ?? '',
        indexNo: 0,
        name: json['name']?.toString() ?? 'Unknown Product',
        companyName: json['companyName']?.toString() ?? '',
        category: json['category']?.toString() ?? 'Uncategorized',
        purchasePrice: 0.0,
        salesPrice: 0.0,
        currentStock: 0,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
    }
  }

  // Convert to JSON for Firebase (same compaction as ProductEntity.toSyncPayload)
  Map<String, dynamic> toJson() {
    return compactFirestorePayload(
      {
        'id': id.isEmpty ? null : id,
        'indexNo': indexNo,
        'name': name,
        'companyName': companyName,
        'category': category,
        'purchasePrice': purchasePrice,
        'salesPrice': salesPrice,
        'currentStock': currentStock,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'defaultSupplierId': defaultSupplierId,
        'defaultSupplierName': defaultSupplierName,
        'cgstPercent': cgstPercent,
        'sgstPercent': sgstPercent,
        'hsnCode': hsnCode,
        'purchaseTaxInclusive': purchaseTaxInclusive,
        'saleTaxInclusive': saleTaxInclusive,
        'customFieldsJson': customFieldsJson,
        'unit': unit,
        'barcode': barcode,
        'size': size,
        'color': color,
        'mrp': mrp,
        'composition': composition,
        'drugSchedule': drugSchedule,
        'storageLocation': storageLocation,
        'packUnit': packUnit,
        'unitsPerPack': unitsPerPack,
        'packSalesPrice': packSalesPrice,
        'innerUnit': innerUnit,
        'innerUnitsPerPack': innerUnitsPerPack,
        'baseQtyPerInner': baseQtyPerInner,
        'defaultPurchaseUnit': defaultPurchaseUnit,
        'defaultSalesUnit': defaultSalesUnit,
        'uomConversionsJson': uomConversionsJson,
        'minStockLevel': minStockLevel,
      },
      omitZeroKeys: const {
        'indexNo',
        'purchasePrice',
        'salesPrice',
        'cgstPercent',
        'sgstPercent',
      },
      omitDefaults: const {
        'unitsPerPack': 1,
      },
    );
  }

  // Copy with modifications
  Product copyWith({
    String? id,
    int? localId,
    int? indexNo,
    String? name,
    String? companyName,
    String? category,
    double? purchasePrice,
    double? salesPrice,
    double? currentStock,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? defaultSupplierId,
    String? defaultSupplierName,
    double? cgstPercent,
    double? sgstPercent,
    String? hsnCode,
    bool? purchaseTaxInclusive,
    bool? saleTaxInclusive,
    bool? isSynced,
    String? customFieldsJson,
    String? unit,
    String? barcode,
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
    int? minStockLevel,
  }) {
    return Product(
      id: id ?? this.id,
      localId: localId ?? this.localId,
      indexNo: indexNo ?? this.indexNo,
      name: name ?? this.name,
      companyName: companyName ?? this.companyName,
      category: category ?? this.category,
      purchasePrice: purchasePrice ?? this.purchasePrice,
      salesPrice: salesPrice ?? this.salesPrice,
      currentStock: currentStock ?? this.currentStock,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      defaultSupplierId: defaultSupplierId ?? this.defaultSupplierId,
      defaultSupplierName: defaultSupplierName ?? this.defaultSupplierName,
      cgstPercent: cgstPercent ?? this.cgstPercent,
      sgstPercent: sgstPercent ?? this.sgstPercent,
      hsnCode: hsnCode ?? this.hsnCode,
      purchaseTaxInclusive: purchaseTaxInclusive ?? this.purchaseTaxInclusive,
      saleTaxInclusive: saleTaxInclusive ?? this.saleTaxInclusive,
      isSynced: isSynced ?? this.isSynced,
      customFieldsJson: customFieldsJson ?? this.customFieldsJson,
      unit: unit ?? this.unit,
      barcode: barcode ?? this.barcode,
      size: size ?? this.size,
      color: color ?? this.color,
      mrp: mrp ?? this.mrp,
      composition: composition ?? this.composition,
      drugSchedule: drugSchedule ?? this.drugSchedule,
      storageLocation: storageLocation ?? this.storageLocation,
      packUnit: packUnit ?? this.packUnit,
      unitsPerPack: unitsPerPack ?? this.unitsPerPack,
      packSalesPrice: packSalesPrice ?? this.packSalesPrice,
      innerUnit: innerUnit ?? this.innerUnit,
      innerUnitsPerPack: innerUnitsPerPack ?? this.innerUnitsPerPack,
      baseQtyPerInner: baseQtyPerInner ?? this.baseQtyPerInner,
      defaultPurchaseUnit: defaultPurchaseUnit ?? this.defaultPurchaseUnit,
      defaultSalesUnit: defaultSalesUnit ?? this.defaultSalesUnit,
      uomConversionsJson: uomConversionsJson ?? this.uomConversionsJson,
      minStockLevel: minStockLevel ?? this.minStockLevel,
    );
  }

  // Get total stock value based on purchase price
  double getStockValue() {
    return currentStock * purchasePrice;
  }

  /// Low-stock threshold: product setting when set, else [fallback].
  int lowStockThreshold({int fallback = 10}) => minStockLevel ?? fallback;

  // Check if low stock
  bool isLowStock({int threshold = 10}) {
    return currentStock <= lowStockThreshold(fallback: threshold);
  }
}
