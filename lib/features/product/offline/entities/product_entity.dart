import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:c_billing/core/utils/firestore_payload_compact.dart';

// Helper to parse DateTime from Firestore Timestamp or ISO8601 string
DateTime? _parseDateTime(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

// Sync status for delta sync logic Only products with status != SYNCED will be pushed to server
enum SyncStatus {
  // Newly created locally, not yet on server
  newRecord,

  // Modified locally after sync
  updated,

  // Marked for deletion, pending server delete
  deleted,

  // Fully synced with server
  synced,
}

// Local record for Product with offline-first support Optimized with proper indexes for high-performance queries
class ProductEntity {
  // Local row id
  int id = 0;

  // Server-side ID (null for locally created, not yet synced records)
  String? serverId;

  // Unique index number for quick lookup (e.g., 101, 102, 103)
  int indexNo;

  // Product name (indexed for fast search)
  String name;

  // Company name
  String companyName;

  // Product category
  String category;

  // Barcode (indexed for fast lookup)
  String? barcode;

  // Purchase price
  double purchasePrice;

  // Sales price
  double salesPrice;

  // Current stock quantity (supports fractional kg/ml)
  double currentStock;

  // Measurement unit (kg, pcs, ltr, etc.)
  String? unit;

  // Whether product is active/available
  bool isActive;

  // Sync status for delta sync
  SyncStatus syncStatus;

  // Last update timestamp for conflict resolution
  DateTime updatedAt;

  // Created timestamp
  DateTime createdAt;

  // Optional: Minimum stock level for alerts
  int? minStockLevel;

  // Optional: Product description
  String? description;

  // Optional: Product image URL
  String? imageUrl;

  // Default supplier ID (for auto-population on purchase page)
  String? defaultSupplierId;

  // Default supplier name (for display)
  String? defaultSupplierName;

  // CGST percentage for this product
  double cgstPercent;

  // SGST percentage for this product
  double sgstPercent;

  // HSN code for GST compliance (nullable for backward compatibility)
  String? hsnCode;

  // Optional per-product GST inclusive/exclusive overrides (`null` = shop default)
  bool? purchaseTaxInclusive;
  bool? saleTaxInclusive;

  // Custom fields JSON string (stores dynamic custom column values) Format: {"column_id": "value", ...}
  String? customFieldsJson;

  /// Garment size (e.g. S, M, L, 42)
  String? size;

  /// Garment / item color
  String? color;

  /// Maximum retail price
  double? mrp;

  /// Drug / product composition (medical)
  String? composition;

  /// Schedule H / H1 / X etc. (medical)
  String? drugSchedule;

  /// Medical: compartment / rack / shelf where the product is stored.
  String? storageLocation;

  /// Pack label (Strip, Bag, Box) when buying bulk / selling pack.
  String? packUnit;

  /// Base units in one pack. Stock is always tracked in [unit] (base).
  int unitsPerPack;

  /// Sale price for one pack (independent of [salesPrice] per unit).
  double? packSalesPrice;

  /// Mid unit inside pack (e.g. Bottle). Null = single-level pack.
  String? innerUnit;

  /// Count of [innerUnit] per [packUnit] (bottles per box).
  int? innerUnitsPerPack;

  /// Base stock qty in one inner unit (1 Ltr bottle → 1 when unit=Ltr).
  double? baseQtyPerInner;

  /// Preferred purchase UOM (may differ from stock [unit]).
  String? defaultPurchaseUnit;

  /// Preferred sales UOM (may differ from stock [unit]).
  String? defaultSalesUnit;

  /// Alternate UOMs JSON (factor = stock units per 1 alternate).
  String? uomConversionsJson;

  ProductEntity({
    this.serverId,
    this.indexNo = 0,
    required this.name,
    this.companyName = '',
    this.category = '',
    this.barcode,
    required this.purchasePrice,
    required this.salesPrice,
    this.currentStock = 0,
    this.unit,
    this.isActive = true,
    this.syncStatus = SyncStatus.newRecord,
    required this.updatedAt,
    required this.createdAt,
    this.minStockLevel,
    this.description,
    this.imageUrl,
    this.defaultSupplierId,
    this.defaultSupplierName,
    this.cgstPercent = 0.0,
    this.sgstPercent = 0.0,
    this.hsnCode,
    this.purchaseTaxInclusive,
    this.saleTaxInclusive,
    this.customFieldsJson,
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
  });

  bool get hasPackSell =>
      unitsPerPack > 1 && packUnit != null && packUnit!.trim().isNotEmpty;

  bool get hasNestedPack {
    final inner = innerUnit?.trim();
    final count = innerUnitsPerPack ?? 0;
    final qty = baseQtyPerInner ?? 0;
    return inner != null && inner.isNotEmpty && count > 0 && qty > 0;
  }

  double get effectivePackSalesPrice {
    if (packSalesPrice != null && packSalesPrice! > 0) return packSalesPrice!;
    final n = unitsPerPack < 1 ? 1 : unitsPerPack;
    return salesPrice * n;
  }

  // Factory constructor for creating new product with defaults
  factory ProductEntity.create({
    String? serverId,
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
    SyncStatus syncStatus = SyncStatus.newRecord,
    String? description,
    String? imageUrl,
    int? minStockLevel,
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
  }) {
    final now = DateTime.now();
    return ProductEntity(
      serverId: serverId,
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
      syncStatus: syncStatus,
      updatedAt: now,
      createdAt: now,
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
  }

  // Create from server response (Firestore document)
  factory ProductEntity.fromServer(Map<String, dynamic> data) {
    final now = DateTime.now();
    return ProductEntity(
      serverId: data['id'] as String?,
      indexNo: (data['indexNo'] as num?)?.toInt() ?? 0,
      name: data['name'] as String? ?? '',
      companyName: data['companyName'] as String? ?? '',
      category: data['category'] as String? ?? '',
      barcode: data['barcode'] as String?,
      purchasePrice: (data['purchasePrice'] as num?)?.toDouble() ?? 0.0,
      salesPrice: (data['salesPrice'] as num?)?.toDouble() ?? 0.0,
      currentStock: (data['currentStock'] as num?)?.toDouble() ?? 0.0,
      unit: data['unit'] as String?,
      isActive: data['isActive'] as bool? ?? true,
      syncStatus: SyncStatus.synced,
      updatedAt: _parseDateTime(data['updatedAt']) ?? now,
      createdAt: _parseDateTime(data['createdAt']) ?? now,
      description: data['description'] as String?,
      imageUrl: data['imageUrl'] as String?,
      minStockLevel: (data['minStockLevel'] as num?)?.toInt(),
      defaultSupplierId: data['defaultSupplierId'] as String?,
      defaultSupplierName: data['defaultSupplierName'] as String?,
      cgstPercent: (data['cgstPercent'] as num?)?.toDouble() ?? 0.0,
      sgstPercent: (data['sgstPercent'] as num?)?.toDouble() ?? 0.0,
      hsnCode: data['hsnCode'] as String?,
      purchaseTaxInclusive: data['purchaseTaxInclusive'] is bool
          ? data['purchaseTaxInclusive'] as bool
          : null,
      saleTaxInclusive: data['saleTaxInclusive'] is bool
          ? data['saleTaxInclusive'] as bool
          : null,
      customFieldsJson: data['customFieldsJson'] as String?,
      size: data['size'] as String?,
      color: data['color'] as String?,
      mrp: (data['mrp'] as num?)?.toDouble(),
      composition: data['composition'] as String?,
      drugSchedule: data['drugSchedule'] as String?,
      storageLocation: data['storageLocation'] as String?,
      packUnit: data['packUnit'] as String?,
      unitsPerPack: (data['unitsPerPack'] as num?)?.toInt() ?? 1,
      packSalesPrice: (data['packSalesPrice'] as num?)?.toDouble(),
      innerUnit: data['innerUnit'] as String?,
      innerUnitsPerPack: (data['innerUnitsPerPack'] as num?)?.toInt(),
      baseQtyPerInner: (data['baseQtyPerInner'] as num?)?.toDouble(),
      defaultPurchaseUnit: data['defaultPurchaseUnit'] as String?,
      defaultSalesUnit: data['defaultSalesUnit'] as String?,
      uomConversionsJson: data['uomConversionsJson'] as String?,
    );
  }

  // Convert to Map for API sync (compact: omit null/empty and add-time zero defaults)
  Map<String, dynamic> toSyncPayload() {
    return compactFirestorePayload(
      {
        'id': serverId,
        'indexNo': indexNo,
        'name': name,
        'companyName': companyName,
        'category': category,
        'barcode': barcode,
        'purchasePrice': purchasePrice,
        'salesPrice': salesPrice,
        'currentStock': currentStock,
        'unit': unit,
        'isActive': isActive,
        'description': description,
        'imageUrl': imageUrl,
        'minStockLevel': minStockLevel,
        'defaultSupplierId': defaultSupplierId,
        'defaultSupplierName': defaultSupplierName,
        'cgstPercent': cgstPercent,
        'sgstPercent': sgstPercent,
        'hsnCode': hsnCode,
        'purchaseTaxInclusive': purchaseTaxInclusive,
        'saleTaxInclusive': saleTaxInclusive,
        'customFieldsJson': customFieldsJson,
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
        'updatedAt': updatedAt.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
      },
      // Add Product stamps 0/null; purchase fills prices/GST later. Readers default
      // missing purchasePrice/salesPrice/cgst/sgst to 0 and unitsPerPack to 1.
      // Nested pack fields omitted when null (compact).
      omitZeroKeys: const {
        'indexNo',
        'purchasePrice',
        'salesPrice',
        'cgstPercent',
        'sgstPercent',
      },
      omitDefaults: const {
        'unitsPerPack': 1,
        'isActive': true,
      },
    );
  }

  // Convert to domain Product map (for use with existing Product class)
  Map<String, dynamic> toProductMap() {
    return {
      'id': serverId ?? 'local_$id',
      'localId': id,
      'indexNo': indexNo,
      'name': name,
      'companyName': companyName,
      'category': category,
      'barcode': barcode,
      'purchasePrice': purchasePrice,
      'salesPrice': salesPrice,
      'currentStock': currentStock,
      'unit': unit,
      'isActive': isActive,
      'syncStatus': syncStatus.name,
      'isSynced': syncStatus == SyncStatus.synced,
      'updatedAt': updatedAt,
      'createdAt': createdAt,
      'description': description,
      'imageUrl': imageUrl,
      'minStockLevel': minStockLevel,
      'defaultSupplierId': defaultSupplierId,
      'defaultSupplierName': defaultSupplierName,
      'cgstPercent': cgstPercent,
      'sgstPercent': sgstPercent,
      'hsnCode': hsnCode,
      'purchaseTaxInclusive': purchaseTaxInclusive,
      'saleTaxInclusive': saleTaxInclusive,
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
    };
  }

  // Copy with modifications (marks as updated if already synced)
  ProductEntity copyWith({
    int? id,
    String? serverId,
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
    SyncStatus? syncStatus,
    DateTime? updatedAt,
    DateTime? createdAt,
    String? description,
    String? imageUrl,
    int? minStockLevel,
    String? defaultSupplierId,
    String? defaultSupplierName,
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
    bool clearUnit = false,
    bool clearDescription = false,
    bool clearMinStockLevel = false,
  }) {
    final entity = ProductEntity(
      serverId: serverId ?? this.serverId,
      indexNo: indexNo ?? this.indexNo,
      name: name ?? this.name,
      companyName: companyName ?? this.companyName,
      category: category ?? this.category,
      barcode: barcode ?? this.barcode,
      purchasePrice: purchasePrice ?? this.purchasePrice,
      salesPrice: salesPrice ?? this.salesPrice,
      currentStock: currentStock ?? this.currentStock,
      unit: clearUnit ? null : (unit ?? this.unit),
      isActive: isActive ?? this.isActive,
      syncStatus: syncStatus ?? this.syncStatus,
      updatedAt: updatedAt ?? DateTime.now(),
      createdAt: createdAt ?? this.createdAt,
      description: clearDescription ? null : (description ?? this.description),
      imageUrl: imageUrl ?? this.imageUrl,
      minStockLevel: clearMinStockLevel
          ? null
          : (minStockLevel ?? this.minStockLevel),
      defaultSupplierId: defaultSupplierId ?? this.defaultSupplierId,
      defaultSupplierName: defaultSupplierName ?? this.defaultSupplierName,
      cgstPercent: cgstPercent ?? this.cgstPercent,
      sgstPercent: sgstPercent ?? this.sgstPercent,
      hsnCode: hsnCode ?? this.hsnCode,
      purchaseTaxInclusive: clearPurchaseTaxInclusive
          ? null
          : (purchaseTaxInclusive ?? this.purchaseTaxInclusive),
      saleTaxInclusive: clearSaleTaxInclusive
          ? null
          : (saleTaxInclusive ?? this.saleTaxInclusive),
      customFieldsJson: customFieldsJson ?? this.customFieldsJson,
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
    );
    entity.id = id ?? this.id;
    return entity;
  }

  // Check if product needs sync
  bool get needsSync => syncStatus != SyncStatus.synced;

  // Check if product is marked for deletion
  bool get isMarkedForDeletion => syncStatus == SyncStatus.deleted;

  @override
  String toString() {
    return 'ProductEntity(id: $id, serverId: $serverId, name: $name, syncStatus: $syncStatus)';
  }
}
