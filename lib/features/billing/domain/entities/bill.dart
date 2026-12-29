import 'package:flutter/foundation.dart';
import 'bill_item.dart';
import 'bill_extra_charge.dart';
import 'bill_service_charge.dart';
import 'package:c_billing/features/billing/domain/sale_return_math.dart';
import 'package:c_billing/features/billing/offline/entities/bill_entity.dart';
import 'package:c_billing/features/billing/domain/utils/bill_display_number.dart';

// Payment status of a bill
enum PaymentStatus {
  // Full amount received at time of sale
  paid,

  // Partial payment received, some amount pending
  partiallyPaid,

  // No payment received, full amount pending
  pending,
}

// Represents a sales bill containing multiple items sold to a customer
class Bill {
  final String id;

  /// Stable Drift row id used for [billNumber]. Survives serverId assignment.
  final int? localId;

  final String? customerId;
  final String? customerName;
  final String? customerContact;
  final List<BillItem> items;
  final double totalQuantity;
  final double totalAmount;
  final double discountAmount;
  final double discountPercent;
  final double finalAmount;
  final DateTime billDate;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? notes;
  final bool returnStatus;
  final DateTime? returnDate;

  // Payment status of the bill
  final PaymentStatus paymentStatus;

  // Amount already paid for this bill
  final double paidAmount;

  // Amount still pending for this bill
  final double pendingAmount;

  // ═══════════════════ GST Fields ═══════════════════ Whether GST was applied to this bill
  final bool isGstApplied;

  // Whether GST is inclusive (true) or exclusive (false)
  final bool isTaxInclusive;

  // CGST percentage applied
  final double cgstPercent;

  // SGST percentage applied
  final double sgstPercent;

  // IGST percentage applied (interstate)
  final double igstPercent;

  // Other tax percentage applied
  final double otherTaxPercent;

  // Other tax name (e.g., "Cess")
  final String otherTaxName;

  // Calculated CGST amount
  final double cgstAmount;

  // Calculated SGST amount
  final double sgstAmount;

  // Calculated IGST amount
  final double igstAmount;

  // Calculated other tax amount
  final double otherTaxAmount;

  // Total tax amount (CGST + SGST + IGST + Other)
  final double totalTaxAmount;

  /// Customer GSTIN snapshot for GSTR-1 B2B
  final String? customerGstin;

  /// Place of supply state code
  final String? placeOfSupply;

  /// Interstate supply (IGST applied)
  final bool isInterstate;

  // Extra charges (labour, service, etc.)
  final List<BillExtraCharge> extraCharges;

  // How the customer paid (CASH / UPI / CARD / …)
  final String paymentMode;

  // Pharmacy prescription details (null when not captured)
  final String? patientName;
  final String? doctorName;
  final String? rxNumber;

  // Whether the bill is synced with the server
  final bool isSynced;

  Bill({
    required this.id,
    this.localId,
    this.customerId,
    this.customerName,
    this.customerContact,
    required this.items,
    required this.totalQuantity,
    required this.totalAmount,
    this.discountAmount = 0.0,
    this.discountPercent = 0.0,
    required this.finalAmount,
    required this.billDate,
    required this.createdAt,
    required this.updatedAt,
    this.notes,
    this.returnStatus = false,
    this.returnDate,
    this.paymentStatus = PaymentStatus.paid,
    this.paidAmount = 0.0,
    this.pendingAmount = 0.0,
    this.isGstApplied = false,
    this.isTaxInclusive = false,
    this.cgstPercent = 0.0,
    this.sgstPercent = 0.0,
    this.igstPercent = 0.0,
    this.otherTaxPercent = 0.0,
    this.otherTaxName = '',
    this.cgstAmount = 0.0,
    this.sgstAmount = 0.0,
    this.igstAmount = 0.0,
    this.otherTaxAmount = 0.0,
    this.totalTaxAmount = 0.0,
    this.customerGstin,
    this.placeOfSupply,
    this.isInterstate = false,
    this.extraCharges = const [],
    this.paymentMode = 'CASH',
    this.patientName,
    this.doctorName,
    this.rxNumber,
    this.isSynced = true,
  });

