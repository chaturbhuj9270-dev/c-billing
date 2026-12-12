import 'package:c_billing/core/utils/date_time_parser.dart';

/// Sync status for salary slip delta sync.
enum SalarySlipSyncStatus {
  newRecord,
  updated,
  deleted,
  synced,
}

/// Offline-first salary slip for an employee (not customer ledger).
class SalarySlipEntity {
  int id = 0;
  String? serverId;
  String employeeId;
  String employeeName;
  int periodYear;
  int periodMonth;
  double grossAmount;
  double employeePf;
  double employeeEsi;
  double tds;
  double employerPf;
  double employerEsi;
  double netAmount;
  /// paid | unpaid
  String paymentStatus;
  /// cash | online
  String? paymentType;
  DateTime? paidAt;
  String? notes;
  SalarySlipSyncStatus syncStatus;
  DateTime createdAt;
  DateTime updatedAt;

  SalarySlipEntity({
    this.serverId,
    required this.employeeId,
    required this.employeeName,
    required this.periodYear,
    required this.periodMonth,
    required this.grossAmount,
    this.employeePf = 0,
    this.employeeEsi = 0,
    this.tds = 0,
    this.employerPf = 0,
    this.employerEsi = 0,
    required this.netAmount,
    this.paymentStatus = 'unpaid',
    this.paymentType,
    this.paidAt,
    this.notes,
    this.syncStatus = SalarySlipSyncStatus.newRecord,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get paymentDone => paymentStatus == 'paid';

  String get monthLabel {
    const names = [
      '',
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    final m = periodMonth.clamp(1, 12);
    return '${names[m]} $periodYear';
  }

  factory SalarySlipEntity.create({
    required String employeeId,
    required String employeeName,
    required int periodYear,
    required int periodMonth,
    required double grossAmount,
    double employeePf = 0,
    double employeeEsi = 0,
    double tds = 0,
    double employerPf = 0,
    double employerEsi = 0,
    bool paymentDone = false,
    String? paymentType,
    String? notes,
  }) {
    final now = DateTime.now();
    final net = grossAmount - employeePf - employeeEsi - tds;
    final paid = paymentDone;
    return SalarySlipEntity(
      employeeId: employeeId,
      employeeName: employeeName,
      periodYear: periodYear,
      periodMonth: periodMonth,
      grossAmount: grossAmount,
      employeePf: employeePf,
      employeeEsi: employeeEsi,
      tds: tds,
      employerPf: employerPf,
      employerEsi: employerEsi,
      netAmount: net < 0 ? 0 : net,
      paymentStatus: paid ? 'paid' : 'unpaid',
      paymentType: paid ? (paymentType ?? 'cash') : paymentType,
      paidAt: paid ? now : null,
      notes: notes,
      syncStatus: SalarySlipSyncStatus.newRecord,
      createdAt: now,
      updatedAt: now,
    );
  }

  Map<String, dynamic> toSyncPayload() {
    return {
      'id': serverId,
      'employeeId': employeeId,
      'employeeName': employeeName,
      'periodYear': periodYear,
      'periodMonth': periodMonth,
      'grossAmount': grossAmount,
      'employeePf': employeePf,
      'employeeEsi': employeeEsi,
      'tds': tds,
      'employerPf': employerPf,
      'employerEsi': employerEsi,
      'netAmount': netAmount,
      'paymentStatus': paymentStatus,
      'paymentType': paymentType,
      'paidAt': paidAt?.toIso8601String(),
      'notes': notes,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  static SalarySlipEntity fromServer(Map<String, dynamic> json) {
    double asDouble(dynamic v) {
      if (v is num) return v.toDouble();
      if (v is String) return double.tryParse(v) ?? 0;
      return 0;
    }

    int asInt(dynamic v, [int fallback = 0]) {
      if (v is num) return v.toInt();
      if (v is String) return int.tryParse(v) ?? fallback;
      return fallback;
    }

    return SalarySlipEntity(
      serverId: json['id'] as String?,
      employeeId: json['employeeId'] as String? ?? '',
      employeeName: json['employeeName'] as String? ?? '',
      periodYear: asInt(json['periodYear'], DateTime.now().year),
      periodMonth: asInt(json['periodMonth'], DateTime.now().month),
      grossAmount: asDouble(json['grossAmount']),
      employeePf: asDouble(json['employeePf']),
      employeeEsi: asDouble(json['employeeEsi']),
      tds: asDouble(json['tds']),
      employerPf: asDouble(json['employerPf']),
      employerEsi: asDouble(json['employerEsi']),
      netAmount: asDouble(json['netAmount']),
      paymentStatus: (json['paymentStatus'] as String?) ?? 'unpaid',
      paymentType: json['paymentType'] as String?,
      paidAt: parseFlexibleDateTime(json['paidAt']),
      notes: json['notes'] as String?,
      syncStatus: SalarySlipSyncStatus.synced,
      createdAt: parseFlexibleDateTimeOrNow(json['createdAt']),
      updatedAt: parseFlexibleDateTimeOrNow(json['updatedAt']),
    );
  }

  SalarySlipEntity copyWith({
    String? serverId,
    String? employeeId,
    String? employeeName,
    int? periodYear,
    int? periodMonth,
    double? grossAmount,
    double? employeePf,
    double? employeeEsi,
    double? tds,
    double? employerPf,
    double? employerEsi,
    double? netAmount,
    String? paymentStatus,
    String? paymentType,
    DateTime? paidAt,
    String? notes,
    SalarySlipSyncStatus? syncStatus,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool clearPaymentType = false,
    bool clearPaidAt = false,
  }) {
    return SalarySlipEntity(
      serverId: serverId ?? this.serverId,
      employeeId: employeeId ?? this.employeeId,
      employeeName: employeeName ?? this.employeeName,
      periodYear: periodYear ?? this.periodYear,
      periodMonth: periodMonth ?? this.periodMonth,
      grossAmount: grossAmount ?? this.grossAmount,
      employeePf: employeePf ?? this.employeePf,
      employeeEsi: employeeEsi ?? this.employeeEsi,
      tds: tds ?? this.tds,
      employerPf: employerPf ?? this.employerPf,
      employerEsi: employerEsi ?? this.employerEsi,
      netAmount: netAmount ?? this.netAmount,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      paymentType:
          clearPaymentType ? null : (paymentType ?? this.paymentType),
      paidAt: clearPaidAt ? null : (paidAt ?? this.paidAt),
      notes: notes ?? this.notes,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    )..id = id;
  }
}
