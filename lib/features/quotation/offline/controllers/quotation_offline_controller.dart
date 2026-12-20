import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/local_store.dart';
import '../../../../core/services/local_database.dart';
import '../../../billing/domain/entities/bill_service_charge.dart';
import '../../../event_order/domain/entities/order_item.dart';
import '../../../event_order/domain/entities/sub_event.dart';
import '../../../event_order/offline/entities/event_order_entity.dart';
import '../../domain/entities/quotation.dart';
import '../../domain/quotation_math.dart';
import '../../domain/quotation_service_charges.dart';
import '../entities/quotation_entity.dart';

// Quotations are device-local only. This controller never writes Firestore,
// stock, or customer/supplier ledger rows.

class QuotationOfflineController extends ChangeNotifier {
  static QuotationOfflineController? _instance;

  final AppDatabase _db;

  QuotationOfflineController._(this._db);

  static QuotationOfflineController get instance {
    _instance ??= QuotationOfflineController._(LocalDatabase.instance.db);
    return _instance!;
  }

  @visibleForTesting
  static void resetInstance() => _instance = null;

  Future<String> _nextQuotationNumber() async {
    final count = await _db.countQuotations();
    final now = DateTime.now();
    final datePart =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    return 'Q-$datePart-${(count + 1).toString().padLeft(3, '0')}';
  }

  double _calculateTotal({
    required QuotationType type,
    required List<SubEvent> subEvents,
    required List<OrderItem> items,
    required double eventCharges,
    required double discountAmount,
    required List<BillServiceCharge> serviceCharges,
  }) {
    return QuotationMath.total(
      type: type,
      subEvents: subEvents,
      items: items,
      eventCharges: eventCharges,
      discountAmount: discountAmount,
      serviceCharges: serviceCharges,
    );
  }

  String? _encodeCustomData({
    Map<String, dynamic>? customData,
    required List<BillServiceCharge> serviceCharges,
    String? existingJson,
  }) {
    Map<String, dynamic> base = {};
    if (customData != null) {
      base = Map<String, dynamic>.from(customData);
    } else if (existingJson != null && existingJson.isNotEmpty) {
      try {
        base = jsonDecode(existingJson) as Map<String, dynamic>;
      } catch (_) {}
    }
    final merged = QuotationServiceCharges.mergeIntoCustomData(
      customData: base,
      serviceCharges: serviceCharges,
    );
    return merged.isEmpty ? null : jsonEncode(merged);
  }

  Future<QuotationEntity> addQuotation({
    required QuotationType quotationType,
    String? customerId,
    required String customerName,
    String customerContact = '',
    String? customerAddress,
    required String title,
    String? description,
    required DateTime referenceDate,
    String? eventLocation,
    required DateTime validUntil,
    List<SubEvent> subEvents = const [],
    List<OrderItem> items = const [],
    double eventCharges = 0.0,
    double discountPercent = 0.0,
    double discountAmount = 0.0,
    List<BillServiceCharge> serviceCharges = const [],
    String? notes,
    QuotationStatus status = QuotationStatus.draft,
    Map<String, dynamic>? customData,
  }) async {
    final now = DateTime.now();
    final quotationNumber = await _nextQuotationNumber();
    final totalAmount = _calculateTotal(
      type: quotationType,
      subEvents: subEvents,
      items: items,
      eventCharges: eventCharges,
      discountAmount: discountAmount,
      serviceCharges: serviceCharges,
    );

    final entity = QuotationEntity.create(
      quotationNumber: quotationNumber,
      quotationType: quotationType.index,
      customerId: customerId,
      customerName: customerName,
      customerContact: customerContact,
      customerAddress: customerAddress,
      title: title,
      description: description,
      referenceDate: referenceDate,
      eventLocation: eventLocation,
      validUntil: validUntil,
      subEvents: subEvents.map(SubEventEmbedded.fromDomain).toList(),
      items: items.map(OrderItemEmbedded.fromDomain).toList(),
      eventCharges: eventCharges,
      discountPercent: discountPercent,
      discountAmount: discountAmount,
      totalAmount: totalAmount,
      notes: notes,
      status: status.index,
      customDataJson: _encodeCustomData(
        customData: customData,
        serviceCharges: serviceCharges,
      ),
      createdAt: now,
      updatedAt: now,
      syncStatus: QuotationSyncStatus.newRecord,
    );

    await _db.saveQuotation(entity);

    notifyListeners();
    return entity;
  }