  bool get hasPrescriptionDetails =>
      [patientName, doctorName, rxNumber]
          .any((v) => v != null && v.trim().isNotEmpty);

  double get extraChargesTotal =>
      extraCharges.fold(0.0, (sum, c) => sum + c.amount);

  // Factory constructor to create from JSON (for Firebase)
  factory Bill.fromJson(Map<String, dynamic> json) {
    try {
      List<BillItem> billItems = [];
      if (json['items'] != null) {
        billItems = (json['items'] as List)
            .map((item) => BillItem.fromJson(item as Map<String, dynamic>))
            .toList();
      }

      final totalAmount = ((json['totalAmount'] ?? 0) as num).toDouble();
      final discountAmount = ((json['discountAmount'] ?? 0) as num).toDouble();
      final discountPercent = ((json['discountPercent'] ?? 0) as num)
          .toDouble();
      final finalAmount = ((json['finalAmount'] ?? totalAmount) as num)
          .toDouble();

      List<BillExtraCharge> charges = [];
      final rawCharges = json['extraCharges'];
      if (rawCharges is List) {
        charges = rawCharges
            .whereType<Map>()
            .map((e) => BillExtraCharge.fromJson(Map<String, dynamic>.from(e)))
            .where((c) => c.label.trim().isNotEmpty)
            .toList();
      }

      return Bill(
        id: (json['id'] ?? '') as String,
        localId: (json['localId'] as num?)?.toInt(),
        customerId: json['customerId'] as String?,
        customerName: json['customerName'] as String?,
        customerContact: json['customerContact'] as String?,
        items: billItems,
        totalQuantity: ((json['totalQuantity'] ?? 0) as num).toDouble(),
        totalAmount: totalAmount,
        discountAmount: discountAmount,
        discountPercent: discountPercent,
        finalAmount: finalAmount,
        billDate: json['billDate'] != null
            ? DateTime.parse(json['billDate'] as String)
            : DateTime.now(),
        createdAt: json['createdAt'] != null
            ? DateTime.parse(json['createdAt'] as String)
            : DateTime.now(),
        updatedAt: json['updatedAt'] != null
            ? DateTime.parse(json['updatedAt'] as String)
            : DateTime.now(),
        notes: json['notes'] as String?,
        returnStatus: (json['returnStatus'] ?? false) as bool,
        returnDate: json['returnDate'] != null
            ? DateTime.parse(json['returnDate'] as String)
            : null,
        paymentStatus: _parsePaymentStatus(json['paymentStatus'] as String?),
        paidAmount: ((json['paidAmount'] ?? 0) as num).toDouble(),
        pendingAmount: ((json['pendingAmount'] ?? 0) as num).toDouble(),
        isGstApplied: (json['isGstApplied'] ?? false) as bool,
        isTaxInclusive: (json['isTaxInclusive'] ?? false) as bool,
        cgstPercent: ((json['cgstPercent'] ?? 0) as num).toDouble(),
        sgstPercent: ((json['sgstPercent'] ?? 0) as num).toDouble(),
        igstPercent: ((json['igstPercent'] ?? 0) as num).toDouble(),
        otherTaxPercent: ((json['otherTaxPercent'] ?? 0) as num).toDouble(),
        otherTaxName: (json['otherTaxName'] ?? '') as String,
        cgstAmount: ((json['cgstAmount'] ?? 0) as num).toDouble(),
        sgstAmount: ((json['sgstAmount'] ?? 0) as num).toDouble(),
        igstAmount: ((json['igstAmount'] ?? 0) as num).toDouble(),
        otherTaxAmount: ((json['otherTaxAmount'] ?? 0) as num).toDouble(),
        totalTaxAmount: ((json['totalTaxAmount'] ?? 0) as num).toDouble(),
        customerGstin: json['customerGstin'] as String?,
        placeOfSupply: json['placeOfSupply'] as String?,
        isInterstate: (json['isInterstate'] ?? false) as bool,
        extraCharges: charges,
        paymentMode: (json['paymentMode'] as String?)?.trim().isNotEmpty == true
            ? (json['paymentMode'] as String).trim().toUpperCase()
            : 'CASH',
        patientName: json['patientName'] as String?,
        doctorName: json['doctorName'] as String?,
        rxNumber: json['rxNumber'] as String?,
      );
    } catch (e) {
      debugPrint('[ERROR] Failed to parse Bill from JSON: $json');
      debugPrint('[ERROR] Error details: $e');
      return Bill(
        id: json['id']?.toString() ?? '',
        localId: null,
        customerId: null,
        customerName: null,
        customerContact: null,
        items: [],
        totalQuantity: 0,
        totalAmount: 0.0,
        discountAmount: 0.0,
        discountPercent: 0.0,
        finalAmount: 0.0,
        billDate: DateTime.now(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        notes: null,
        returnStatus: false,
        returnDate: null,
        paymentStatus: PaymentStatus.paid,
        paidAmount: 0.0,
        pendingAmount: 0.0,
      );
    }
  }

  // Factory constructor to create from BillEntity (for offline-first)
  factory Bill.fromBillEntity(BillEntity entity) {
    // Convert embedded bill items to domain BillItem
    final lineKeys = BillItemEmbedded.lineKeys(entity.items, entity.id);
    final billItems = entity.items.asMap().entries.map((entry) {
      final index = entry.key;
      final item = entry.value;
      return BillItem(
        id: lineKeys[index],
        billId: entity.serverId ?? entity.id.toString(),
        productId: item.productId ?? '',
        productName: item.productName ?? '',
        purchasePrice: item.purchasePrice,
        sellingPrice: item.sellingPrice,
        quantity: item.quantity,
        subtotal: item.subtotal,
        returnedQuantity: item.returnedQuantity,
        hsnCode: item.hsnCode,
        cgstPercent: item.cgstPercent,
        sgstPercent: item.sgstPercent,
        unit: item.unit,
        sellUnit: item.sellUnit,
        unitsPerPack: item.unitsPerPack,
        innerUnit: item.innerUnit,
        baseQtyPerInner: item.baseQtyPerInner,
        employeeToken: item.employeeToken,
        batchLocalId: item.batchLocalId,
        batchNumber: item.batchNumber,
        expiryDate: item.expiryDate,
        mrp: item.mrp,
        drugSchedule: item.drugSchedule,
      );
    }).toList();

    // Convert BillPaymentStatus to PaymentStatus
    PaymentStatus paymentStatus;
    switch (entity.paymentStatus) {
      case BillPaymentStatus.paid:
        paymentStatus = PaymentStatus.paid;
        break;
      case BillPaymentStatus.partiallyPaid:
        paymentStatus = PaymentStatus.partiallyPaid;
        break;
      case BillPaymentStatus.pending:
        paymentStatus = PaymentStatus.pending;
        break;
    }

    return Bill(
      id: entity.serverId ?? entity.id.toString(),
      localId: entity.id,
      customerId: entity.customerId,
      customerName: entity.customerName,
      customerContact: entity.customerContact,
      items: billItems,
      totalQuantity: entity.totalQuantity,
      totalAmount: entity.totalAmount,
      discountAmount: entity.discountAmount,
      discountPercent: entity.discountPercent,
      finalAmount: entity.finalAmount,
      billDate: entity.billDate,
      createdAt: entity.createdAt,
      updatedAt: entity.updatedAt,
      notes: entity.notes,
      returnStatus: entity.returnStatus,
      returnDate: entity.returnDate,
      paymentStatus: paymentStatus,
      paidAmount: entity.paidAmount,
      pendingAmount: entity.pendingAmount,
      isGstApplied: entity.isGstApplied,
      isTaxInclusive: entity.isTaxInclusive,
      cgstPercent: entity.cgstPercent,
      sgstPercent: entity.sgstPercent,
      igstPercent: entity.igstPercent,
      otherTaxPercent: entity.otherTaxPercent,
      otherTaxName: entity.otherTaxName ?? '',
      cgstAmount: entity.cgstAmount,
      sgstAmount: entity.sgstAmount,
      igstAmount: entity.igstAmount,
      otherTaxAmount: entity.otherTaxAmount,
      totalTaxAmount: entity.totalTaxAmount,
      customerGstin: entity.customerGstin,
      placeOfSupply: entity.placeOfSupply,
      isInterstate: entity.isInterstate,
      extraCharges: entity.extraCharges,
      paymentMode: entity.paymentMode,
      patientName: entity.patientName,
      doctorName: entity.doctorName,
      rxNumber: entity.rxNumber,
      isSynced: entity.syncStatus == BillSyncStatus.synced,
    );
  }

  // Parse payment status from string
  static PaymentStatus _parsePaymentStatus(String? status) {
    switch (status) {
      case 'paid':
        return PaymentStatus.paid;
      case 'partiallyPaid':
        return PaymentStatus.partiallyPaid;
      case 'pending':
        return PaymentStatus.pending;
      default:
        return PaymentStatus.paid;
    }
  }

  // Convert to JSON for Firebase
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'customerId': customerId,
      'customerName': customerName,
      'customerContact': customerContact,
      'items': items.map((item) => item.toJson()).toList(),
      'totalQuantity': totalQuantity,
      'totalAmount': totalAmount,
      'discountAmount': discountAmount,
      'discountPercent': discountPercent,
      'finalAmount': finalAmount,
      'billDate': billDate.toIso8601String(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'notes': notes,
      'returnStatus': returnStatus,
      'returnDate': returnDate?.toIso8601String(),
      'paymentStatus': paymentStatus.name,
      'paidAmount': paidAmount,
      'pendingAmount': pendingAmount,
      'isGstApplied': isGstApplied,
      'isTaxInclusive': isTaxInclusive,
      'cgstPercent': cgstPercent,
      'sgstPercent': sgstPercent,
      'igstPercent': igstPercent,
      'otherTaxPercent': otherTaxPercent,
      'otherTaxName': otherTaxName,
      'cgstAmount': cgstAmount,
      'sgstAmount': sgstAmount,
      'igstAmount': igstAmount,
      'otherTaxAmount': otherTaxAmount,
      'totalTaxAmount': totalTaxAmount,
      'customerGstin': customerGstin,
      'placeOfSupply': placeOfSupply,
      'isInterstate': isInterstate,
      'extraCharges': extraCharges.map((c) => c.toJson()).toList(),
      'paymentMode': paymentMode,
      if (patientName != null) 'patientName': patientName,
      if (doctorName != null) 'doctorName': doctorName,
      if (rxNumber != null) 'rxNumber': rxNumber,
    };
  }

