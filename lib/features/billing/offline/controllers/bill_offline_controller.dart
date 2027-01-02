import 'package:c_billing/features/billing/domain/utils/bill_barcode.dart';
import 'package:c_billing/features/billing/domain/utils/bill_display_number.dart';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter/foundation.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/local_import.dart';
import '../../../../core/database/local_store.dart';
import '../../../../core/services/dashboard_refresh_service.dart';
import '../../../../core/services/local_database.dart';
import '../../../../core/services/sync_sent_check.dart';
import '../../../customer/offline/controllers/customer_transaction_offline_controller.dart';
import '../../../customer/domain/entities/customer_transaction.dart'
    show PaymentMode, PaymentModeExtension;
import '../../domain/entities/bill_extra_charge.dart';
import '../../domain/utils/bill_payment_type.dart';
import '../entities/bill_entity.dart';

// Offline-first controller for Bill CRUD operations. All operations go to the local database first, then sync in the background.
class BillOfflineController extends ChangeNotifier {
  static BillOfflineController? _instance;

  final AppDatabase _db;

  BillOfflineController._(this._db);

  // Get the singleton instance
  static BillOfflineController get instance {
    _instance ??= BillOfflineController._(LocalDatabase.instance.db);
    return _instance!;
  }

  // Reset instance (for testing)
  @visibleForTesting
  static void resetInstance() {
    _instance = null;
  }

  // ==================== CREATE ====================

  // Add a new bill locally Sets syncStatus to NEW for background sync
  Future<BillEntity> addBill({
    String? customerId,
    String? customerName,
    String? customerContact,
    required List<BillItemEmbedded> items,
    required double totalQuantity,
    required double totalAmount,
    double discountAmount = 0.0,
    double discountPercent = 0.0,
    required double finalAmount,
    DateTime? billDate,
    String? notes,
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
  }) async {
    final bill = BillEntity.create(
      customerId: customerId,
      customerName: customerName,
      customerContact: customerContact,
      items: items,
      totalQuantity: totalQuantity,
      totalAmount: totalAmount,
      discountAmount: discountAmount,
      discountPercent: discountPercent,
      finalAmount: finalAmount,
      billDate: billDate,
      notes: notes,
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
      patientName: patientName,
      doctorName: doctorName,
      rxNumber: rxNumber,
      syncStatus: BillSyncStatus.newRecord,
    );

    await _db.saveBill(bill);

    debugPrint(
      '[BillOffline] Bill added: ${bill.id}, customer: ${bill.customerName}, status: NEW',
    );
    notifyListeners();
    return bill;
  }

  // ==================== READ ====================

  // Get all bills (excluding deleted)
  Future<List<BillEntity>> getAllBills() => _db.loadActiveBills();

  /// Raw lines (see [BillItemEmbedded.toJson]) of every bill, newest first.
  /// For totals over all bills, which need no bill objects.
  Future<List<List<Map<String, dynamic>>>> getAllBillLines() async => [
    for (final raw in await _db.loadActiveBillLines())
      if (raw.isNotEmpty)
        if (jsonDecode(raw) case final List<dynamic> lines)
          lines.whereType<Map<String, dynamic>>().toList(),
  ];

  // Watch all bills for real-time updates (excluding deleted)
  Stream<List<BillEntity>> watchAllBills() {
    return _db.watchBills().map((rows) {
      final bills = rows
          .where((bill) => bill.syncStatus != BillSyncStatus.deleted)
          .toList();
      bills.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return bills;
    });
  }

  /// One bill, again after each change (used by the open payment QR).
  Stream<BillEntity?> watchBillById(int id) => _db.watchBillById(id);

  // Get bill by local id. Deleted rows are still returned, as before.
  Future<BillEntity?> getBillById(int id) => _db.loadBillById(id);

  // Get bill by server ID. Deleted rows are still returned, as before.
  Future<BillEntity?> getBillByServerId(String serverId) =>
      _db.loadBillByServerId(serverId);