  Future<QuotationEntity?> updateQuotation({
    required int id,
    QuotationType? quotationType,
    String? customerId,
    String? customerName,
    String? customerContact,
    String? customerAddress,
    String? title,
    String? description,
    DateTime? referenceDate,
    String? eventLocation,
    DateTime? validUntil,
    List<SubEvent>? subEvents,
    List<OrderItem>? items,
    double? eventCharges,
    double? discountPercent,
    double? discountAmount,
    List<BillServiceCharge>? serviceCharges,
    String? notes,
    QuotationStatus? status,
    Map<String, dynamic>? customData,
  }) async {
    final existing = await getQuotationById(id);
    if (existing == null) return null;

    final type = quotationType ?? QuotationType.values[existing.quotationType];
    final updatedSubEvents = subEvents ??
        existing.subEvents.map((e) => e.toDomain()).toList();
    final updatedItems =
        items ?? existing.items.map((e) => e.toDomain()).toList();
    final updatedEventCharges = eventCharges ?? existing.eventCharges;
    final updatedDiscountPercent =
        discountPercent ?? existing.discountPercent;
    final updatedDiscountAmount = discountAmount ?? existing.discountAmount;
    final updatedServiceCharges =
        serviceCharges ?? existing.toDomain().serviceCharges;

    existing.quotationType = type.index;
    existing.customerId = customerId ?? existing.customerId;
    existing.customerName = customerName ?? existing.customerName;
    existing.customerContact = customerContact ?? existing.customerContact;
    existing.customerAddress = customerAddress ?? existing.customerAddress;
    existing.title = title ?? existing.title;
    existing.description = description ?? existing.description;
    existing.referenceDate = referenceDate ?? existing.referenceDate;
    existing.eventLocation = eventLocation ?? existing.eventLocation;
    existing.validUntil = validUntil ?? existing.validUntil;
    existing.subEvents =
        updatedSubEvents.map(SubEventEmbedded.fromDomain).toList();
    existing.items = updatedItems.map(OrderItemEmbedded.fromDomain).toList();
    existing.eventCharges = updatedEventCharges;
    existing.discountPercent = updatedDiscountPercent;
    existing.discountAmount = updatedDiscountAmount;
    existing.totalAmount = _calculateTotal(
      type: type,
      subEvents: updatedSubEvents,
      items: updatedItems,
      eventCharges: updatedEventCharges,
      discountAmount: updatedDiscountAmount,
      serviceCharges: updatedServiceCharges,
    );
    existing.notes = notes ?? existing.notes;
    existing.status = status?.index ?? existing.status;
    existing.customDataJson = _encodeCustomData(
      customData: customData,
      serviceCharges: updatedServiceCharges,
      existingJson: existing.customDataJson,
    );
    existing.updatedAt = DateTime.now();
    if (existing.syncStatus == QuotationSyncStatus.synced) {
      existing.syncStatus = QuotationSyncStatus.updated;
    }

    await _db.saveQuotation(existing);

    notifyListeners();
    return existing;
  }

  Future<bool> deleteQuotation(int id) async {
    final existing = await getQuotationById(id);
    if (existing == null) return false;

    // Offline-only: drop the local row. No cloud tombstone is required.
    await _db.deleteQuotationById(id);

    notifyListeners();
    return true;
  }

  Future<List<QuotationEntity>> getAllQuotations() async {
    final quotations = (await _db.loadQuotations())
        .where(
          (quotation) => quotation.syncStatus != QuotationSyncStatus.deleted,
        )
        .toList();
    quotations.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return quotations;
  }

  Stream<List<QuotationEntity>> watchAllQuotations() {
    return _db.watchQuotations().map((rows) {
      final quotations = rows
          .where(
            (quotation) => quotation.syncStatus != QuotationSyncStatus.deleted,
          )
          .toList();
      quotations.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return quotations;
    });
  }

  Future<QuotationEntity?> getQuotationById(int id) async {
    for (final quotation in await _db.loadQuotations()) {
      if (quotation.id == id) return quotation;
    }
    return null;
  }

  Future<int> getTotalCount() async {
    return (await _db.loadQuotations())
        .where(
          (quotation) => quotation.syncStatus != QuotationSyncStatus.deleted,
        )
        .length;
  }
}