  // Copy with modifications
  Bill copyWith({
    String? id,
    int? localId,
    String? customerId,
    String? customerName,
    String? customerContact,
    List<BillItem>? items,
    double? totalQuantity,
    double? totalAmount,
    double? discountAmount,
    double? discountPercent,
    double? finalAmount,
    DateTime? billDate,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? notes,
    bool? returnStatus,
    DateTime? returnDate,
    PaymentStatus? paymentStatus,
    double? paidAmount,
    double? pendingAmount,
    bool? isGstApplied,
    bool? isTaxInclusive,
    double? cgstPercent,
    double? sgstPercent,
    double? igstPercent,
    double? otherTaxPercent,
    String? otherTaxName,
    double? cgstAmount,
    double? sgstAmount,
    double? igstAmount,
    double? otherTaxAmount,
    double? totalTaxAmount,
    String? customerGstin,
    String? placeOfSupply,
    bool? isInterstate,
    List<BillExtraCharge>? extraCharges,
    String? paymentMode,
    String? patientName,
    String? doctorName,
    String? rxNumber,
    bool? isSynced,
  }) {
    return Bill(
      id: id ?? this.id,
      localId: localId ?? this.localId,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      customerContact: customerContact ?? this.customerContact,
      items: items ?? this.items,
      totalQuantity: totalQuantity ?? this.totalQuantity,
      totalAmount: totalAmount ?? this.totalAmount,
      discountAmount: discountAmount ?? this.discountAmount,
      discountPercent: discountPercent ?? this.discountPercent,
      finalAmount: finalAmount ?? this.finalAmount,
      billDate: billDate ?? this.billDate,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      notes: notes ?? this.notes,
      returnStatus: returnStatus ?? this.returnStatus,
      returnDate: returnDate ?? this.returnDate,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      paidAmount: paidAmount ?? this.paidAmount,
      pendingAmount: pendingAmount ?? this.pendingAmount,
      isGstApplied: isGstApplied ?? this.isGstApplied,
      isTaxInclusive: isTaxInclusive ?? this.isTaxInclusive,
      cgstPercent: cgstPercent ?? this.cgstPercent,
      sgstPercent: sgstPercent ?? this.sgstPercent,
      igstPercent: igstPercent ?? this.igstPercent,
      otherTaxPercent: otherTaxPercent ?? this.otherTaxPercent,
      otherTaxName: otherTaxName ?? this.otherTaxName,
      cgstAmount: cgstAmount ?? this.cgstAmount,
      sgstAmount: sgstAmount ?? this.sgstAmount,
      igstAmount: igstAmount ?? this.igstAmount,
      otherTaxAmount: otherTaxAmount ?? this.otherTaxAmount,
      totalTaxAmount: totalTaxAmount ?? this.totalTaxAmount,
      customerGstin: customerGstin ?? this.customerGstin,
      placeOfSupply: placeOfSupply ?? this.placeOfSupply,
      isInterstate: isInterstate ?? this.isInterstate,
      extraCharges: extraCharges ?? this.extraCharges,
      paymentMode: paymentMode ?? this.paymentMode,
      patientName: patientName ?? this.patientName,
      doctorName: doctorName ?? this.doctorName,
      rxNumber: rxNumber ?? this.rxNumber,
      isSynced: isSynced ?? this.isSynced,
    );
  }