  // Get bills by customer ID (matches serverId / local_N / numeric aliases)
  Future<List<BillEntity>> getBillsByCustomerId(String customerId) async {
    final keys = await _customerIdLookupKeys(customerId);
    return _db.loadBillsForCustomerKeys(keys);
  }

  /// Union bills across every known customer id form (server + local).
  Future<List<BillEntity>> getBillsByCustomerIds(Iterable<String> customerIds) async {
    final keys = <String>{};
    for (final id in customerIds) {
      if (id.trim().isEmpty) continue;
      keys.addAll(await _customerIdLookupKeys(id));
    }
    if (keys.isEmpty) return [];
    return _db.loadBillsForCustomerKeys(keys);
  }

  Future<Set<String>> _customerIdLookupKeys(String customerId) async {
    try {
      return await CustomerTransactionOfflineController.instance
          .aliasesForCustomerKey(customerId);
    } catch (_) {
      final keys = <String>{customerId};
      if (customerId.startsWith('local_')) {
        keys.add(customerId.substring(6));
      } else {
        keys.add('local_$customerId');
      }
      return keys;
    }
  }
  // Bills with a balance due for any of these customer ids (one SQL query).
  Future<List<BillEntity>> getOpenBillsByCustomerIds(Set<String> customerIds) =>
      _db.loadOpenBillsForCustomers(customerIds);

  /// Bills per product name (lower case) since [since]; see
  /// BillingProductRanking.
  Future<Map<String, int>> getBillCountsByProductName(DateTime since) =>
      _db.countBillsPerProductName(since);

  // Get bills by date range
  Future<List<BillEntity>> getBillsByDateRange(
    DateTime start,
    DateTime end,
  ) {
    // Inclusive billDate range, deleted bills excluded, newest createdAt first.
    return _db.loadBillsInDateRange(start, end);
  }

  /// Bills whose [BillEntity.billDate] is in range, plus bills with a
  /// [BillEntity.returnDate] in range (for CDNR period listing).
  Future<List<BillEntity>> getBillsForGstPeriod(
    DateTime start,
    DateTime end,
  ) {
    return _db.loadBillsForGstPeriod(start, end);
  }

