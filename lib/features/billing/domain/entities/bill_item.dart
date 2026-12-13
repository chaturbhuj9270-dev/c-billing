import 'package:flutter/foundation.dart';
// Represents an individual item in a bill
class BillItem {
  final String id;
  final String billId;
  final String productId;
  final String productName;
  final String? companyName; // Product company/brand name
  final double
  purchasePrice; // Cost price at time of sale for profit calculation
  final double sellingPrice;
  final double
  quantity; // Changed to double to support decimal quantities (e.g., 0.5 kg)
  final double subtotal;
  final double
  returnedQuantity; // Track how many units have been returned (changed to double)
  final double cgstPercent; // Per-product CGST percentage
  final double sgstPercent; // Per-product SGST percentage
  /// When false, this sale line is untaxed without changing product master rates.
  /// Omitted / null in old JSON → true.
  final bool gstApplied;
  final String? hsnCode; // HSN code for GST compliance
  final String? unit; // Base unit (kg, ltr, pcs, Tablet, etc.)
  final String? sellUnit; // Unit used for sale (kg, gm, Strip, Tablet, …)
  /// Pack size when product supports bulk↔loose (stock qty is always base).
  final int unitsPerPack;
  // Salesperson token for this line (cloth collection - per product).
  final int? employeeToken;

  BillItem({
    required this.id,
    required this.billId,
    required this.productId,
    required this.productName,
    this.companyName,
    this.purchasePrice = 0.0,
    required this.sellingPrice,
    required this.quantity,
    required this.subtotal,
    this.returnedQuantity = 0,
    this.cgstPercent = 0.0,
    this.sgstPercent = 0.0,
    this.gstApplied = true,
    this.hsnCode,
    this.unit,
    this.sellUnit,
    this.unitsPerPack = 1,
    this.employeeToken,
  });

  /// Rates used for tax math (zero when [gstApplied] is false).
  double get effectiveCgstPercent => gstApplied ? cgstPercent : 0.0;
  double get effectiveSgstPercent => gstApplied ? sgstPercent : 0.0;

  // CGST amount computed from subtotal
  double get cgstAmount => subtotal * effectiveCgstPercent / 100;

  // SGST amount computed from subtotal
  double get sgstAmount => subtotal * effectiveSgstPercent / 100;

  // Total GST amount for this item
  double get totalGstAmount => cgstAmount + sgstAmount;

  // Calculate profit for this item (before any bill-level discount)
  double get itemProfit => (sellingPrice - purchasePrice) * quantity;

  // Get remaining quantity that can still be returned
  double get remainingQuantity => quantity - returnedQuantity;

  // Display/legacy helper — FIFO uses [quantity] (double) directly.
  // Rounds only for integer UI contexts; does not force min 1.
  int get quantityInt {
    if (quantity <= 0) return 0;
    return quantity.round();
  }

  // Get display quantity with appropriate unit conversion (gm/ml or pack↔base).
  String get displayQuantity {
    String fmt(double q) {
      if (q == q.roundToDouble()) return q.toInt().toString();
      var s = q.toStringAsFixed(3);
      s = s.replaceFirst(RegExp(r'0+$'), '');
      s = s.replaceFirst(RegExp(r'\.$'), '');
      return s;
    }

    if (sellUnit == 'gm' && unit?.toLowerCase() == 'kg') {
      return '${fmt(quantity * 1000)} gm';
    }
    if (sellUnit == 'ml' && unit?.toLowerCase() == 'ltr') {
      return '${fmt(quantity * 1000)} ml';
    }
    final pack = unitsPerPack < 1 ? 1 : unitsPerPack;
    final sellingPack = pack > 1 &&
        sellUnit != null &&
        sellUnit!.trim().isNotEmpty &&
        unit != null &&
        sellUnit!.trim().toLowerCase() != unit!.trim().toLowerCase() &&
        sellUnit != 'gm' &&
        sellUnit != 'ml';
    if (sellingPack) {
      final q = quantity / pack;
      final label = sellUnit!.trim();
      return '${q == q.roundToDouble() ? q.toInt() : q.toStringAsFixed(2)} $label';
    }
    if (unit != null && unit!.isNotEmpty) {
      return '${quantity == quantity.roundToDouble() ? quantity.toInt() : quantity.toStringAsFixed(2)} ${sellUnit ?? unit}';
    }
    return quantity == quantity.roundToDouble()
        ? quantity.toInt().toString()
        : quantity.toStringAsFixed(2);
  }

  // Get the display unit string
  String get displayUnit => sellUnit ?? unit ?? '';

  // Check if this item is fully returned
  bool get isFullyReturned =>
      returnedQuantity >=
      quantity - 0.001; // Small tolerance for floating point

  // Check if this item has been partially returned
  bool get isPartiallyReturned =>
      returnedQuantity > 0.001 &&
      returnedQuantity < quantity - 0.001; // Small tolerance for floating point

  static bool _parseGstApplied(dynamic raw) {
    if (raw == null) return true;
    if (raw is bool) return raw;
    if (raw is num) return raw != 0;
    if (raw is String) {
      final n = raw.trim().toLowerCase();
      if (const ['false', '0', 'no', 'n'].contains(n)) return false;
      if (const ['true', '1', 'yes', 'y'].contains(n)) return true;
    }
    return true;
  }

