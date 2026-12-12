import 'package:c_billing/core/utils/date_time_parser.dart';

// Expense category enum for filtering
enum ExpenseCategory {
  // Utility bills (electricity, water, etc.)
  utilities,

  // Shop maintenance and tools
  shopMaintenance,

  // Employee salaries and wages
  salary,

  // Rent payments
  rent,

  // Transportation and logistics
  transport,

  // Marketing and advertising
  marketing,

  // Office supplies
  supplies,

  // Miscellaneous expenses
  other,
}

// Sync status for delta sync logic
enum ExpenseSyncStatus {
  // Newly created locally, not yet on server
  newRecord,

  // Modified locally after sync
  updated,

  // Marked for deletion, pending server delete
  deleted,

  // Fully synced with server
  synced,
}

// Local record for Expense with offline-first support
class ExpenseEntity {
  // Local row id
  int id = 0;

  // Server-side ID (null for locally created, not yet synced records)
  String? serverId;

  // Expense title/name
  String title;

  // Expense description
  String? description;

  // Expense category (indexed for filtering)
  ExpenseCategory category;

  // Amount spent
  double amount;

  // Payment method (cash, upi, bank, card, etc.)
  String? paymentMethod;

  // Vendor/payee name
  String? vendorName;

  // Receipt/invoice number
  String? receiptNumber;

  // Is this a recurring expense?
  bool isRecurring;

  // Expense date (indexed for filtering)
  DateTime expenseDate;

  // Notes/remarks
  String? notes;

  // Optional GST / ITC (defaults keep legacy amount-only behaviour / no ITC).
  bool isGstApplied;
  bool isInterstate;
  double taxableValue;
  double gstRate;
  double cgstAmount;
  double sgstAmount;
  double igstAmount;
  String? supplierGstin;
  bool claimItc;

  // Sync status for delta sync
  ExpenseSyncStatus syncStatus;

  // Created timestamp (indexed for sorting)
  DateTime createdAt;

  // Last update timestamp for conflict resolution
  DateTime updatedAt;

  ExpenseEntity({
    this.serverId,
    required this.title,
    this.description,
    required this.category,
    required this.amount,
    this.paymentMethod,
    this.vendorName,
    this.receiptNumber,
    this.isRecurring = false,
    required this.expenseDate,
    this.notes,
    this.isGstApplied = false,
    this.isInterstate = false,
    this.taxableValue = 0,
    this.gstRate = 0,
    this.cgstAmount = 0,
    this.sgstAmount = 0,
    this.igstAmount = 0,
    this.supplierGstin,
    this.claimItc = false,
    this.syncStatus = ExpenseSyncStatus.newRecord,
    required this.createdAt,
    required this.updatedAt,
  });

  double get totalGstAmount => cgstAmount + sgstAmount + igstAmount;

  // Factory for creating a new expense
  factory ExpenseEntity.create({
    required String title,
    String? description,
    required ExpenseCategory category,
    required double amount,
    String? paymentMethod,
    String? vendorName,
    String? receiptNumber,
    bool isRecurring = false,
    DateTime? expenseDate,
    String? notes,
    bool isGstApplied = false,
    bool isInterstate = false,
    double taxableValue = 0,
    double gstRate = 0,
    double cgstAmount = 0,
    double sgstAmount = 0,
    double igstAmount = 0,
    String? supplierGstin,
    bool claimItc = false,
  }) {
    final now = DateTime.now();
    return ExpenseEntity(
      title: title,
      description: description,
      category: category,
      amount: amount,
      paymentMethod: paymentMethod,
      vendorName: vendorName,
      receiptNumber: receiptNumber,
      isRecurring: isRecurring,
      expenseDate: expenseDate ?? now,
      notes: notes,
      isGstApplied: isGstApplied,
      isInterstate: isInterstate,
      taxableValue: taxableValue,
      gstRate: gstRate,
      cgstAmount: cgstAmount,
      sgstAmount: sgstAmount,
      igstAmount: igstAmount,
      supplierGstin: supplierGstin,
      claimItc: claimItc,
      syncStatus: ExpenseSyncStatus.newRecord,
      createdAt: now,
      updatedAt: now,
    );
  }