  // Stable display number: local Drift id when known (does not change after sync).
  String get billNumber {
    final lid = localId;
    if (lid != null && lid > 0) {
      return formatBillDisplayNumber(billDate: billDate, localId: lid);
    }
    return formatBillDisplayNumberFromId(billDate: billDate, id: id);
  }

  // Check if bill has customer information
  bool get hasCustomerInfo =>
      (customerName != null && customerName!.isNotEmpty) ||
      (customerContact != null && customerContact!.isNotEmpty);

  // Check if all items in the bill are fully returned
  bool get isFullyReturned => items.every((item) => item.isFullyReturned);

  // Check if any item has been partially or fully returned
  bool get hasAnyReturns => items.any((item) => item.returnedQuantity > 0.001);

  // Check if there are any items that can still be returned
  bool get hasReturnableItems =>
      items.any((item) => item.remainingQuantity > 0.001);

  // Get total returned quantity across all items
  double get totalReturnedQuantity =>
      items.fold(0.0, (total, item) => total + item.returnedQuantity);

  // Get total returned quantity as int (for display)
  int get totalReturnedQuantityInt => totalReturnedQuantity.round();

  /// Ratio of item list price → what customer was charged for items.
  /// Excludes labour/service extras so item returns do not refund them.
  double get itemChargeRatio => SaleReturnMath.productRatio(
    totalAmount: totalAmount,
    finalAmount: finalAmount,
    extraCharges: extraChargesTotal,
    serviceCharges: items
        .where((i) => BillServiceCharge.isServiceItem(productId: i.productId))
        .fold(0.0, (sum, i) => sum + i.sellingPrice * i.quantity),
  );

  /// Refund for [quantity] units of [item]. A service charge is given back at
  /// its own amount, products at [itemChargeRatio].
  double refundFor(BillItem item, double quantity) =>
      item.sellingPrice *
      quantity *
      (BillServiceCharge.isServiceItem(productId: item.productId)
          ? 1.0
          : itemChargeRatio);

  // Get total refund amount based on returned quantities (after discount/tax ratio)
  double get totalReturnedAmount => items.fold(
    0.0,
    (total, item) => total + refundFor(item, item.returnedQuantity),
  );

  @override
  String toString() {
    return 'Bill(id: $id, customer: $customerName, items: ${items.length}, total: $totalAmount)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Bill && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