  // Get today's bills
  Future<List<BillEntity>> getTodaysBills() async {
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));
    return getBillsByDateRange(startOfDay, endOfDay);
  }

  // Get pending payment bills
  Future<List<BillEntity>> getPendingPaymentBills() =>
      _db.loadPendingPaymentBills();

  /// Bills with the scanned or typed [code]: the code of the barcode, or the
  /// bill number as shown on this device.
  Future<List<BillEntity>> findBillsByCode(String code) async {
    final second = BillBarcode.decode(code);
    if (second != null) return _db.loadBillsCreatedAt(second);
    final number = code.trim().toUpperCase();
    final id = int.tryParse(
      RegExp(r'^BILL-\d{8}-(\d+)$').firstMatch(number)?[1] ?? '',
    );
    final bill = id == null ? null : await getBillById(id);
    if (bill == null ||
        bill.isMarkedForDeletion ||
        formatBillDisplayNumber(billDate: bill.billDate, localId: bill.id) !=
            number) {
      return const [];
    }
    return [bill];
  }

  // Search bills by customer name, contact, local id, server id, or bill number
  Future<List<BillEntity>> searchBills(String query) async {
    if (query.isEmpty) return getAllBills();

    final needle = query.toLowerCase().trim();
    final needleDigits = needle.replaceAll(RegExp(r'[^0-9a-z]'), '');
    final code = BillBarcode.decode(query) == null
        ? null
        : query.trim().toUpperCase();
    final bills = (await _db.loadActiveBills()).where((bill) {
      if (code != null && BillBarcode.encode(bill.createdAt) == code) {
        return true;
      }
      final localId = bill.id.toString();
      final serverId = (bill.serverId ?? '').toLowerCase();
      final name = (bill.customerName ?? '').toLowerCase();
      final contact = (bill.customerContact ?? '').toLowerCase();
      final dateStr = bill.billDate
          .toIso8601String()
          .substring(0, 10)
          .replaceAll('-', '');
      final billNumber =
          'bill-$dateStr-${(bill.serverId ?? localId).toLowerCase()}';
      final shortId = (bill.serverId ?? localId).toLowerCase();

      return name.contains(needle) ||
          contact.contains(needle) ||
          localId == needle ||
          serverId.contains(needle) ||
          shortId.contains(needleDigits) ||
          billNumber.contains(needle) ||
          'local_$localId' == needle;
    }).toList();
    bills.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return bills;
  }

  // ==================== UPDATE ====================

  // Update an existing bill
  Future<BillEntity?> updateBill({
    required int id,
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
    String? paymentMode,
  }) async {
    final existing = await getBillById(id);
    if (existing == null) {
      debugPrint('[BillOffline] Bill not found for update: $id');
      return null;
    }

    // Determine new sync status
    BillSyncStatus newSyncStatus;
    if (existing.syncStatus == BillSyncStatus.newRecord) {
      // Still new, hasn't been synced yet
      newSyncStatus = BillSyncStatus.newRecord;
    } else if (existing.syncStatus == BillSyncStatus.deleted) {
      // Don't update deleted records
      debugPrint('[BillOffline] Cannot update deleted bill: $id');
      return null;
    } else {
      // Mark as updated for sync
      newSyncStatus = BillSyncStatus.updated;
    }

    final updated = existing.copyWith(
      customerId: customerId,
      customerName: customerName,
      customerContact: customerContact,
      items: items,
      totalQuantity: totalQuantity,
      totalAmount: totalAmount,
      discountAmount: discountAmount,
      discountPercent: discountPercent,
      finalAmount: finalAmount,
      billDate: billDate,
      notes: notes,
      returnStatus: returnStatus,
      returnDate: returnDate,
      paymentStatus: paymentStatus,
      paidAmount: paidAmount,
      pendingAmount: pendingAmount,
      paymentMode: paymentMode,
      syncStatus: newSyncStatus,
    );

    await _db.saveBill(updated);

    debugPrint(
      '[BillOffline] Bill updated: $id, status: ${newSyncStatus.name}',
    );
    notifyListeners();
    // Returns (and payment edits) change dashboard Net Sales / Returns —
    // same bridge deleteBill already uses. Drift watchers alone can miss a
    // frame when the broadcast listener is not ready yet.
    DashboardRefreshService.instance.notifyDataChanged(DataChangeType.bill);
    return updated;
  }

  // Update payment for a bill
  Future<BillEntity?> updatePayment({
    required int id,
    required double paidAmount,
    required BillPaymentStatus paymentStatus,
    String? paymentMode,
  }) async {
    final existing = await getBillById(id);
    if (existing == null) return null;

    // After returns, paid + pending is the remaining chargeable (not finalAmount).
    final chargeable = existing.paidAmount + existing.pendingAmount;
    final pendingAmount = chargeable - paidAmount;

    return updateBill(
      id: id,
      paidAmount: paidAmount,
      pendingAmount: pendingAmount > 0 ? pendingAmount : 0,
      paymentStatus: paymentStatus,
      paymentMode: paymentMode,
    );
  }

  /// Corrects how the received money of a bill was paid. Only the label of the
  /// bill and of its payments in the ledger changes: amounts, pending money and
  /// balances are never written. Null when the bill has no received payment.
  Future<BillEntity?> changePaymentMode(int id, PaymentMode mode) async {
    final bill = await getBillById(id);
    if (bill == null || !BillPaymentType.hasPayment(bill.paidAmount)) {
      return null;
    }
    final before = bill.paymentMode;
    if (PaymentModeExtension.fromString(before) == mode) return bill;
    final changed = await updateBill(id: id, paymentMode: mode.value);
    if (changed == null) return null;
    try {
      await CustomerTransactionOfflineController.instance
          .relabelPaymentsOfBill(changed, from: before, to: mode);
    } catch (e) {
      // Bill and ledger must name the same type.
      await updateBill(id: id, paymentMode: before);
      rethrow;
    }
    return changed;
  }

  // Mark bill as returned
  Future<BillEntity?> markAsReturned(int id) async {
    return updateBill(id: id, returnStatus: true, returnDate: DateTime.now());
  }

  // ==================== DELETE ====================

  // Soft delete a bill (marks for deletion, syncs then removes)
  Future<bool> deleteBill(int id) async {
    final existing = await getBillById(id);
    if (existing == null) {
      debugPrint('[BillOffline] Bill not found for delete: $id');
      return false;
    }

    // Keep customer receivable in sync with the removed invoice.
    // If ledger reverse fails, abort — never delete the bill and leave orphan
    // ledger rows / wrong pending.
    final billKey = existing.serverId ?? 'local_${existing.id}';
    final customerId = existing.customerId;
    try {
      final txCtrl = CustomerTransactionOfflineController.instance;
      final totalReversedPayments = await txCtrl.reverseTransactionsForBill(
        billKey,
        bill: existing,
      );
      // Payments allocated via FIFO without billId stay as ledger credits.
      // Voiding the invoice must reverse that orphaned credit or pending goes negative.
      final orphanPaid = existing.paidAmount - totalReversedPayments;
      if (orphanPaid > 0.009 &&
          customerId != null &&
          customerId.isNotEmpty) {
        await txCtrl.addAdjustmentTransaction(
          customerId: customerId,
          customerName: existing.customerName ?? '',
          amount: orphanPaid,
          description:
              'Reverse allocated payment for deleted bill ${existing.serverId ?? existing.id}',
        );
      }
      if (customerId != null && customerId.isNotEmpty) {
        await txCtrl.recomputeCustomerPending(customerId);
      }
    } catch (e, st) {
      debugPrint('[BillOffline] Ledger reverse on delete failed: $e\n$st');
      return false;
    }

    // Always kept until the next sync, also when it was never synced: its
    // first upload may be running, and then the server copy must go too.
    // Mark for deletion, will be synced then removed
    final deleted = existing.copyWith(syncStatus: BillSyncStatus.deleted);
    await _db.saveBill(deleted);
    debugPrint('[BillOffline] Bill marked for deletion: $id');

    notifyListeners();
    DashboardRefreshService.instance.notifyDataChanged(DataChangeType.bill);
    return true;
  }

  // ==================== SYNC HELPERS ====================

  // Get all bills that need to be synced
  Future<List<BillEntity>> getUnsyncedBills() => _db.loadUnsyncedBills();

  // Get count of unsynced bills
  Future<int> getUnsyncedCount() => _db.countUnsyncedBills();

  // Mark a bill as synced with server ID
  /// [sent]: the record as uploaded. If it was edited meanwhile, it keeps
  /// waiting so the edit is uploaded too.
  Future<void> markAsSynced(int localId, String serverId, {BillEntity? sent}) async {
    await _db.transaction(() async {
      final existing = await getBillById(localId);
      if (existing == null) return;

      final isSame = sent == null ||
          sameContentAsSent(sent.toSyncPayload(), existing.toSyncPayload());
      final status = existing.syncStatus == BillSyncStatus.deleted
          ? BillSyncStatus.deleted
          : (isSame ? BillSyncStatus.synced : BillSyncStatus.updated);

      final synced = existing.copyWith(
        serverId: serverId,
        syncStatus: status,
      );

      await _db.saveBill(synced);

      debugPrint('[BillOffline] Bill marked as synced: $localId -> $serverId');
    });
    notifyListeners();
  }

  // Remove a bill after successful server deletion
  Future<void> removeAfterServerDelete(int id) async {
    await _db.deleteBillById(id);
    debugPrint('[BillOffline] Bill removed after server delete: $id');
    notifyListeners();
  }

  // Import bills from server (for initial sync or refresh)
  Future<void> importFromServer(List<Map<String, dynamic>> serverBills) async {
    var wrote = 0;
    final relabeled = <(BillEntity, String)>[];
    await LocalImport.rows(
      serverBills,
      (billData, _) async {
        final serverId = billData['id'] as String?;
        if (serverId == null) return;

        // Check if exists locally by serverId
        final existing = await _db.loadBillByServerId(serverId);

        if (existing != null) {
          // Only update if not locally modified AND server is newer
          if (existing.syncStatus == BillSyncStatus.synced) {
            // updatedAt may be a Firestore Timestamp or an ISO string.
            final rawUpdatedAt = billData['updatedAt'];
            final serverUpdatedAt = rawUpdatedAt is Timestamp
                ? rawUpdatedAt.toDate()
                : DateTime.tryParse(rawUpdatedAt?.toString() ?? '');
            if (serverUpdatedAt != null &&
                serverUpdatedAt.isAfter(existing.updatedAt)) {
              final updated = BillEntity.fromServer(billData);
              updated.id = existing.id;
              // Never wipe local paid/pending with empty server amounts. After
              // a return 0 and 0 are the real amounts.
              if (updated.paidAmount <= 0.009 &&
                  updated.pendingAmount <= 0.009 &&
                  updated.returnedValue <= 0.009 &&
                  (existing.paidAmount > 0.009 ||
                      existing.pendingAmount > 0.009)) {
                updated.paidAmount = existing.paidAmount;
                updated.pendingAmount = existing.pendingAmount;
                updated.paymentStatus = existing.paymentStatus;
              }
              await _db.saveBill(updated);
              wrote++;
              // Same money, other type: corrected on another device. With more
              // money it is the type of a new payment.
              if (updated.paymentMode != existing.paymentMode &&
                  (updated.paidAmount - existing.paidAmount).abs() <= 0.009) {
                relabeled.add((updated, existing.paymentMode));
              }
            }
          }
        } else {
          // Create new
          final newBill = BillEntity.fromServer(billData);
          await _db.saveBill(newBill);
          wrote++;
        }
      },
      db: _db,
    );
    for (final (bill, before) in relabeled) {
      try {
        await CustomerTransactionOfflineController.instance
            .relabelPaymentsOfBill(
              bill,
              from: before,
              to: PaymentModeExtension.fromString(bill.paymentMode),
              upload: false,
            );
      } catch (e) {
        debugPrint('[BillOffline] Payment type of ledger not updated: $e');
      }
    }

    notifyListeners();
    // Remote imports must refresh Net Sales / sales cards without app restart.
    // BillSyncService also notifies; this covers any other caller. Debounced
    // in OptimizedDashboardCubit.
    if (wrote > 0) {
      DashboardRefreshService.instance.notifyDataChanged(DataChangeType.bill);
    }
    debugPrint(
      '[BillOffline] Imported ${serverBills.length} bills from server '
      '($wrote written)',
    );
  }

  // ==================== STATISTICS ====================

  // Get total bill count
  Future<int> getTotalCount() => _db.countActiveBills();

  // Get total sales amount for a date range
  Future<double> getTotalSales({DateTime? startDate, DateTime? endDate}) async {
    final bills = await _db.loadActiveBillsExclusiveRange(
      start: startDate,
      end: endDate,
    );
    return bills.fold<double>(0.0, (total, b) => total + b.finalAmount);
  }

  // Get total pending amount
  Future<double> getTotalPendingAmount() async {
    final bills = await _db.loadPendingPaymentBills()
      ..sort((a, b) => a.id.compareTo(b.id));
    return bills.fold<double>(0.0, (total, b) => total + b.pendingAmount);
  }

  // Get bills with pending payment (for dashboard)
  Future<List<BillEntity>> getPendingBills() async {
    final bills = await _db.loadBillsWithPendingAmount();
    bills.sort((a, b) => b.pendingAmount.compareTo(a.pendingAmount));
    return bills;
  }

  // Get bill count
  Future<int> getBillCount() => _db.countActiveBills();

  // Clear all local bills (use with caution)
  Future<void> clearAll() async {
    await _db.clearBills();
    debugPrint('[BillOffline] All bills cleared');
    notifyListeners();
  }
}
