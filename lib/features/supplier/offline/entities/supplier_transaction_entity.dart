import 'package:c_billing/core/utils/date_time_parser.dart';

/// Supplier ledger entry type (purchase raises payable; payment lowers it).
enum SupplierTransactionType {
  /// Payment given to supplier (reduces pending payable).
  payment,

  /// Purchase / invoice created (increases pending payable).
  purchaseCreated,

  /// Manual correction.
  adjustment,

  /// Purchase return credit (reduces pending payable; not a Cash/UPI/Bank payment).
  purchaseReturnCredit,
}

enum SupplierTransactionSyncStatus {
  newRecord,
  updated,
  deleted,
  synced,
}

/// Offline-first supplier ledger row (purchases + payments).
class SupplierTransactionEntity {
  int id = 0;

  String? serverId;

  String supplierId;

  String supplierName;

  SupplierTransactionType transactionType;

  /// Purchase: positive magnitude added to payable.
  /// Payment: positive magnitude subtracted from payable.
  /// Adjustment: signed delta applied to payable.
  double amount;

  /// Running pending payable after this row.
  double balanceAfter;

  /// Purchase local_/server id or future bulk invoice/batch id.
  String? referenceId;

  /// `purchase` | `purchase_invoice` | `manual` | null for open payments.
  String? referenceType;

  String? description;

  /// Cash / UPI / Bank (payments only).
  String? paymentMethod;

  DateTime transactionDate;

  SupplierTransactionSyncStatus syncStatus;

  DateTime createdAt;

  DateTime updatedAt;

  SupplierTransactionEntity({
    this.serverId,
    required this.supplierId,
    required this.supplierName,
    required this.transactionType,
    required this.amount,
    required this.balanceAfter,
    this.referenceId,
    this.referenceType,
    this.description,
    this.paymentMethod,
    required this.transactionDate,
    this.syncStatus = SupplierTransactionSyncStatus.newRecord,
    required this.createdAt,
    required this.updatedAt,
  });

  factory SupplierTransactionEntity.payment({
    required String supplierId,
    required String supplierName,
    required double amount,
    required double balanceAfter,
    String? description,
    String? paymentMethod,
    DateTime? transactionDate,
  }) {
    final now = DateTime.now();
    return SupplierTransactionEntity(
      supplierId: supplierId,
      supplierName: supplierName,
      transactionType: SupplierTransactionType.payment,
      amount: amount,
      balanceAfter: balanceAfter,
      description: description,
      paymentMethod: paymentMethod,
      transactionDate: transactionDate ?? now,
      createdAt: now,
      updatedAt: now,
    );
  }

  factory SupplierTransactionEntity.purchase({
    required String supplierId,
    required String supplierName,
    required double amount,
    required double balanceAfter,
    required String invoiceReferenceId,
    String referenceType = 'purchase',
    String? description,
    DateTime? transactionDate,
  }) {
    final now = DateTime.now();
    return SupplierTransactionEntity(
      supplierId: supplierId,
      supplierName: supplierName,
      transactionType: SupplierTransactionType.purchaseCreated,
      amount: amount,
      balanceAfter: balanceAfter,
      referenceId: invoiceReferenceId,
      referenceType: referenceType,
      description: description,
      transactionDate: transactionDate ?? now,
      createdAt: now,
      updatedAt: now,
    );
  }

  factory SupplierTransactionEntity.purchaseReturnCredit({
    required String supplierId,
    required String supplierName,
    required double amount,
    required double balanceAfter,
    required String returnReferenceId,
    String? description,
    DateTime? transactionDate,
  }) {
    final now = DateTime.now();
    return SupplierTransactionEntity(
      supplierId: supplierId,
      supplierName: supplierName,
      transactionType: SupplierTransactionType.purchaseReturnCredit,
      amount: amount,
      balanceAfter: balanceAfter,
      referenceId: returnReferenceId,
      referenceType: 'purchase_return',
      description: description,
      transactionDate: transactionDate ?? now,
      createdAt: now,
      updatedAt: now,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': serverId,
      'supplierId': supplierId,
      'supplierName': supplierName,
      'transactionType': transactionType.index,
      'amount': amount,
      'balanceAfter': balanceAfter,
      'referenceId': referenceId,
      'referenceType': referenceType,
      'description': description,
      'paymentMethod': paymentMethod,
      'transactionDate': transactionDate.toIso8601String(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  static SupplierTransactionEntity fromJson(Map<String, dynamic> json) {
    final typeIndex = json['transactionType'];
    final SupplierTransactionType type;
    if (typeIndex is int) {
      type = SupplierTransactionType
          .values[typeIndex.clamp(0, SupplierTransactionType.values.length - 1)];
    } else {
      type = _typeFromServerLabel(typeIndex?.toString());
    }
    return SupplierTransactionEntity(
      serverId: json['id'] as String?,
      supplierId: json['supplierId'] as String? ?? '',
      supplierName: json['supplierName'] as String? ?? '',
      transactionType: type,
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      balanceAfter: (json['balanceAfter'] as num?)?.toDouble() ??
          (json['balanceAfterTransaction'] as num?)?.toDouble() ??
          0.0,
      referenceId: (json['referenceId'] ?? json['purchaseId']) as String?,
      referenceType: json['referenceType'] as String?,
      description: (json['description'] ?? json['notes']) as String?,
      paymentMethod: (json['paymentMethod'] ?? json['paymentMode']) as String?,
      transactionDate: parseFlexibleDateTimeOrNow(
        json['transactionDate'] ?? json['createdAt'],
      ),
      syncStatus: SupplierTransactionSyncStatus.synced,
      createdAt: parseFlexibleDateTimeOrNow(json['createdAt']),
      updatedAt: parseFlexibleDateTimeOrNow(
        json['updatedAt'] ?? json['createdAt'],
      ),
    );
  }

  static SupplierTransactionType _typeFromServerLabel(String? raw) {
    switch ((raw ?? '').toUpperCase()) {
      case 'PAID':
      case 'PAYMENT':
      case 'RECEIVED':
        return SupplierTransactionType.payment;
      case 'PURCHASE':
      case 'PURCHASE_CREATED':
      case 'BILL_GENERATED':
        return SupplierTransactionType.purchaseCreated;
      case 'ADJUSTED':
      case 'ADJUSTMENT':
        return SupplierTransactionType.adjustment;
      case 'PURCHASE_RETURN':
      case 'PURCHASE_RETURN_CREDIT':
      case 'RETURN_CREDIT':
        return SupplierTransactionType.purchaseReturnCredit;
      default:
        return SupplierTransactionType.payment;
    }
  }
}
