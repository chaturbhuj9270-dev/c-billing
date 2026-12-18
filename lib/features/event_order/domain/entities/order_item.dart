import 'package:uuid/uuid.dart';
import '../../../billing/domain/entities/bill_tax_settings.dart';
import '../../../inventory_management/domain/entities/product.dart';
import '../../../product/offline/entities/product_entity.dart';

// Represents a product item in a sales order Note: Stock is NOT deducted when creating order. Only when converting to bill.
class OrderItem {
  // Unique identifier for this order item
  final String id;

  // Product ID
  final String productId;

  // Product name
  final String productName;

  // HSN code (if applicable)
  final String? hsnCode;

  // Quantity ordered
  final int quantity;

  // Rate per unit
  final double rate;

  // Discount percentage (0-100)
  final double discountPercent;

  // Discount amount
  final double discountAmount;

  // CGST percentage
  final double cgstPercent;

  // SGST percentage
  final double sgstPercent;

  /// When false, this order line is untaxed without changing product master rates.
  /// Omitted / null in old JSON → true.
  final bool gstApplied;

  /// When true, [rate] is tax-inclusive (line total ≈ afterDiscount; tax extracted).
  /// Omitted / null in old JSON → false (exclude GST — legacy add-on tax).
  final bool isTaxInclusive;

  // CGST amount
  final double cgstAmount;

  // SGST amount
  final double sgstAmount;

  // Total tax amount
  final double taxAmount;

  // Subtotal before tax and discount
  final double subtotal;

  // Total amount after discount and tax
  final double total;

  const OrderItem({
    required this.id,
    required this.productId,
    required this.productName,
    this.hsnCode,
    required this.quantity,
    required this.rate,
    this.discountPercent = 0.0,
    this.discountAmount = 0.0,
    this.cgstPercent = 0.0,
    this.sgstPercent = 0.0,
    this.gstApplied = true,
    this.isTaxInclusive = false,
    this.cgstAmount = 0.0,
    this.sgstAmount = 0.0,
    this.taxAmount = 0.0,
    required this.subtotal,
    required this.total,
  });

  static bool _parseGstApplied(dynamic raw) {
    if (raw == null) return true;
    if (raw is bool) return raw;
    if (raw is num) return raw != 0;
    if (raw is String) {
      final n = raw.trim().toLowerCase();
      if (const ['false', '0', 'no', 'n'].contains(n)) return false;
    }
    return true;
  }

  static bool _parseIsTaxInclusive(dynamic raw) {
    if (raw == null) return false;
    if (raw is bool) return raw;
    if (raw is num) return raw != 0;
    if (raw is String) {
      final n = raw.trim().toLowerCase();
      if (const ['true', '1', 'yes', 'y'].contains(n)) return true;
    }
    return false;
  }

  /// Maps order GST mode for factories. [gstApplied] false still zeros tax.
  static GstMode resolveLineGstMode({
    required GstMode gstMode,
    required bool gstApplied,
  }) {
    if (!gstApplied || gstMode == GstMode.noGst) return GstMode.noGst;
    return gstMode;
  }

  // Create from product with calculated values
  factory OrderItem.fromProductData({
    required String id,
    required String productId,
    required String productName,
    String? hsnCode,
    required int quantity,
    required double rate,
    double discountPercent = 0.0,
    double cgstPercent = 0.0,
    double sgstPercent = 0.0,
    bool gstApplied = true,
    GstMode gstMode = GstMode.excludeGst,
  }) {
    final subtotal = quantity * rate;
    final discountAmount = subtotal * (discountPercent / 100);
    final afterDiscount = subtotal - discountAmount;
    final effectiveCgst = gstApplied ? cgstPercent : 0.0;
    final effectiveSgst = gstApplied ? sgstPercent : 0.0;
    final lineMode = resolveLineGstMode(
      gstMode: gstMode,
      gstApplied: gstApplied,
    );

    late final double cgstAmount;
    late final double sgstAmount;
    late final double taxAmount;
    late final double total;
    late final bool isTaxInclusive;

    // Persist inclusive preference from the requested mode even when tax is
    // zeroed (gstApplied:false or order noGst) so line toggles can restore it.
    isTaxInclusive = gstMode == GstMode.includeGst;

    if (lineMode == GstMode.noGst) {
      cgstAmount = 0.0;
      sgstAmount = 0.0;
      taxAmount = 0.0;
      total = afterDiscount;
    } else if (lineMode == GstMode.includeGst) {
      final combined = effectiveCgst + effectiveSgst;
      if (combined > 0) {
        final base = afterDiscount / (1 + combined / 100);
        cgstAmount = base * (effectiveCgst / 100);
        sgstAmount = base * (effectiveSgst / 100);
      } else {
        cgstAmount = 0.0;
        sgstAmount = 0.0;
      }
      taxAmount = cgstAmount + sgstAmount;
      // Inclusive: customer pays the entered rate; tax is extracted for books/PDF.
      total = afterDiscount;
    } else {
      // excludeGst — add tax on afterDiscount (legacy / default)
      cgstAmount = afterDiscount * (effectiveCgst / 100);
      sgstAmount = afterDiscount * (effectiveSgst / 100);
      taxAmount = cgstAmount + sgstAmount;
      total = afterDiscount + taxAmount;
    }

    return OrderItem(
      id: id,
      productId: productId,
      productName: productName,
      hsnCode: hsnCode,
      quantity: quantity,
      rate: rate,
      discountPercent: discountPercent,
      discountAmount: discountAmount,
      cgstPercent: cgstPercent,
      sgstPercent: sgstPercent,
      gstApplied: gstApplied,
      isTaxInclusive: isTaxInclusive,
      cgstAmount: cgstAmount,
      sgstAmount: sgstAmount,
      taxAmount: taxAmount,
      subtotal: subtotal,
      total: total,
    );
  }