  // Convert to JSON for API
  Map<String, dynamic> toJson() {
    return {
      'id': serverId,
      'title': title,
      'description': description,
      'category': category.index,
      'categoryName': category.name,
      'amount': amount,
      'paymentMethod': paymentMethod,
      'vendorName': vendorName,
      'receiptNumber': receiptNumber,
      'isRecurring': isRecurring,
      'expenseDate': expenseDate.toIso8601String(),
      'notes': notes,
      'isGstApplied': isGstApplied,
      'isInterstate': isInterstate,
      'taxableValue': taxableValue,
      'gstRate': gstRate,
      'cgstAmount': cgstAmount,
      'sgstAmount': sgstAmount,
      'igstAmount': igstAmount,
      'supplierGstin': supplierGstin,
      'claimItc': claimItc,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  // Create from API response
  static ExpenseEntity fromJson(Map<String, dynamic> json) {
    bool asBool(dynamic v, [bool fallback = false]) {
      if (v == null) return fallback;
      if (v is bool) return v;
      if (v is num) return v != 0;
      return fallback;
    }

    double asDouble(dynamic v) {
      if (v is num) return v.toDouble();
      if (v is String) return double.tryParse(v) ?? 0;
      return 0;
    }

    return ExpenseEntity(
      serverId: json['id'] as String?,
      title: json['title'] as String? ?? '',
      description: json['description'] as String?,
      category: ExpenseCategory.values[json['category'] as int? ?? 7],
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      paymentMethod: json['paymentMethod'] as String?,
      vendorName: json['vendorName'] as String?,
      receiptNumber: json['receiptNumber'] as String?,
      isRecurring: json['isRecurring'] as bool? ?? false,
      expenseDate: parseFlexibleDateTimeOrNow(json['expenseDate']),
      notes: json['notes'] as String?,
      isGstApplied: asBool(json['isGstApplied']),
      isInterstate: asBool(json['isInterstate']),
      taxableValue: asDouble(json['taxableValue']),
      gstRate: asDouble(json['gstRate']),
      cgstAmount: asDouble(json['cgstAmount']),
      sgstAmount: asDouble(json['sgstAmount']),
      igstAmount: asDouble(json['igstAmount']),
      supplierGstin: json['supplierGstin'] as String?,
      // Missing claimItc on old rows = no invented ITC.
      claimItc: asBool(json['claimItc'], false),
      syncStatus: ExpenseSyncStatus.synced,
      createdAt: parseFlexibleDateTimeOrNow(json['createdAt']),
      // Timestamp or ISO — a hard cast to String skipped every remote update.
      updatedAt: parseFlexibleDateTimeOrNow(json['updatedAt']),
    );
  }

  // Copy with modifications
  ExpenseEntity copyWith({
    String? serverId,
    String? title,
    String? description,
    ExpenseCategory? category,
    double? amount,
    String? paymentMethod,
    String? vendorName,
    String? receiptNumber,
    bool? isRecurring,
    DateTime? expenseDate,
    String? notes,
    bool? isGstApplied,
    bool? isInterstate,
    double? taxableValue,
    double? gstRate,
    double? cgstAmount,
    double? sgstAmount,
    double? igstAmount,
    String? supplierGstin,
    bool? claimItc,
    ExpenseSyncStatus? syncStatus,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ExpenseEntity(
      serverId: serverId ?? this.serverId,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      amount: amount ?? this.amount,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      vendorName: vendorName ?? this.vendorName,
      receiptNumber: receiptNumber ?? this.receiptNumber,
      isRecurring: isRecurring ?? this.isRecurring,
      expenseDate: expenseDate ?? this.expenseDate,
      notes: notes ?? this.notes,
      isGstApplied: isGstApplied ?? this.isGstApplied,
      isInterstate: isInterstate ?? this.isInterstate,
      taxableValue: taxableValue ?? this.taxableValue,
      gstRate: gstRate ?? this.gstRate,
      cgstAmount: cgstAmount ?? this.cgstAmount,
      sgstAmount: sgstAmount ?? this.sgstAmount,
      igstAmount: igstAmount ?? this.igstAmount,
      supplierGstin: supplierGstin ?? this.supplierGstin,
      claimItc: claimItc ?? this.claimItc,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    )..id = id;
  }
}

// Extension for category display names and icons
extension ExpenseCategoryExtension on ExpenseCategory {
  String get displayName {
    switch (this) {
      case ExpenseCategory.utilities:
        return 'Utilities';
      case ExpenseCategory.shopMaintenance:
        return 'Shop & Tools';
      case ExpenseCategory.salary:
        return 'Salary';
      case ExpenseCategory.rent:
        return 'Rent';
      case ExpenseCategory.transport:
        return 'Transport';
      case ExpenseCategory.marketing:
        return 'Marketing';
      case ExpenseCategory.supplies:
        return 'Supplies';
      case ExpenseCategory.other:
        return 'Other';
    }
  }

  String get icon {
    switch (this) {
      case ExpenseCategory.utilities:
        return '💡';
      case ExpenseCategory.shopMaintenance:
        return '🔧';
      case ExpenseCategory.salary:
        return '👤';
      case ExpenseCategory.rent:
        return '🏠';
      case ExpenseCategory.transport:
        return '🚚';
      case ExpenseCategory.marketing:
        return '📢';
      case ExpenseCategory.supplies:
        return '📦';
      case ExpenseCategory.other:
        return '📋';
    }
  }
}
