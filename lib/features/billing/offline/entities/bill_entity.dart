import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:c_billing/features/billing/domain/entities/bill_extra_charge.dart';
import 'package:c_billing/features/billing/domain/entities/bill_item.dart';
import 'package:c_billing/features/billing/domain/entities/bill_service_charge.dart';
import 'package:c_billing/features/billing/domain/sale_return_math.dart';

// Helper to parse DateTime from Firestore Timestamp or ISO8601 string
DateTime? _parseDateTimeHelper(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

// Sync status for delta sync logic
enum BillSyncStatus {
  // Newly created locally, not yet on server
  newRecord,

  // Modified locally after sync
  updated,

  // Marked for deletion, pending server delete
  deleted,

  // Fully synced with server
  synced,
}

// Payment status of a bill
enum BillPaymentStatus {
  // Full amount received at time of sale
  paid,

  // Partial payment received, some amount pending
  partiallyPaid,

  // No payment received, full amount pending
  pending,
}

// Embedded entity for bill items (stored within BillEntity)
class BillItemEmbedded {
  String? itemId;
  String? productId;
  String? productName;
  double purchasePrice;
  double sellingPrice;
  double
  quantity; // Changed to double to support fractional quantities (e.g., 0.5 kg)
  double subtotal;
  double returnedQuantity; // Changed to double to match quantity type
  String? hsnCode;
  double cgstPercent;
  double sgstPercent;
  double igstPercent;
  /// Omitted in old JSON → true (GST applied when rates &gt; 0).
  bool gstApplied;
  String? unit; // Base unit (kg, ltr, pcs)
  String? sellUnit; // Sale unit (gm, ml, kg, ltr, pcs, Strip, …)
  int unitsPerPack; // Pack size for bulk↔loose display (stock is base)
  /// Second sale unit and its size in base units (Feet = 0.3048 Meter).
  String? innerUnit;
  double? baseQtyPerInner;
  int? employeeToken; // Salesperson token for this line item
  int? batchLocalId; // Batch picked on the bill (deducted first)
  String? batchNumber;
  String? expiryDate; // yyyy-MM-dd
  double? mrp;
  String? drugSchedule; // H / H1 / X at sale time

  BillItemEmbedded({
    this.itemId,
    this.productId,
    this.productName,
    this.purchasePrice = 0.0,
    this.sellingPrice = 0.0,
    this.quantity = 0.0,
    this.subtotal = 0.0,
    this.returnedQuantity = 0.0,
    this.hsnCode,
    this.cgstPercent = 0.0,
    this.sgstPercent = 0.0,
    this.igstPercent = 0.0,
    this.gstApplied = true,
    this.unit,
    this.sellUnit,
    this.unitsPerPack = 1,
    this.innerUnit,
    this.baseQtyPerInner,
    this.employeeToken,
    this.batchLocalId,
    this.batchNumber,
    this.expiryDate,
    this.mrp,
    this.drugSchedule,
  });

  /// One different key per line of bill [billId]. Lines without an id, or with
  /// the id of an earlier line (one product from two batches), get their place
  /// in the bill, so returning one line never touches another.
  static List<String> lineKeys(List<BillItemEmbedded> items, int billId) {
    final seen = <String>{};
    return [
      for (final (index, item) in items.indexed)
        (item.itemId ?? '').isNotEmpty && seen.add(item.itemId!)
            ? item.itemId!
            : 'line_${billId}_$index',
    ];
  }

  Map<String, dynamic> toJson() {
    return {
      'id': itemId ?? '',
      'productId': productId ?? '',
      'productName': productName ?? '',
      'purchasePrice': purchasePrice,
      'sellingPrice': sellingPrice,
      'quantity': quantity,
      'subtotal': subtotal,
      'returnedQuantity': returnedQuantity,
      'hsnCode': hsnCode,
      'cgstPercent': cgstPercent,
      'sgstPercent': sgstPercent,
      'igstPercent': igstPercent,
      'gstApplied': gstApplied,
      'unit': unit,
      'sellUnit': sellUnit,
      'unitsPerPack': unitsPerPack,
      if (innerUnit != null) 'innerUnit': innerUnit,
      if (baseQtyPerInner != null) 'baseQtyPerInner': baseQtyPerInner,
      if (employeeToken != null) 'employeeToken': employeeToken,
      if (batchLocalId != null) 'batchLocalId': batchLocalId,
      if (batchNumber != null) 'batchNumber': batchNumber,
      if (expiryDate != null) 'expiryDate': expiryDate,
      if (mrp != null) 'mrp': mrp,
      if (drugSchedule != null) 'drugSchedule': drugSchedule,
    };
  }

  static String? _nonEmpty(dynamic raw) {
    if (raw == null) return null;
    final s = '$raw'.trim();
    return s.isEmpty ? null : s;
  }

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

  static BillItemEmbedded fromJson(Map<String, dynamic> json) {
    final tokenRaw = json['employeeToken'];
    final token = tokenRaw is int
        ? tokenRaw
        : int.tryParse('${tokenRaw ?? ''}');
    return BillItemEmbedded(
      itemId: json['id'] as String? ?? '',
      productId: json['productId'] as String? ?? '',
      productName: json['productName'] as String? ?? '',
      purchasePrice: (json['purchasePrice'] as num?)?.toDouble() ?? 0.0,
      sellingPrice: (json['sellingPrice'] as num?)?.toDouble() ?? 0.0,
      quantity: (json['quantity'] as num?)?.toDouble() ?? 0.0,
      subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0.0,
      returnedQuantity: (json['returnedQuantity'] as num?)?.toDouble() ?? 0.0,
      hsnCode: json['hsnCode'] as String?,
      cgstPercent: (json['cgstPercent'] as num?)?.toDouble() ?? 0.0,
      sgstPercent: (json['sgstPercent'] as num?)?.toDouble() ?? 0.0,
      igstPercent: (json['igstPercent'] as num?)?.toDouble() ?? 0.0,
      gstApplied: _parseGstApplied(json['gstApplied']),
      unit: json['unit'] as String?,
      sellUnit: json['sellUnit'] as String?,
      unitsPerPack: (json['unitsPerPack'] as num?)?.toInt() ?? 1,
      innerUnit: _nonEmpty(json['innerUnit']),
      baseQtyPerInner: (json['baseQtyPerInner'] as num?)?.toDouble(),
      employeeToken: (token != null && token > 0) ? token : null,
      batchLocalId: BillItem.parseBatchLocalId(json['batchLocalId']),
      batchNumber: _nonEmpty(json['batchNumber']),
      expiryDate: BillItem.normalizeExpiry(json['expiryDate']),
      mrp: BillItem.parseMrp(json['mrp']),
      drugSchedule: _nonEmpty(json['drugSchedule']),
    );
  }

  /// Copy of this line with every field kept (returns only change
  /// returnedQuantity; dropping GST / pack / token / batch fields broke reprints).
  BillItemEmbedded copyWith({double? returnedQuantity}) {
    return BillItemEmbedded(
      itemId: itemId,
      productId: productId,
      productName: productName,
      purchasePrice: purchasePrice,
      sellingPrice: sellingPrice,
      quantity: quantity,
      subtotal: subtotal,
      returnedQuantity: returnedQuantity ?? this.returnedQuantity,
      hsnCode: hsnCode,
      cgstPercent: cgstPercent,
      sgstPercent: sgstPercent,
      igstPercent: igstPercent,
      gstApplied: gstApplied,
      unit: unit,
      sellUnit: sellUnit,
      unitsPerPack: unitsPerPack,
      innerUnit: innerUnit,
      baseQtyPerInner: baseQtyPerInner,
      employeeToken: employeeToken,
      batchLocalId: batchLocalId,
      batchNumber: batchNumber,
      expiryDate: expiryDate,
      mrp: mrp,
      drugSchedule: drugSchedule,
    );
  }
}

// Local record for Bill with offline-first support
class BillEntity {
  // Local row id
  int id = 0;

  // Server-side ID (null for locally created, not yet synced records)
  String? serverId;

  // Customer ID (indexed for filtering)
  String? customerId;

  // Customer name (for display purposes)
  String? customerName;

  // Customer contact
  String? customerContact;

  // Bill items (embedded list). A bill read from the database decodes them on
  // first use: lists, ledgers and totals mostly need only the bill's amounts.
  List<BillItemEmbedded> get items {
    final decode = _decodeItems;
    if (decode != null) {
      _items = decode();
      _decodeItems = null;
    }
    return _items;
  }

  set items(List<BillItemEmbedded> value) {
    _decodeItems = null;
    _items = value;
  }

  List<BillItemEmbedded> _items;
  List<BillItemEmbedded> Function()? _decodeItems;

  /// Lines to read on first use, instead of [items].
  void readItemsLater(List<BillItemEmbedded> Function() decode) =>
      _decodeItems = decode;

  // Total quantity of all items
  double totalQuantity;

  // Total amount before discount
  double totalAmount;

  // Discount amount
  double discountAmount;

  // Discount percentage
  double discountPercent;

  // Final amount after discount
  double finalAmount;

  // Bill date
  DateTime billDate;

  // Notes
  String? notes;

  // Return status
  bool returnStatus;

  // Return date
  DateTime? returnDate;

  // Payment status
  BillPaymentStatus paymentStatus;

  // Amount already paid
  double paidAmount;

  // Amount still pending
  double pendingAmount;

  // ═══════════════ GST Fields ═══════════════ Whether GST was applied to this bill
  bool isGstApplied;

  // Whether GST is inclusive (true) or exclusive (false)
  bool isTaxInclusive;

  // CGST percentage applied
  double cgstPercent;

  // SGST percentage applied
  double sgstPercent;

  // IGST percentage applied (interstate)
  double igstPercent;

  // Other tax percentage applied
  double otherTaxPercent;

  // Other tax name
  String? otherTaxName;

  // Calculated CGST amount
  double cgstAmount;

  // Calculated SGST amount
  double sgstAmount;

  // Calculated IGST amount
  double igstAmount;

  // Calculated other tax amount
  double otherTaxAmount;

  // Total tax amount
  double totalTaxAmount;

  /// Snapshot of customer GSTIN at billing time (GSTR-1 B2B)
  String? customerGstin;

  /// Place of supply state code (2-digit)
  String? placeOfSupply;

  /// True when IGST was applied (interstate supply)
  bool isInterstate;

  // Extra charges (labour, service, etc.)
  List<BillExtraCharge> extraCharges;

  // How the customer paid (CASH / UPI / CARD / …) — see PaymentMode.value
  String paymentMode;

  // Pharmacy prescription details (null for general shops / old bills)
  String? patientName;
  String? doctorName;
  String? rxNumber;

  // Sync status for delta sync
  BillSyncStatus syncStatus;

  // Created timestamp (indexed for sorting)
  DateTime createdAt;

  // Last update timestamp
  DateTime updatedAt;

  BillEntity({
    this.serverId,
    this.customerId,
    this.customerName,
    this.customerContact,
    List<BillItemEmbedded> items = const [],
    this.totalQuantity = 0,
    this.totalAmount = 0.0,
    this.discountAmount = 0.0,
    this.discountPercent = 0.0,
    this.finalAmount = 0.0,
    required this.billDate,
    this.notes,
    this.returnStatus = false,
    this.returnDate,
    this.paymentStatus = BillPaymentStatus.paid,
    this.paidAmount = 0.0,
    this.pendingAmount = 0.0,
    this.isGstApplied = false,
    this.isTaxInclusive = false,
    this.cgstPercent = 0.0,
    this.sgstPercent = 0.0,
    this.igstPercent = 0.0,
    this.otherTaxPercent = 0.0,
    this.otherTaxName,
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
    this.syncStatus = BillSyncStatus.newRecord,
    required this.createdAt,
    required this.updatedAt,
  }) : _items = items;

  static String? _rxField(dynamic raw) {
    if (raw == null) return null;
    final s = '$raw'.trim();
    return s.isEmpty ? null : s;
  }

  double get extraChargesTotal =>
      extraCharges.fold(0.0, (sum, c) => sum + c.amount);

  /// Product list→charged ratio, without labour and service charges.
  double get itemChargeRatio => SaleReturnMath.productRatio(
    totalAmount: totalAmount,
    finalAmount: finalAmount,
    extraCharges: extraChargesTotal,
    serviceCharges: items
        .where((i) => BillServiceCharge.isServiceItem(productId: i.productId))
        .fold(0.0, (sum, i) => sum + i.sellingPrice * i.quantity),
  );

  /// Share of its price a line was charged. A service charge is a flat amount:
  /// no discount or tax is spread over it.
  double chargeRatioOf(String? productId) =>
      BillServiceCharge.isServiceItem(productId: productId)
      ? 1.0
      : itemChargeRatio;

  /// Value of the returned goods, the same amount their return refunded.
  double get returnedValue => items.fold(
    0.0,
    (sum, item) =>
        sum +
        item.sellingPrice *
            item.returnedQuantity *
            chargeRatioOf(item.productId),
  );

  // Factory constructor for creating new bill with defaults
  factory BillEntity.create({
    String? serverId,
    String? customerId,
    String? customerName,
    String? customerContact,
    List<BillItemEmbedded> items = const [],
    double totalQuantity = 0,
    double totalAmount = 0.0,
    double discountAmount = 0.0,
    double discountPercent = 0.0,
    double finalAmount = 0.0,
    DateTime? billDate,
    String? notes,
    bool returnStatus = false,
    DateTime? returnDate,
    BillPaymentStatus paymentStatus = BillPaymentStatus.paid,
    double paidAmount = 0.0,
    double pendingAmount = 0.0,
    bool isGstApplied = false,
    bool isTaxInclusive = false,
    double cgstPercent = 0.0,
    double sgstPercent = 0.0,
    double igstPercent = 0.0,
    double otherTaxPercent = 0.0,
    String? otherTaxName,
    double cgstAmount = 0.0,
    double sgstAmount = 0.0,
    double igstAmount = 0.0,
    double otherTaxAmount = 0.0,
    double totalTaxAmount = 0.0,
    String? customerGstin,
    String? placeOfSupply,
    bool isInterstate = false,
    List<BillExtraCharge> extraCharges = const [],
    String paymentMode = 'CASH',
    String? patientName,
    String? doctorName,
    String? rxNumber,
    BillSyncStatus syncStatus = BillSyncStatus.newRecord,
  }) {
    final now = DateTime.now();
    return BillEntity(
      serverId: serverId,
      customerId: customerId,
      customerName: customerName,
      customerContact: customerContact,
      items: items,
      totalQuantity: totalQuantity,
      totalAmount: totalAmount,
      discountAmount: discountAmount,
      discountPercent: discountPercent,
      finalAmount: finalAmount,
      billDate: billDate ?? now,
      notes: notes,
      returnStatus: returnStatus,
      returnDate: returnDate,
      paymentStatus: paymentStatus,
      paidAmount: paidAmount,
      pendingAmount: pendingAmount,
      isGstApplied: isGstApplied,
      isTaxInclusive: isTaxInclusive,
      cgstPercent: cgstPercent,
      sgstPercent: sgstPercent,
      igstPercent: igstPercent,
      otherTaxPercent: otherTaxPercent,
      otherTaxName: otherTaxName,
      cgstAmount: cgstAmount,
      sgstAmount: sgstAmount,
      igstAmount: igstAmount,
      otherTaxAmount: otherTaxAmount,
      totalTaxAmount: totalTaxAmount,
      customerGstin: customerGstin,
      placeOfSupply: placeOfSupply,
      isInterstate: isInterstate,
      extraCharges: extraCharges,
      paymentMode: paymentMode,
      patientName: _rxField(patientName),
      doctorName: _rxField(doctorName),
      rxNumber: _rxField(rxNumber),
      syncStatus: syncStatus,
      createdAt: now,
      updatedAt: now,
    );
  }

  // Create from server response (Firestore document)
  factory BillEntity.fromServer(Map<String, dynamic> data) {
    final now = DateTime.now();

    List<BillItemEmbedded> billItems = [];
    if (data['items'] != null) {
      billItems = (data['items'] as List)
          .whereType<Map>()
          .map(
            (item) => BillItemEmbedded.fromJson(
              Map<String, dynamic>.from(item),
            ),
          )
          .toList();
    }

    List<BillExtraCharge> charges = [];
    final rawCharges = data['extraCharges'];
    if (rawCharges is List) {
      charges = rawCharges
          .whereType<Map>()
          .map((e) => BillExtraCharge.fromJson(Map<String, dynamic>.from(e)))
          .where((c) => c.label.trim().isNotEmpty)
          .toList();
    }

    final finalAmount = (data['finalAmount'] as num?)?.toDouble() ?? 0.0;
    var paidAmount = (data['paidAmount'] as num?)?.toDouble() ?? 0.0;
    var pendingAmount = (data['pendingAmount'] as num?)?.toDouble() ?? 0.0;
    var paymentStatus = _parsePaymentStatus(data['paymentStatus'] as String?);
    // Older/partial server docs often omit paid/pending — derive from status.
    // Returned goods are not charged: a fully returned bill really has 0 paid
    // and 0 pending, and filling it up again made it due a second time.
    final chargeable =
        finalAmount -
        BillEntity(
          items: billItems,
          totalAmount: (data['totalAmount'] as num?)?.toDouble() ?? 0.0,
          finalAmount: finalAmount,
          extraCharges: charges,
          billDate: now,
          createdAt: now,
          updatedAt: now,
        ).returnedValue;
    if (paidAmount <= 0.009 &&
        pendingAmount <= 0.009 &&
        chargeable > 0.009) {
      switch (paymentStatus) {
        case BillPaymentStatus.paid:
          paidAmount = chargeable;
          pendingAmount = 0;
        case BillPaymentStatus.pending:
          paidAmount = 0;
          pendingAmount = chargeable;
        case BillPaymentStatus.partiallyPaid:
          // Unknown split — keep as fully due until ledger reconcile heals it.
          paidAmount = 0;
          pendingAmount = chargeable;
          paymentStatus = BillPaymentStatus.pending;
      }
    }

    return BillEntity(
      serverId: data['id'] as String?,
      customerId: data['customerId'] as String?,
      customerName: data['customerName'] as String?,
      customerContact: data['customerContact'] as String?,
      items: billItems,
      totalQuantity: (data['totalQuantity'] as num?)?.toDouble() ?? 0.0,
      totalAmount: (data['totalAmount'] as num?)?.toDouble() ?? 0.0,
      discountAmount: (data['discountAmount'] as num?)?.toDouble() ?? 0.0,
      discountPercent: (data['discountPercent'] as num?)?.toDouble() ?? 0.0,
      finalAmount: finalAmount,
      // Prefer billDate; if missing/unparseable, keep the original createdAt
      // so a re-sync does not re-date old invoices into "today" (which made
      // past-month GST reports look empty).
      billDate: _parseDateTimeHelper(data['billDate']) ??
          _parseDateTimeHelper(data['createdAt']) ??
          now,
      notes: data['notes'] as String?,
      returnStatus: data['returnStatus'] as bool? ?? false,
      returnDate: _parseDateTimeHelper(data['returnDate']),
      paymentStatus: paymentStatus,
      paidAmount: paidAmount,
      pendingAmount: pendingAmount,
      isGstApplied: data['isGstApplied'] as bool? ?? false,
      isTaxInclusive: data['isTaxInclusive'] as bool? ?? false,
      cgstPercent: (data['cgstPercent'] as num?)?.toDouble() ?? 0.0,
      sgstPercent: (data['sgstPercent'] as num?)?.toDouble() ?? 0.0,
      igstPercent: (data['igstPercent'] as num?)?.toDouble() ?? 0.0,
      otherTaxPercent: (data['otherTaxPercent'] as num?)?.toDouble() ?? 0.0,
      otherTaxName: data['otherTaxName'] as String?,
      cgstAmount: (data['cgstAmount'] as num?)?.toDouble() ?? 0.0,
      sgstAmount: (data['sgstAmount'] as num?)?.toDouble() ?? 0.0,
      igstAmount: (data['igstAmount'] as num?)?.toDouble() ?? 0.0,
      otherTaxAmount: (data['otherTaxAmount'] as num?)?.toDouble() ?? 0.0,
      totalTaxAmount: (data['totalTaxAmount'] as num?)?.toDouble() ?? 0.0,
      customerGstin: data['customerGstin'] as String?,
      placeOfSupply: data['placeOfSupply'] as String?,
      isInterstate: data['isInterstate'] as bool? ?? false,
      extraCharges: charges,
      paymentMode: (data['paymentMode'] as String?)?.trim().isNotEmpty == true
          ? (data['paymentMode'] as String).trim().toUpperCase()
          : 'CASH',
      patientName: _rxField(data['patientName']),
      doctorName: _rxField(data['doctorName']),
      rxNumber: _rxField(data['rxNumber']),
      syncStatus: BillSyncStatus.synced,
      createdAt: _parseDateTimeHelper(data['createdAt']) ?? now,
      updatedAt: _parseDateTimeHelper(data['updatedAt']) ?? now,
    );
  }

  // Parse payment status from string
  static BillPaymentStatus _parsePaymentStatus(String? status) {
    switch (status) {
      case 'paid':
        return BillPaymentStatus.paid;
      case 'partiallyPaid':
        return BillPaymentStatus.partiallyPaid;
      case 'pending':
        return BillPaymentStatus.pending;
      default:
        // Missing status on older docs — treat as pending so amounts can heal.
        return BillPaymentStatus.pending;
    }
  }

  // Convert to Map for Firestore
  Map<String, dynamic> toBillMap() {
    return {
      'id': serverId ?? '',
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
      'notes': notes,
      'returnStatus': returnStatus,
      'returnDate': returnDate?.toIso8601String(),
      'paymentStatus': paymentStatus.name,
      'paidAmount': paidAmount,
      'pendingAmount': pendingAmount,
      'paymentMode': paymentMode,
      if (patientName != null) 'patientName': patientName,
      if (doctorName != null) 'doctorName': doctorName,
      if (rxNumber != null) 'rxNumber': rxNumber,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  // Convert to sync payload (for creating/updating on server)
  Map<String, dynamic> toSyncPayload() {
    return {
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
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': DateTime.now().toIso8601String(),
    };
  }

  // Helper getters for sync status
  bool get needsSync => syncStatus != BillSyncStatus.synced;
  bool get isMarkedForDeletion => syncStatus == BillSyncStatus.deleted;

  // Copy with modifications
  BillEntity copyWith({
    String? serverId,
    String? customerId,
    String? customerName,
    String? customerContact,
    List<BillItemEmbedded>? items,
    double? totalQuantity,
    double? totalAmount,
    double? discountAmount,
    double? discountPercent,
    double? finalAmount,
    DateTime? billDate,
    String? notes,
    bool? returnStatus,
    DateTime? returnDate,
    BillPaymentStatus? paymentStatus,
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
    BillSyncStatus? syncStatus,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    final entity = BillEntity(
      serverId: serverId ?? this.serverId,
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
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
    entity.id = id;
    return entity;
  }
}