  // Factory constructor to create from JSON (for Firebase)
  factory BillItem.fromJson(Map<String, dynamic> json) {
    try {
      return BillItem(
        id: (json['id'] ?? '') as String,
        billId: (json['billId'] ?? '') as String,
        productId: (json['productId'] ?? '') as String,
        productName: (json['productName'] ?? '') as String,
        companyName: json['companyName'] as String?,
        purchasePrice: ((json['purchasePrice'] ?? 0) as num).toDouble(),
        sellingPrice: ((json['sellingPrice'] ?? 0) as num).toDouble(),
        quantity: ((json['quantity'] ?? 0) as num).toDouble(),
        subtotal: ((json['subtotal'] ?? 0) as num).toDouble(),
        returnedQuantity: ((json['returnedQuantity'] ?? 0) as num).toDouble(),
        cgstPercent: ((json['cgstPercent'] ?? 0) as num).toDouble(),
        sgstPercent: ((json['sgstPercent'] ?? 0) as num).toDouble(),
        gstApplied: _parseGstApplied(json['gstApplied']),
        hsnCode: json['hsnCode'] as String?,
        unit: json['unit'] as String?,
        sellUnit: json['sellUnit'] as String?,
        unitsPerPack: (json['unitsPerPack'] as num?)?.toInt() ?? 1,
        employeeToken: _parseToken(json['employeeToken']),
      );
    } catch (e) {
      debugPrint('[ERROR] Failed to parse BillItem from JSON: $json');
      debugPrint('[ERROR] Error details: $e');
      return BillItem(
        id: json['id']?.toString() ?? '',
        billId: json['billId']?.toString() ?? '',
        productId: json['productId']?.toString() ?? '',
        productName: json['productName']?.toString() ?? 'Unknown Product',
        companyName: json['companyName']?.toString(),
        purchasePrice: 0.0,
        sellingPrice: 0.0,
        quantity: 0,
        subtotal: 0.0,
        returnedQuantity: 0,
      );
    }
  }

  // Convert to JSON for Firebase
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'billId': billId,
      'productId': productId,
      'productName': productName,
      'companyName': companyName,
      'purchasePrice': purchasePrice,
      'sellingPrice': sellingPrice,
      'quantity': quantity,
      'subtotal': subtotal,
      'returnedQuantity': returnedQuantity,
      'cgstPercent': cgstPercent,
      'sgstPercent': sgstPercent,
      'gstApplied': gstApplied,
      'hsnCode': hsnCode,
      'unit': unit,
      'sellUnit': sellUnit,
      'unitsPerPack': unitsPerPack,
      if (employeeToken != null) 'employeeToken': employeeToken,
    };
  }

  static int? _parseToken(dynamic raw) {
    if (raw == null) return null;
    if (raw is int) return raw > 0 ? raw : null;
    return int.tryParse('$raw');
  }

  // Copy with modifications
  BillItem copyWith({
    String? id,
    String? billId,
    String? productId,
    String? productName,
    String? companyName,
    double? purchasePrice,
    double? sellingPrice,
    double? quantity,
    double? subtotal,
    double? returnedQuantity,
    double? cgstPercent,
    double? sgstPercent,
    bool? gstApplied,
    String? hsnCode,
    String? unit,
    String? sellUnit,
    int? unitsPerPack,
    int? employeeToken,
    bool clearEmployeeToken = false,
  }) {
    return BillItem(
      id: id ?? this.id,
      billId: billId ?? this.billId,
      productId: productId ?? this.productId,
      productName: productName ?? this.productName,
      companyName: companyName ?? this.companyName,
      purchasePrice: purchasePrice ?? this.purchasePrice,
      sellingPrice: sellingPrice ?? this.sellingPrice,
      quantity: quantity ?? this.quantity,
      subtotal: subtotal ?? this.subtotal,
      returnedQuantity: returnedQuantity ?? this.returnedQuantity,
      cgstPercent: cgstPercent ?? this.cgstPercent,
      sgstPercent: sgstPercent ?? this.sgstPercent,
      gstApplied: gstApplied ?? this.gstApplied,
      hsnCode: hsnCode ?? this.hsnCode,
      unit: unit ?? this.unit,
      sellUnit: sellUnit ?? this.sellUnit,
      unitsPerPack: unitsPerPack ?? this.unitsPerPack,
      employeeToken: clearEmployeeToken
          ? null
          : (employeeToken ?? this.employeeToken),
    );
  }

  // Create a bill item with auto-calculated subtotal
  static BillItem create({
    String id = '',
    String billId = '',
    required String productId,
    required String productName,
    String? companyName,
    double purchasePrice = 0.0,
    required double sellingPrice,
    required double quantity,
    double returnedQuantity = 0,
    double cgstPercent = 0.0,
    double sgstPercent = 0.0,
    bool gstApplied = true,
    String? hsnCode,
    String? unit,
    String? sellUnit,
    int unitsPerPack = 1,
    int? employeeToken,
  }) {
    return BillItem(
      id: id,
      billId: billId,
      productId: productId,
      productName: productName,
      companyName: companyName,
      purchasePrice: purchasePrice,
      sellingPrice: sellingPrice,
      quantity: quantity,
      subtotal: sellingPrice * quantity,
      returnedQuantity: returnedQuantity,
      cgstPercent: cgstPercent,
      sgstPercent: sgstPercent,
      gstApplied: gstApplied,
      hsnCode: hsnCode,
      unit: unit,
      sellUnit: sellUnit,
      unitsPerPack: unitsPerPack < 1 ? 1 : unitsPerPack,
      employeeToken: employeeToken,
    );
  }

  @override
  String toString() {
    return 'BillItem(id: $id, productName: $productName, qty: $quantity, subtotal: $subtotal)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is BillItem &&
        other.id == id &&
        other.billId == billId &&
        other.productId == productId;
  }

  @override
  int get hashCode => id.hashCode ^ billId.hashCode ^ productId.hashCode;
}