  // Create from Product domain entity
  factory OrderItem.fromProduct({
    required Product product,
    required int quantity,
    double? rate,
    double discountPercent = 0.0,
    GstMode gstMode = GstMode.excludeGst,
  }) {
    final uuid = const Uuid();
    final actualRate = rate ?? product.salesPrice;

    return OrderItem.fromProductData(
      id: uuid.v4(),
      productId: product.id,
      productName: product.name,
      hsnCode: product.hsnCode,
      quantity: quantity,
      rate: actualRate,
      discountPercent: discountPercent,
      cgstPercent: product.cgstPercent,
      sgstPercent: product.sgstPercent,
      gstMode: gstMode,
    );
  }

  // Create from ProductEntity (offline entity)
  factory OrderItem.fromProductEntity({
    required ProductEntity entity,
    required int quantity,
    double? rate,
    double discountPercent = 0.0,
    GstMode gstMode = GstMode.excludeGst,
  }) {
    final uuid = const Uuid();
    final actualRate = rate ?? entity.salesPrice;

    return OrderItem.fromProductData(
      id: uuid.v4(),
      productId: entity.serverId ?? 'local_${entity.id}',
      productName: entity.name,
      hsnCode: entity.hsnCode,
      quantity: quantity,
      rate: actualRate,
      discountPercent: discountPercent,
      cgstPercent: entity.cgstPercent,
      sgstPercent: entity.sgstPercent,
      gstMode: gstMode,
    );
  }

  /// GstMode used when recalculating this line (chips / qty edits).
  GstMode get lineGstMode {
    if (!gstApplied) return GstMode.noGst;
    return isTaxInclusive ? GstMode.includeGst : GstMode.excludeGst;
  }

  // Create a copy with updated fields and recalculations
  OrderItem copyWith({
    String? id,
    String? productId,
    String? productName,
    String? hsnCode,
    int? quantity,
    double? rate,
    double? discountPercent,
    double? cgstPercent,
    double? sgstPercent,
    bool? gstApplied,
    GstMode? gstMode,
  }) {
    final newQuantity = quantity ?? this.quantity;
    final newRate = rate ?? this.rate;
    final newDiscountPercent = discountPercent ?? this.discountPercent;
    final newCgstPercent = cgstPercent ?? this.cgstPercent;
    final newSgstPercent = sgstPercent ?? this.sgstPercent;
    final newGstApplied = gstApplied ?? this.gstApplied;
    // Prefer explicit mode; otherwise keep inclusive/exclusive so gstApplied
    // toggles do not lose the order GST mode.
    final newGstMode = gstMode ??
        (isTaxInclusive ? GstMode.includeGst : GstMode.excludeGst);

    return OrderItem.fromProductData(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      productName: productName ?? this.productName,
      hsnCode: hsnCode ?? this.hsnCode,
      quantity: newQuantity,
      rate: newRate,
      discountPercent: newDiscountPercent,
      cgstPercent: newCgstPercent,
      sgstPercent: newSgstPercent,
      gstApplied: newGstApplied,
      gstMode: newGstMode,
    );
  }

  // Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'productId': productId,
      'productName': productName,
      'hsnCode': hsnCode,
      'quantity': quantity,
      'rate': rate,
      'discountPercent': discountPercent,
      'discountAmount': discountAmount,
      'cgstPercent': cgstPercent,
      'sgstPercent': sgstPercent,
      'gstApplied': gstApplied,
      'isTaxInclusive': isTaxInclusive,
      'cgstAmount': cgstAmount,
      'sgstAmount': sgstAmount,
      'taxAmount': taxAmount,
      'subtotal': subtotal,
      'total': total,
    };
  }

  // Create from JSON
  factory OrderItem.fromJson(Map<String, dynamic> json) {
    final gstApplied = _parseGstApplied(json['gstApplied']);
    final isTaxInclusive = _parseIsTaxInclusive(json['isTaxInclusive']);
    // Pass include/exclude so isTaxInclusive survives; gstApplied:false zeros tax.
    final gstMode =
        isTaxInclusive ? GstMode.includeGst : GstMode.excludeGst;
    // Recompute from rates so gstApplied:false zeros tax even on old rows.
    return OrderItem.fromProductData(
      id: json['id'] as String,
      productId: json['productId'] as String? ?? '',
      productName: json['productName'] as String? ?? '',
      hsnCode: json['hsnCode'] as String?,
      quantity: json['quantity'] as int? ?? 0,
      rate: (json['rate'] as num?)?.toDouble() ?? 0.0,
      discountPercent: (json['discountPercent'] as num?)?.toDouble() ?? 0.0,
      cgstPercent: (json['cgstPercent'] as num?)?.toDouble() ?? 0.0,
      sgstPercent: (json['sgstPercent'] as num?)?.toDouble() ?? 0.0,
      gstApplied: gstApplied,
      gstMode: gstMode,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is OrderItem && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
