import 'package:flutter/foundation.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/local_import.dart';
import '../../../../core/database/local_store.dart';
import '../../../../core/services/local_database.dart';
import '../../../../core/services/dashboard_refresh_service.dart';
import '../../../../core/utils/date_time_parser.dart';
import '../../../billing/offline/controllers/bill_offline_controller.dart';
import '../../../billing/offline/entities/bill_entity.dart';
import '../../../billing/domain/utils/bill_replacement.dart';
import '../../../billing/domain/utils/return_settlement.dart';
import '../../domain/entities/customer_transaction.dart'
    show PaymentMode, PaymentModeExtension;
import '../../domain/utils/adjusted_amount_sync.dart';
import '../../domain/utils/bill_ledger_reference.dart';
import '../../domain/utils/dual_write_ghost_payment.dart';
import '../entities/customer_transaction_entity.dart';
import '../entities/customer_entity.dart';
import '../utils/bill_ledger_links.dart';

// Controller for handling customer transaction CRUD operations
class CustomerTransactionOfflineController extends ChangeNotifier {
  static CustomerTransactionOfflineController? _instance;

  final AppDatabase _db;

  CustomerTransactionOfflineController._(this._db);

  // Get the singleton instance
  static CustomerTransactionOfflineController get instance {
    _instance ??= CustomerTransactionOfflineController._(
      LocalDatabase.instance.db,
    );
    return _instance!;
  }

  // Reset instance (for testing)
  static void resetInstance() {
    _instance = null;
  }

  // ==================== CREATE ====================

  // Add a payment transaction (customer paid money)
  Future<CustomerTransactionEntity> addPaymentTransaction({
    required String customerId,
    required String customerName,
    required double amount,
    String? description,
    String? paymentMethod,
    DateTime? transactionDate,
    bool allocateToBills = false,
    String? billId,
  }) async {
    debugPrint(
      '[TransactionOffline] Adding payment: $amount for customer: $customerId',
    );

    final customer = await _getCustomerByIdOrServerId(customerId);
    final now = DateTime.now();

    // Split into per-bill payments so bill delete can reverse the right credits.
    // Callers must NOT dual-write one full Firebase RECEIVED for this path —
    // only the last row would get stamped and sync/import would double-credit.
    if (allocateToBills && amount > 0 && billId == null) {
      final last = await _allocatePaymentToBillsAsTransactions(
        customer: customer,
        customerId: customerId,
        customerName: customerName,
        amount: amount,
        description: description,
        paymentMethod: paymentMethod,
        transactionDate: transactionDate ?? now,
      );
      notifyListeners();
      DashboardRefreshService.instance.notifyDataChanged(
        DataChangeType.customer,
      );
      return last;
    }

    final currentPending = customer?.currentPendingAmount ?? 0.0;
    final newPending = currentPending - amount;

    final transaction = CustomerTransactionEntity(
      customerId: customerId,
      customerName: customerName,
      transactionType: TransactionType.payment,
      amount: amount,
      balanceAfter: newPending,
      referenceId: billId,
      referenceType: billId != null ? 'bill' : null,
      description: description,
      paymentMethod: paymentMethod,
      transactionDate: transactionDate ?? now,
      createdAt: now,
      updatedAt: now,
    );

    await _db.transaction(() async {
      await _db.saveTransaction(transaction);

      if (customer != null) {
        customer.currentPendingAmount = newPending;
        customer.updatedAt = DateTime.now();
        customer.isSynced = false;
        await _db.saveCustomer(customer);
      }
    });

    debugPrint('[TransactionOffline] Payment saved. New pending: $newPending');
    if (allocateToBills && amount > 0 && billId != null) {
      await _allocatePaymentToBills(customer, customerId, amount);
    }
    notifyListeners();
    DashboardRefreshService.instance.notifyDataChanged(DataChangeType.customer);
    return transaction;
  }

  // Add a bill transaction (customer owes money)
  Future<CustomerTransactionEntity> addBillTransaction({
    required String customerId,
    required String customerName,
    required double amount,
    required String billId,
    String? description,
  }) async {
    debugPrint(
      '[TransactionOffline] Adding bill transaction: $amount for customer: $customerId',
    );

    // Get current pending amount
    final customer = await _getCustomerByIdOrServerId(customerId);
    final currentPending = customer?.currentPendingAmount ?? 0.0;
    final newPending = currentPending + amount;

    final transaction = CustomerTransactionEntity.bill(
      customerId: customerId,
      customerName: customerName,
      amount: amount,
      balanceAfter: newPending,
      billId: billId,
      description: description,
    );

    await _db.transaction(() async {
      await _db.saveTransaction(transaction);

      // Update customer pending amount
      if (customer != null) {
        customer.currentPendingAmount = newPending;
        customer.updatedAt = DateTime.now();
        customer.isSynced = false;
        await _db.saveCustomer(customer);
      }
    });

    debugPrint(
      '[TransactionOffline] Bill transaction saved. New pending: $newPending',
    );
    notifyListeners();
    DashboardRefreshService.instance.notifyDataChanged(DataChangeType.customer);
    return transaction;
  }

  Future<List<BillEntity>> _openBillsForCustomer(
    CustomerEntity? customer,
    String customerId,
  ) async {
    final ids = <String>{customerId};
    if (customer != null) {
      final serverId = customer.serverId;
      if (serverId != null && serverId.isNotEmpty) ids.add(serverId);
      ids.add('local_${customer.id}');
      ids.add('${customer.id}');
    }

    final billsController = BillOfflineController.instance;
    final seen = <int>{};
    final bills = <BillEntity>[];
    for (final id in ids) {
      if (id.isEmpty) continue;
      for (final bill in await billsController.getBillsByCustomerId(id)) {
        final due = _billOpenDue(bill);
        if (due > 0.009 && seen.add(bill.id)) {
          bills.add(bill);
        }
      }
    }
    bills.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return bills;
  }

  /// Open amount on a bill. Heals 0/0 rows that still have a finalAmount due.
  double _billOpenDue(BillEntity bill) {
    if (bill.pendingAmount > 0.009) return bill.pendingAmount;
    final stored = bill.paidAmount + bill.pendingAmount;
    if (stored <= 0.009 &&
        bill.finalAmount > 0.009 &&
        bill.paymentStatus != BillPaymentStatus.paid) {
      return bill.finalAmount;
    }
    return 0;
  }

  /// Paid money already handed back to the customer for [bill]: returned value
  /// minus what the return ledger rows took off the pending amount. 0 when the
  /// bill has no return row (walk-in bill or a return from before this split).
  Future<double> cashRefundForBill(BillEntity bill) async {
    var cleared = 0.0;
    var rows = 0;
    for (final tx in await _ledgerRowsOfBill(bill)) {
      if (tx.transactionType != TransactionType.billReturn) continue;
      cleared += tx.amount;
      rows++;
    }
    if (rows == 0) return 0;
    return ReturnSettlement.cashRefundFromLedger(
      returnedValue: bill.returnedValue,
      clearedPending: cleared,
    );
  }

  /// Ledger rows that belong to [bill], whatever number it had when they were
  /// written (see [BillLedgerLinks]).
  Future<List<CustomerTransactionEntity>> _ledgerRowsOfBill(
    BillEntity bill,
  ) async {
    final customerId = bill.customerId?.trim() ?? '';
    if (customerId.isEmpty) {
      // No customer: a number like local_5 cannot be told apart from the
      // number of another customer's bill.
      final serverId = bill.serverId ?? '';
      return serverId.isEmpty
          ? const []
          : _db.loadTransactionsByReferenceIds({serverId});
    }
    final keys = {...await _aliasesForCustomerKey(customerId), customerId};
    final rows = await _db.loadTransactionsForCustomerKeys(keys);
    final bills = await BillOfflineController.instance.getBillsByCustomerIds(
      keys,
    );
    final links = BillLedgerLinks(bills: bills, rows: rows);
    final localKey = 'local_${bill.id}';
    final names = [
      if ((bill.serverId ?? '').isNotEmpty) bill.serverId!,
      if (links.billFor(localKey)?.id == bill.id) localKey,
    ];
    bool belongs(CustomerTransactionEntity tx) {
      if ((tx.referenceId ?? '').isNotEmpty) {
        return links.billFor(tx.referenceId)?.id == bill.id;
      }
      // Old rows name the bill only in their text.
      return names.any(
        (name) =>
            BillLedgerReference.descriptionMentionsBill(tx.description, name),
      );
    }

    return rows.where(belongs).toList();
  }

  /// Rebuild each bill's paid/pending from ledger payments/returns for a customer.
  Future<void> reconcileBillBalancesFromLedger(String customerId) async {
    final customer = await _getCustomerByIdOrServerId(customerId);
    final keys = customer != null
        ? customerIdAliases(customer)
        : await _aliasesForCustomerKey(customerId);

    final billsController = BillOfflineController.instance;
    final bills = await billsController.getBillsByCustomerIds(keys);
    if (bills.isEmpty) return;

    final linkedPaid = <int, double>{for (final b in bills) b.id: 0.0};
    final linkedReturned = <int, double>{for (final b in bills) b.id: 0.0};
    var unallocatedPayments = 0.0;
    var hasUnplacedPayments = false;

    final rows = await _db.loadTransactionsForCustomerKeys(keys);
    final links = BillLedgerLinks(bills: bills, rows: rows);
    for (final tx in rows) {
      switch (tx.transactionType) {
        case TransactionType.payment:
          final bill = links.billFor(tx.referenceId);
          if (bill != null) {
            linkedPaid[bill.id] = linkedPaid[bill.id]! + tx.amount;
          } else if (tx.referenceId == null || tx.referenceId!.isEmpty) {
            unallocatedPayments += tx.amount;
          } else {
            hasUnplacedPayments = true;
          }
        case TransactionType.billReturn:
          final bill = links.billFor(tx.referenceId);
          if (bill != null) {
            linkedReturned[bill.id] =
                linkedReturned[bill.id]! + tx.amount;
          }
        case TransactionType.billCreated:
        case TransactionType.adjustment:
          break;
      }
    }

    // Apply unallocated payments FIFO to oldest bills after linked credits.
    final ordered = List<BillEntity>.of(bills)
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final effectivePaid = <int, double>{};
    final chargeableByBill = <int, double>{};
    final rebuildFromLedger = <int, bool>{};

    for (final bill in ordered) {
      // A return ledger row holds only the part taken off the pending amount;
      // the paid money handed back is not in it. The returned value therefore
      // comes from the bill lines (older rows hold the same full value).
      final ledgerReturned = linkedReturned[bill.id] ?? 0.0;
      final returned = ledgerReturned > bill.returnedValue
          ? ledgerReturned
          : bill.returnedValue;
      final linked = linkedPaid[bill.id] ?? 0.0;
      final fromLedger =
          (bill.finalAmount - returned).clamp(0.0, double.infinity);
      final stored = bill.paidAmount + bill.pendingAmount;
      // Prefer stored chargeable when present. After a return it is always the
      // bill minus the returned goods: a stored amount from before the return
      // (another phone, a download) must not make the bill due again.
      // The same when more was paid for the bill than it holds in total.
      final chargeable =
          stored > 0.009 && returned <= 0.009 && linked <= stored + 0.05
          ? stored
          : fromLedger;
      chargeableByBill[bill.id] = chargeable;

      final hasLedgerSignal = linked > 0.009 || returned > 0.009;
      final isZeroed = bill.paidAmount <= 0.009 && bill.pendingAmount <= 0.009;
      // Rebuild when ledger has bill-linked rows, or heal empty 0/0 balances.
      // Do NOT wipe a locally paid bill that simply has no payment tx row.
      rebuildFromLedger[bill.id] = hasLedgerSignal || isZeroed;

      if (hasLedgerSignal) {
        // A payment of an unknown bill may be this bill's: keep what it says.
        final paid = linked <= 0.009 && hasUnplacedPayments
            ? bill.paidAmount
            : linked;
        effectivePaid[bill.id] = paid > chargeable ? chargeable : paid;
      } else if (isZeroed) {
        effectivePaid[bill.id] =
            bill.paymentStatus == BillPaymentStatus.paid ? chargeable : 0.0;
      } else {
        effectivePaid[bill.id] = bill.paidAmount;
      }
    }

    if (unallocatedPayments > 0.009) {
      for (final bill in ordered) {
        if (unallocatedPayments <= 0.009) break;
        final chargeable = chargeableByBill[bill.id] ?? 0.0;
        final already = effectivePaid[bill.id] ?? 0.0;
        final room = chargeable - already;
        if (room <= 0.009) continue;
        final applied =
            unallocatedPayments > room ? room : unallocatedPayments;
        effectivePaid[bill.id] = already + applied;
        unallocatedPayments -= applied;
        rebuildFromLedger[bill.id] = true;
      }
    }

    var changed = false;
    for (final bill in bills) {
      if (rebuildFromLedger[bill.id] != true) continue;

      final chargeable = chargeableByBill[bill.id] ?? 0.0;
      final paid = (effectivePaid[bill.id] ?? 0.0).clamp(0.0, chargeable);
      final pending = (chargeable - paid).clamp(0.0, double.infinity);
      final status = pending <= 0.009
          ? BillPaymentStatus.paid
          : (paid <= 0.009
                ? BillPaymentStatus.pending
                : BillPaymentStatus.partiallyPaid);

      if ((bill.paidAmount - paid).abs() <= 0.05 &&
          (bill.pendingAmount - pending).abs() <= 0.05 &&
          bill.paymentStatus == status) {
        continue;
      }

      await billsController.updateBill(
        id: bill.id,
        paidAmount: paid <= 0.009 ? 0 : paid,
        pendingAmount: pending <= 0.009 ? 0 : pending,
        paymentStatus: status,
      );
      changed = true;
    }

    if (changed) {
      debugPrint(
        '[TransactionOffline] Reconciled bill paid/pending for $customerId',
      );
      DashboardRefreshService.instance.notifyDataChanged(DataChangeType.bill);
    }
  }

  // Apply a later payment to the oldest open bills so invoice balances match the ledger.
  Future<void> _allocatePaymentToBills(
    CustomerEntity? customer,
    String customerId,
    double amount,
  ) async {
    await reconcileBillBalancesFromLedger(customerId);
    final bills = await _openBillsForCustomer(customer, customerId);
    var remaining = amount;
    var appliedAny = false;
    final billsController = BillOfflineController.instance;
    for (final bill in bills) {
      if (remaining <= 0.009) break;
      final due = _billOpenDue(bill);
      if (due <= 0.009) continue;
      final stored = bill.paidAmount + bill.pendingAmount;
      final chargeable = stored > 0.009 ? stored : bill.finalAmount;
      final applied = remaining > due ? due : remaining;
      final newPaid = bill.paidAmount + applied;
      final pending = chargeable - newPaid;
      await billsController.updateBill(
        id: bill.id,
        paidAmount: newPaid,
        pendingAmount: pending <= 0.009 ? 0 : pending,
        paymentStatus: pending <= 0.009
            ? BillPaymentStatus.paid
            : BillPaymentStatus.partiallyPaid,
      );
      remaining -= applied;
      appliedAny = true;
    }
    if (appliedAny) {
      DashboardRefreshService.instance.notifyDataChanged(DataChangeType.bill);
    }
  }

  /// Create one payment ledger row per bill (plus remainder as advance).
  Future<CustomerTransactionEntity> _allocatePaymentToBillsAsTransactions({
    required CustomerEntity? customer,
    required String customerId,
    required String customerName,
    required double amount,
    String? description,
    String? paymentMethod,
    required DateTime transactionDate,
  }) async {
    // Heal 0/0 bill balances before allocating, or every payment becomes "advance".
    await reconcileBillBalancesFromLedger(customerId);
    final bills = await _openBillsForCustomer(customer, customerId);
    final billsController = BillOfflineController.instance;
    var remaining = amount;
    var runningPending = customer?.currentPendingAmount ?? 0.0;
    CustomerTransactionEntity? last;

    for (final bill in bills) {
      if (remaining <= 0.009) break;
      final due = _billOpenDue(bill);
      if (due <= 0.009) continue;
      final stored = bill.paidAmount + bill.pendingAmount;
      final chargeable = stored > 0.009 ? stored : bill.finalAmount;
      final applied = remaining > due ? due : remaining;
      runningPending -= applied;
      final billKey = bill.serverId ?? 'local_${bill.id}';
      final tx = CustomerTransactionEntity(
        customerId: customerId,
        customerName: customer?.name ?? customerName,
        transactionType: TransactionType.payment,
        amount: applied,
        balanceAfter: runningPending,
        referenceId: billKey,
        referenceType: 'bill',
        description: description ?? 'Payment for bill $billKey',
        paymentMethod: paymentMethod,
        transactionDate: transactionDate,
        createdAt: transactionDate,
        updatedAt: transactionDate,
      );
      await _db.saveTransaction(tx);
      last = tx;

      final newPaid = bill.paidAmount + applied;
      final pending = chargeable - newPaid;
      await billsController.updateBill(
        id: bill.id,
        paidAmount: newPaid,
        pendingAmount: pending <= 0.009 ? 0 : pending,
        paymentStatus: pending <= 0.009
            ? BillPaymentStatus.paid
            : BillPaymentStatus.partiallyPaid,
        // As in Billing: a bill has the type of its latest payment.
        paymentMode: (paymentMethod?.trim().isNotEmpty ?? false)
            ? PaymentModeExtension.fromString(paymentMethod!.trim()).value
            : null,
      );
      remaining -= applied;
    }

    if (remaining > 0.009) {
      runningPending -= remaining;
      last = CustomerTransactionEntity(
        customerId: customerId,
        customerName: customer?.name ?? customerName,
        transactionType: TransactionType.payment,
        amount: remaining,
        balanceAfter: runningPending,
        description: description ?? 'Advance payment',
        paymentMethod: paymentMethod,
        transactionDate: transactionDate,
        createdAt: transactionDate,
        updatedAt: transactionDate,
      );
      await _db.saveTransaction(last);
    }

    if (customer != null) {
      customer.currentPendingAmount = runningPending;
      customer.updatedAt = DateTime.now();
      customer.isSynced = false;
      await _db.saveCustomer(customer);
    }

    DashboardRefreshService.instance.notifyDataChanged(DataChangeType.bill);

    // Fallback if no open bills — single unallocated payment.
    if (last == null) {
      return addPaymentTransaction(
        customerId: customerId,
        customerName: customerName,
        amount: amount,
        description: description,
        paymentMethod: paymentMethod,
        transactionDate: transactionDate,
        allocateToBills: false,
      );
    }
    return last;
  }

  // Reduce what the customer owes after a sale return.
  Future<CustomerTransactionEntity> addReturnTransaction({
    required String customerId,
    required String customerName,
    required double amount,
    required String billId,
    String? description,
  }) async {
    debugPrint(
      '[TransactionOffline] Adding return: $amount for customer: $customerId',
    );

    final customer = await _getCustomerByIdOrServerId(customerId);
    final currentPending = customer?.currentPendingAmount ?? 0.0;
    final newPending = currentPending - amount;
    final now = DateTime.now();
    final transaction = CustomerTransactionEntity(
      customerId: customerId,
      customerName: customer?.name ?? customerName,
      transactionType: TransactionType.billReturn,
      amount: amount,
      balanceAfter: newPending,
      referenceId: billId,
      referenceType: 'bill',
      description: description,
      transactionDate: now,
      createdAt: now,
      updatedAt: now,
    );

    await _db.transaction(() async {
      await _db.saveTransaction(transaction);
      if (customer != null) {
        customer.currentPendingAmount = newPending;
        customer.updatedAt = DateTime.now();
        customer.isSynced = false;
        await _db.saveCustomer(customer);
      }
    });

    debugPrint('[TransactionOffline] Return saved. New pending: $newPending');
    notifyListeners();
    DashboardRefreshService.instance.notifyDataChanged(DataChangeType.customer);
    return transaction;
  }

  // Add manual adjustment transaction
  Future<CustomerTransactionEntity> addAdjustmentTransaction({
    required String customerId,
    required String customerName,
    required double amount,
    String? description,
  }) async {
    debugPrint(
      '[TransactionOffline] Adding adjustment: $amount for customer: $customerId',
    );

    final customer = await _getCustomerByIdOrServerId(customerId);
    final currentPending = customer?.currentPendingAmount ?? 0.0;
    final newPending = currentPending + amount; // Can be positive or negative

    final now = DateTime.now();
    final transaction = CustomerTransactionEntity(
      customerId: customerId,
      customerName: customerName,
      transactionType: TransactionType.adjustment,
      amount: amount,
      balanceAfter: newPending,
      description: description,
      transactionDate: now,
      createdAt: now,
      updatedAt: now,
    );

    await _db.transaction(() async {
      await _db.saveTransaction(transaction);

      if (customer != null) {
        customer.currentPendingAmount = newPending;
        customer.updatedAt = DateTime.now();
        customer.isSynced = false;
        await _db.saveCustomer(customer);
      }
    });

    notifyListeners();
    DashboardRefreshService.instance.notifyDataChanged(DataChangeType.customer);
    return transaction;
  }

  /// Credit a cancelled event / order advance back onto the customer ledger.
  ///
  /// The advance never lived on the ledger while the order was open (it only
  /// reduced the order's remaining). Cancelling already drops the remaining
  /// from display pending via EventOrderMath. Crediting [amount] here (as a
  /// negative adjustment) returns prepaid money as customer credit without
  /// double-counting against event figures. Call ONLY from the cancel flow;
  /// never from event booking / receive-payment-on-event paths.
  Future<CustomerTransactionEntity> addEventAdvanceRefundTransaction({
    required String customerId,
    required String customerName,
    required double amount,
    required String eventOrderId,
    String? description,
  }) async {
    if (amount <= 0.009) {
      throw ArgumentError('Order advance refund amount must be positive');
    }
    debugPrint(
      '[TransactionOffline] Event advance refund: $amount for $customerId '
      '(order $eventOrderId)',
    );

    final customer = await _getCustomerByIdOrServerId(customerId);
    final currentPending = customer?.currentPendingAmount ?? 0.0;
    // Negative adjustment = credit (reduces what the customer owes).
    final creditAmount = -amount;
    final newPending = currentPending + creditAmount;
    final now = DateTime.now();
    final transaction = CustomerTransactionEntity(
      customerId: customerId,
      customerName: customer?.name ?? customerName,
      transactionType: TransactionType.adjustment,
      amount: creditAmount,
      balanceAfter: newPending,
      referenceId: eventOrderId,
      referenceType: 'event_order',
      description: description ?? 'Order cancel advance refund',
      transactionDate: now,
      createdAt: now,
      updatedAt: now,
    );

    await _db.transaction(() async {
      await _db.saveTransaction(transaction);
      if (customer != null) {
        customer.currentPendingAmount = newPending;
        customer.updatedAt = DateTime.now();
        customer.isSynced = false;
        await _db.saveCustomer(customer);
      }
    });

    notifyListeners();
    DashboardRefreshService.instance.notifyDataChanged(DataChangeType.customer);
    return transaction;
  }

  // ==================== READ ====================

  /// Public alias set for finance/bills/events lookups (serverId / local_N / N).
  Future<Set<String>> aliasesForCustomerKey(String customerId) =>
      _aliasesForCustomerKey(customerId);

  Future<Set<String>> _aliasesForCustomerKey(String customerId) async {
    final customer = await _getCustomerByIdOrServerId(customerId);
    if (customer != null) return customerIdAliases(customer);
    final keys = <String>{customerId};
    if (customerId.startsWith('local_')) {
      keys.add(customerId.substring(6));
    } else {
      keys.add('local_$customerId');
    }
    return keys;
  }

  /// Firebase customer doc id for sync push; null if customer is not on server yet.
  Future<String?> resolveFirebaseCustomerId(String customerId) async {
    final customer = await _getCustomerByIdOrServerId(customerId);
    final serverId = customer?.serverId?.trim();
    if (serverId != null && serverId.isNotEmpty) return serverId;
    final raw = customerId.trim();
    if (raw.isEmpty || raw.startsWith('local_') || int.tryParse(raw) != null) {
      return null;
    }
    return raw;
  }

  // Get all transactions for a customer (matches serverId / local_ / numeric)
  Future<List<CustomerTransactionEntity>> getTransactionsByCustomerId(
    String customerId,
  ) async {
    final keys = await _aliasesForCustomerKey(customerId);
    final transactions = await _db.loadTransactionsForCustomerKeys(keys);
    transactions.sort(
      (a, b) => b.transactionDate.compareTo(a.transactionDate),
    );
    return transactions;
  }

  // Get transactions for a customer within date range
  Future<List<CustomerTransactionEntity>> getTransactionsByDateRange({
    required String customerId,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final keys = await _aliasesForCustomerKey(customerId);
    final transactions = await _db.loadTransactionsForCustomerKeys(
      keys,
      start: startDate,
      end: endDate,
    );
    transactions.sort(
      (a, b) => b.transactionDate.compareTo(a.transactionDate),
    );
    return transactions;
  }

  // Get transactions for this month
  Future<List<CustomerTransactionEntity>> getThisMonthTransactions(
    String customerId,
  ) async {
    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month, 1);
    final endOfMonth = DateTime(
      now.year,
      now.month + 1,
      1,
    ).subtract(const Duration(milliseconds: 1));

    return getTransactionsByDateRange(
      customerId: customerId,
      startDate: startOfMonth,
      endDate: endOfMonth,
    );
  }

  // Get transactions for this year
  Future<List<CustomerTransactionEntity>> getThisYearTransactions(
    String customerId,
  ) async {
    final now = DateTime.now();
    final startOfYear = DateTime(now.year, 1, 1);
    final endOfYear = DateTime(
      now.year + 1,
      1,
      1,
    ).subtract(const Duration(milliseconds: 1));

    return getTransactionsByDateRange(
      customerId: customerId,
      startDate: startOfYear,
      endDate: endOfYear,
    );
  }

  // Get transactions for last year
  Future<List<CustomerTransactionEntity>> getLastYearTransactions(
    String customerId,
  ) async {
    final now = DateTime.now();
    final startOfLastYear = DateTime(now.year - 1, 1, 1);
    final endOfLastYear = DateTime(
      now.year,
      1,
      1,
    ).subtract(const Duration(milliseconds: 1));

    return getTransactionsByDateRange(
      customerId: customerId,
      startDate: startOfLastYear,
      endDate: endOfLastYear,
    );
  }

  // Watch transactions for a customer
  Stream<List<CustomerTransactionEntity>> watchTransactionsByCustomerId(
    String customerId,
  ) async* {
    // Resolve aliases once; fall back to exact id if customer row is missing.
    Set<String> keys;
    try {
      keys = await _aliasesForCustomerKey(customerId);
    } catch (_) {
      keys = {customerId};
    }
    await for (final rows in _db.watchTransactions()) {
      final transactions = rows
          .where(
            (transaction) =>
                keys.contains(transaction.customerId) &&
                transaction.syncStatus != TransactionSyncStatus.deleted,
          )
          .toList();
      transactions.sort(
        (a, b) => b.transactionDate.compareTo(a.transactionDate),
      );
      yield transactions;
    }
  }

  // Get transaction by ID
  Future<CustomerTransactionEntity?> getTransactionById(int id) =>
      _db.loadTransactionById(id);

  // Get total payment received for a customer
  Future<double> getTotalPaymentsReceived(String customerId) async {
    final keys = await _aliasesForCustomerKey(customerId);
    final transactions = (await _db.loadTransactionsForCustomerKeys(keys)).where(
      (transaction) => transaction.transactionType == TransactionType.payment,
    );

    double total = 0.0;
    for (final t in transactions) {
      total += t.amount;
    }
    return total;
  }

  // Get total pending count (for summary)
  Future<int> getTotalCount() => _db.countActiveTransactions();

  // ==================== UPDATE ====================

  // Update transaction description
  Future<void> updateTransactionDescription(int id, String description) async {
    final transaction = await getTransactionById(id);
    if (transaction == null) return;

    transaction.description = description;
    transaction.updatedAt = DateTime.now();
    transaction.syncStatus = TransactionSyncStatus.updated;

    await _db.saveTransaction(transaction);

    notifyListeners();
  }

  /// Gives the payments of [bill] another type. Amounts, balances and bills are
  /// not touched. With several payments only those of type [from] change; the
  /// credit of replaced goods is no money and keeps its type.
  Future<void> relabelPaymentsOfBill(
    BillEntity bill, {
    required String from,
    required PaymentMode to,
    bool upload = true,
  }) async {
    final payments = [
      for (final tx in await _ledgerRowsOfBill(bill))
        if (tx.transactionType == TransactionType.payment &&
            tx.syncStatus != TransactionSyncStatus.deleted &&
            !BillReplacement.isCreditRow(tx.description))
          tx,
    ];
    final old = PaymentModeExtension.fromString(from);
    var changed = false;
    await _db.transaction(() async {
      for (final tx in payments) {
        final method = tx.paymentMethod?.trim() ?? '';
        final isOld =
            method.isNotEmpty && PaymentModeExtension.fromString(method) == old;
        if (payments.length > 1 && !isOld) continue;
        if (method == to.displayName) continue;
        tx.paymentMethod = to.displayName;
        tx.updatedAt = DateTime.now();
        if (upload && tx.syncStatus == TransactionSyncStatus.synced) {
          tx.syncStatus = TransactionSyncStatus.updated;
        }
        await _db.saveTransaction(tx);
        changed = true;
      }
    });
    if (changed) notifyListeners();
  }

  // ==================== DELETE ====================

  // Soft delete a transaction
  Future<void> deleteTransaction(int id) async {
    final transaction = await getTransactionById(id);
    if (transaction == null) return;

    final customerId = transaction.customerId;
    final wasPayment = transaction.transactionType == TransactionType.payment;

    // Reverse the effect on customer pending amount
    final customer = await _getCustomerByIdOrServerId(customerId);

    await _db.transaction(() async {
      transaction.syncStatus = TransactionSyncStatus.deleted;
      transaction.updatedAt = DateTime.now();
      await _db.saveTransaction(transaction);

      // Reverse the original effect:
      // - billCreated / positive adjustment increased pending → subtract
      // - payment / billReturn decreased pending → add back
      // - signed adjustment: reverse by subtracting the signed amount
      if (customer != null) {
        switch (transaction.transactionType) {
          case TransactionType.payment:
          case TransactionType.billReturn:
            customer.currentPendingAmount += transaction.amount;
            break;
          case TransactionType.billCreated:
            customer.currentPendingAmount -= transaction.amount;
            break;
          case TransactionType.adjustment:
            customer.currentPendingAmount -= transaction.amount;
            break;
        }
        customer.updatedAt = DateTime.now();
        customer.isSynced = false;
        await _db.saveCustomer(customer);
      }
    });

    // Payment delete must rebuild bill paid/pending from remaining ledger rows
    // so invoice cards do not keep a stale paid amount.
    if (wasPayment && customerId.isNotEmpty) {
      await reconcileBillBalancesFromLedger(customerId);
    }

    notifyListeners();
    DashboardRefreshService.instance.notifyDataChanged(DataChangeType.customer);
  }

  /// Reverse all ledger rows tied to a bill (on bill delete).
  /// Returns the sum of payment amounts that were reversed (for orphan detection).
  ///
  /// With [bill] only rows of that bill are touched. A number like local_5
  /// alone can also be on rows of another customer, written before a new
  /// sign-in, and reversing those made that customer's balance negative.
  Future<double> reverseTransactionsForBill(
    String billId, {
    BillEntity? bill,
  }) async {
    if (billId.isEmpty) return 0;
    final keys = BillLedgerReference.referenceKeysFor(billId);

    final matches = bill != null
        ? await _ledgerRowsOfBill(bill)
        : (await _db.loadActiveTransactions()).where((tx) {
            if (tx.syncStatus == TransactionSyncStatus.deleted) return false;
            final ref = tx.referenceId;
            if (ref != null && keys.contains(ref)) return true;
            // Exact bill-key match only — never String.contains
            // (local_1 ≠ local_10).
            for (final key in keys) {
              if (BillLedgerReference.descriptionMentionsBill(
                tx.description,
                key,
              )) {
                return true;
              }
            }
            return false;
          }).toList();

    var reversedPayments = 0.0;
    for (final tx in matches) {
      if (tx.transactionType == TransactionType.payment) {
        reversedPayments += tx.amount;
      }
      await deleteTransaction(tx.id);
    }
    return reversedPayments;
  }

  /// After a Firebase write, stamp the local row so sync will not create a duplicate.
  Future<void> markSyncedWithServerId(int localId, String serverId) async {
    final transaction = await getTransactionById(localId);
    if (transaction == null) return;
    transaction.serverId = serverId;
    transaction.syncStatus = TransactionSyncStatus.synced;
    transaction.updatedAt = DateTime.now();
    await _db.saveTransaction(transaction);
  }

  /// Mark several local rows synced without attaching a shared server id.
  /// Used when a single cloud RECEIVED must not overwrite split local amounts.
  Future<void> markLocalIdsSynced(Iterable<int> localIds) async {
    final now = DateTime.now();
    for (final id in localIds) {
      final transaction = await getTransactionById(id);
      if (transaction == null) continue;
      if (transaction.syncStatus == TransactionSyncStatus.deleted) continue;
      transaction.syncStatus = TransactionSyncStatus.synced;
      transaction.updatedAt = now;
      await _db.saveTransaction(transaction);
    }
  }

  // Earlier versions recorded every bill (and the payment taken while billing)
  // twice: once locally and once directly in Firestore. The Firestore copy came
  // back through sync as a second ledger row and inflated the customer's
  // pending amount. This finds those second copies: they carry the old fixed
  // wording and always have a matching local entry of the same amount created
  // within minutes. Entries without such a partner are never touched.
  static List<CustomerTransactionEntity> findDuplicateBillingEntries(
    List<CustomerTransactionEntity> transactions,
  ) {
    const window = Duration(minutes: 3);
    final live = transactions
        .where((t) => t.syncStatus != TransactionSyncStatus.deleted)
        .toList();
    final used = <int>{};
    final duplicates = <CustomerTransactionEntity>[];

    bool isCopy(CustomerTransactionEntity t) {
      final d = t.description ?? '';
      if (t.transactionType == TransactionType.billCreated) {
        return d == 'Bill generated';
      }
      if (t.transactionType == TransactionType.payment) {
        return d.startsWith('Payment during billing');
      }
      return false;
    }

    bool isOriginal(CustomerTransactionEntity t, CustomerTransactionEntity c) {
      if (t.transactionType != c.transactionType) return false;
      final d = t.description ?? '';
      final prefix = c.transactionType == TransactionType.billCreated
          ? 'Bill #'
          : 'Payment for Bill #';
      return d.startsWith(prefix);
    }

    for (final copy in live.where(isCopy)) {
      for (final original in live) {
        if (identical(original, copy) || used.contains(original.id)) continue;
        if (!isOriginal(original, copy)) continue;
        if ((original.amount - copy.amount).abs() > 0.009) continue;
        if (original.createdAt.difference(copy.createdAt).abs() > window) {
          continue;
        }
        used.add(original.id);
        duplicates.add(copy);
        break;
      }
    }
    return duplicates;
  }

  // Delete the given duplicate entries, reversing their effect on the
  // customer's pending amount (same as deleting them one by one).
  Future<void> removeTransactions(
    List<CustomerTransactionEntity> entries,
  ) async {
    for (final entry in entries) {
      await deleteTransaction(entry.id);
    }
  }

  // ==================== HELPERS ====================

  /// All ID forms that may appear on ledger rows for one customer.
  Set<String> customerIdAliases(CustomerEntity customer) {
    final keys = <String>{'local_${customer.id}', '${customer.id}'};
    final serverId = customer.serverId;
    if (serverId != null && serverId.isNotEmpty) keys.add(serverId);
    return keys;
  }

  /// Resolve `serverId`, numeric local id, or `local_<id>` billing keys.
  Future<CustomerEntity?> _getCustomerByIdOrServerId(String customerId) async {
    final raw = customerId.trim();
    if (raw.isEmpty) return null;

    final byServer = await _db.loadCustomerByServerId(raw);
    if (byServer != null) return byServer;

    var localId = int.tryParse(raw);
    if (localId == null && raw.startsWith('local_')) {
      localId = int.tryParse(raw.substring(6));
    }
    if (localId != null) return _db.loadCustomerById(localId);

    return null;
  }

  /// Rebuild receivable from non-deleted ledger rows (source of truth).
  ///
  /// [onlyIfChanged]: leave the customer row alone when the balance is already
  /// right. Used where nothing was edited here (pull, repair on open); marking
  /// the row as changed there uploaded it again after every pull.
  Future<double> recomputeCustomerPending(
    String customerId, {
    bool onlyIfChanged = false,
  }) async {
    final customer = await _getCustomerByIdOrServerId(customerId);
    if (customer == null) return 0;

    // Heal prior dual-write collapses before summing the ledger.
    await _purgeDualWriteGhostPayments(customerId);
    // Keep invoice paid/pending aligned with ledger credits for this customer.
    await reconcileBillBalancesFromLedger(customerId);

    final keys = customerIdAliases(customer);
    double pending = 0;
    for (final tx in await _db.loadTransactionsForCustomerKeys(keys)) {
      switch (tx.transactionType) {
        case TransactionType.billCreated:
          pending += tx.amount;
        case TransactionType.payment:
        case TransactionType.billReturn:
          pending -= tx.amount;
        case TransactionType.adjustment:
          pending += tx.amount; // signed amount
      }
    }

    if (onlyIfChanged &&
        (customer.currentPendingAmount - pending).abs() < 0.0001) {
      return pending;
    }

    customer.currentPendingAmount = pending;
    customer.updatedAt = DateTime.now();
    customer.isSynced = false;
    await _db.saveCustomer(customer);
    notifyListeners();
    DashboardRefreshService.instance.notifyDataChanged(DataChangeType.customer);
    return pending;
  }

  /// Public entry to repair + recompute one customer's AR (safe to call on open).
  Future<double> repairAndRecomputePending(String customerId) =>
      recomputeCustomerPending(customerId, onlyIfChanged: true);

  // Get unsynced transactions count
  Future<int> getUnsyncedCount() => _db.countUnsyncedTransactions();

  // ==================== SYNC METHODS ====================

  // Get transactions that need to be pushed to server
  Future<List<CustomerTransactionEntity>> getTransactionsNeedingPush() async {
    return _db.loadTransactionsNeedingPush();
  }

  /// Newest row on this phone. Read it before a download starts.
  Future<int> newestLocalId() => _db.newestTransactionId();

  // Import transactions from server This will upsert based on serverId
  /// [newestLocalId]: rows saved on this phone after it cannot be in the
  /// download, so a new payment is never taken for an old one of the same
  /// amount.
  Future<void> importFromServer(
    List<Map<String, dynamic>> serverTransactions, {
    int? newestLocalId,
  }) async {
    if (serverTransactions.isEmpty) return;

    debugPrint(
      '[TransactionOffline] Importing ${serverTransactions.length} transactions from server',
    );

    final newest = newestLocalId ?? await _db.newestTransactionId();

    // First, build a map of customer IDs to names This needs to be done outside the write transaction
    final customerNames = <String, String>{};
    final uniqueCustomerIds = serverTransactions
        .map((t) => t['customerId'] as String?)
        .where((id) => id != null && id.isNotEmpty)
        .toSet();

    for (final customerId in uniqueCustomerIds) {
      final customer = await _getCustomerByIdOrServerId(customerId!);
      if (customer != null) {
        customerNames[customerId] = customer.name;
      }
    }

    await LocalImport.rows(
      serverTransactions,
      (data, _) async {
        final serverId = data['id'] as String?;
        if (serverId == null) return;

        // Check if we already have this transaction locally
        final existingTransaction = await _db.loadTransactionByServerId(
          serverId,
        );

        // Get customer name from our lookup map or from the data itself
        final customerId = data['customerId'] as String? ?? '';
        final customerName =
            customerNames[customerId] ??
            (data['customerName'] as String?) ??
            'Unknown Customer';

        if (existingTransaction != null) {
          // If local is modified, don't overwrite (local changes take priority)
          if (existingTransaction.syncStatus == TransactionSyncStatus.synced) {
            // Never replace a split/partial local amount with a larger cloud RECEIVED
            // (happens when only the last allocate row was stamped with the full payment id).
            final incoming = _createEntityFromServerData(
              data,
              existingTransaction.id,
              customerName,
            );
            if (existingTransaction.transactionType ==
                    TransactionType.payment &&
                incoming.transactionType == TransactionType.payment &&
                (incoming.amount - existingTransaction.amount).abs() > 0.05) {
              debugPrint(
                '[TransactionOffline] Skipping amount overwrite for $serverId '
                '(local ${existingTransaction.amount} vs cloud ${incoming.amount})',
              );
              return;
            }
            await _db.saveTransaction(incoming);
          }
        } else {
          // Link unsynced local twin (same bill + type + amount) instead of duplicating.
          final twin = await _findUnsyncedTwin(data, newest);
          if (twin != null) {
            twin.serverId = serverId;
            twin.syncStatus = TransactionSyncStatus.synced;
            twin.updatedAt = DateTime.now();
            await _db.saveTransaction(twin);
          } else if (await _linkOrSkipCoveredPayment(
            data,
            serverId,
            newest,
          )) {
            // Full cloud RECEIVED already represented by split local payments.
            return;
          } else {
            final entity = _createEntityFromServerData(data, null, customerName);
            if (entity.amount.abs() > 0.009) {
              await _db.saveTransaction(entity);
            }
          }
        }
      },
      db: _db,
    );

    // Recompute AR from ledger (also purges dual-write ghost payments).
    // Never at the same time as a bill, which also writes this balance.
    await LocalImport.rows(uniqueCustomerIds, (customerId, _) async {
      try {
        await recomputeCustomerPending(customerId!, onlyIfChanged: true);
      } catch (e) {
        debugPrint(
          '[TransactionOffline] Pending recompute failed for $customerId: $e',
        );
      }
    });

    debugPrint('[TransactionOffline] Import completed');
    notifyListeners();
  }

  /// Match an unsynced local row to a server txn to avoid double-counting on pull.
  Future<CustomerTransactionEntity?> _findUnsyncedTwin(
    Map<String, dynamic> data,
    int newestLocalId,
  ) async {
    final billId = data['billId'] as String?;
    final customerId = (data['customerId'] as String?) ?? '';
    final amount = (data['amount'] as num?)?.toDouble();
    if (amount == null || customerId.isEmpty) return null;

    final serverType =
        (data['transactionType'] as String?)?.toUpperCase() ?? '';
    final TransactionType? expected = switch (serverType) {
      'RECEIVED' => TransactionType.payment,
      'BILL_GENERATED' => TransactionType.billCreated,
      'REFUND' => TransactionType.billReturn,
      'ADJUSTED' => TransactionType.adjustment,
      _ => null,
    };
    if (expected == null) return null;

    // ADJUSTED: match signed amount (legacy positive magnitude → credit).
    final matchAmount = expected == TransactionType.adjustment
        ? AdjustedAmountSync.twinMatchAmount(
            serverAmount: amount,
            amountIsSigned: AdjustedAmountSync.readAmountIsSigned(data),
          )
        : amount;

    final aliases = await _aliasesForCustomerKey(customerId);
    aliases.add(customerId);
    for (final tx in await _db.loadUnsyncedTwinCandidates(aliases)) {
      if (tx.id > newestLocalId) continue;
      if (tx.transactionType != expected) continue;
      if ((tx.amount - matchAmount).abs() > 0.05) continue;
      if (billId != null && billId.isNotEmpty) {
        final ref = tx.referenceId;
        if (ref != null &&
            ref != billId &&
            ref != 'local_$billId' &&
            billId != 'local_$ref') {
          continue;
        }
      }
      return tx;
    }
    return null;
  }

  /// Cloud wrote one full RECEIVED while offline split it across bills.
  /// Link/mark those local rows instead of importing a second credit.
  Future<bool> _linkOrSkipCoveredPayment(
    Map<String, dynamic> data,
    String serverId,
    int newestLocalId,
  ) async {
    final serverType =
        (data['transactionType'] as String?)?.toUpperCase() ?? '';
    if (serverType != 'RECEIVED') return false;

    final customerId = (data['customerId'] as String?) ?? '';
    final amount = (data['amount'] as num?)?.toDouble();
    if (customerId.isEmpty || amount == null || amount <= 0.009) return false;

    final serverTime = parseFlexibleDateTime(data['createdAt']) ??
        DateTime.now();
    final aliases = await _aliasesForCustomerKey(customerId);
    final candidates = <CustomerTransactionEntity>[];

    for (final tx in await _db.loadTransactionsForCustomerKeys(aliases)) {
      if (tx.transactionType != TransactionType.payment) continue;
      // Already linked to this cloud doc — covered.
      if (tx.serverId == serverId) return true;
      // Skip rows already tied to a different cloud payment.
      if (tx.serverId != null && tx.serverId!.isNotEmpty) continue;
      if (tx.id > newestLocalId) continue;
      final delta = tx.transactionDate.difference(serverTime).abs();
      if (delta > const Duration(minutes: 15)) continue;
      candidates.add(tx);
    }

    if (candidates.isEmpty) return false;
    candidates.sort((a, b) => a.transactionDate.compareTo(b.transactionDate));

    // Prefer a contiguous allocate group whose amounts sum to the cloud payment.
    double sum = 0;
    final group = <CustomerTransactionEntity>[];
    for (final tx in candidates) {
      if (group.isNotEmpty) {
        final gap = tx.transactionDate
            .difference(group.last.transactionDate)
            .abs();
        if (gap > const Duration(minutes: 2)) {
          sum = 0;
          group.clear();
        }
      }
      group.add(tx);
      sum += tx.amount;
      if ((sum - amount).abs() <= 0.05) {
        // Stamp only the first row with the cloud id; mark the rest synced
        // without sharing that id (avoids amount overwrite on later pulls).
        group.first.serverId = serverId;
        group.first.syncStatus = TransactionSyncStatus.synced;
        group.first.updatedAt = DateTime.now();
        await _db.saveTransaction(group.first);
        if (group.length > 1) {
          await markLocalIdsSynced(group.skip(1).map((e) => e.id));
        }
        debugPrint(
          '[TransactionOffline] Linked split local payments '
          '(${group.length}) to cloud $serverId',
        );
        return true;
      }
      if (sum > amount + 0.05) {
        sum = tx.amount;
        group
          ..clear()
          ..add(tx);
      }
    }
    return false;
  }

  /// Soft-delete a full cloud RECEIVED that duplicates already-split local credits.
  ///
  /// Only deletes rows whose description matches a known dual-write ghost
  /// pattern — never amount+time alone.
  Future<void> _purgeDualWriteGhostPayments(String customerId) async {
    final aliases = await _aliasesForCustomerKey(customerId);
    final payments = (await _db.loadTransactionsForCustomerKeys(aliases))
        .where((tx) => tx.transactionType == TransactionType.payment)
        .toList()
      ..sort((a, b) => a.transactionDate.compareTo(b.transactionDate));

    if (payments.length < 2) return;

    // Build contiguous bill-linked allocate groups (created together).
    final groups = <List<CustomerTransactionEntity>>[];
    var current = <CustomerTransactionEntity>[];
    for (final tx in payments) {
      final hasBillRef =
          tx.referenceId != null && tx.referenceId!.isNotEmpty;
      if (!hasBillRef) {
        if (current.length >= 2) groups.add(List.of(current));
        current = [];
        continue;
      }
      if (current.isNotEmpty) {
        final gap =
            tx.transactionDate.difference(current.last.transactionDate).abs();
        if (gap > const Duration(minutes: 2)) {
          if (current.length >= 2) groups.add(List.of(current));
          current = [];
        }
      }
      current.add(tx);
    }
    if (current.length >= 2) groups.add(current);

    final victims = <int>{};
    for (final group in groups) {
      final groupIds = group.map((e) => e.id).toSet();
      final groupSum = group.fold<double>(0, (s, e) => s + e.amount);
      final groupStart = group.first.transactionDate;
      final groupEnd = group.last.transactionDate;

      for (final candidate in payments) {
        if (groupIds.contains(candidate.id)) continue;
        if (victims.contains(candidate.id)) continue;
        if (!looksLikeDualWriteGhostPayment(
          description: candidate.description,
          referenceId: candidate.referenceId,
        )) {
          continue;
        }
        if ((candidate.amount - groupSum).abs() > 0.05) continue;
        final inWindow = !candidate.transactionDate.isBefore(
              groupStart.subtract(const Duration(minutes: 3)),
            ) &&
            !candidate.transactionDate.isAfter(
              groupEnd.add(const Duration(minutes: 3)),
            );
        if (!inWindow) continue;
        victims.add(candidate.id);
      }
    }

    for (final id in victims) {
      debugPrint(
        '[TransactionOffline] Purging dual-write ghost payment localId=$id',
      );
      await deleteTransaction(id);
    }
  }

  // Create entity from server data
  CustomerTransactionEntity _createEntityFromServerData(
    Map<String, dynamic> data,
    int? existingId,
    String customerName,
  ) {
    // Map server transaction type to local enum
    TransactionType transactionType;
    final serverType =
        (data['transactionType'] as String?)?.toUpperCase() ?? 'RECEIVED';
    switch (serverType) {
      case 'RECEIVED':
        transactionType = TransactionType.payment;
        break;
      case 'BILL_GENERATED':
        transactionType = TransactionType.billCreated;
        break;
      case 'REFUND':
        transactionType = TransactionType.billReturn;
        break;
      case 'ADJUSTED':
        transactionType = TransactionType.adjustment;
        break;
      default:
        transactionType = TransactionType.payment;
    }

    final createdAt = parseFlexibleDateTimeOrNow(data['createdAt']);

    // Never fall back to balanceAfter — that corrupts recompute.
    var amount = (data['amount'] as num?)?.toDouble() ?? 0.0;
    // ADJUSTED: preserve signed amounts (orphanPaid reverse stays positive).
    // Legacy cloud docs without amountIsSigned used positive magnitude = credit.
    if (transactionType == TransactionType.adjustment) {
      amount = AdjustedAmountSync.fromServer(
        serverAmount: amount,
        amountIsSigned: AdjustedAmountSync.readAmountIsSigned(data),
      );
    }

    final entity = CustomerTransactionEntity(
      serverId: data['id'] as String?,
      customerId: (data['customerId'] as String?) ?? '',
      customerName: customerName,
      transactionType: transactionType,
      amount: amount,
      balanceAfter: ((data['balanceAfterTransaction'] ?? 0) as num).toDouble(),
      referenceId: data['billId'] as String?,
      referenceType: data['billId'] != null ? 'bill' : null,
      description: data['notes'] as String?,
      paymentMethod: data['paymentMode'] as String?,
      transactionDate: createdAt,
      syncStatus: TransactionSyncStatus.synced,
      createdAt: createdAt,
      updatedAt: createdAt,
    );

    // Preserve local ID if updating existing record
    if (existingId != null) {
      entity.id = existingId;
    }

    return entity;
  }

  // Update local transaction with server response after successful push
  Future<void> updateWithServerResponse(
    int localId,
    Map<String, dynamic> serverResponse,
  ) async {
    await _db.transaction(() async {
      final transaction = await getTransactionById(localId);
      if (transaction == null) return;

      transaction.serverId = serverResponse['id'] as String?;
      // Deleted while it was uploaded: the delete still has to be sent.
      if (transaction.syncStatus != TransactionSyncStatus.deleted) {
        transaction.syncStatus = TransactionSyncStatus.synced;
      }
      transaction.updatedAt = DateTime.now();

      await _db.saveTransaction(transaction);

      debugPrint(
        '[TransactionOffline] Updated transaction $localId with server ID: ${transaction.serverId}',
      );
    });
  }

  // Mark a transaction as synced
  Future<void> markAsSynced(int id) async {
    final transaction = await getTransactionById(id);
    if (transaction == null) return;

    transaction.syncStatus = TransactionSyncStatus.synced;
    transaction.updatedAt = DateTime.now();

    await _db.saveTransaction(transaction);
  }

  // Permanently delete a transaction (after server confirms deletion)
  Future<void> permanentlyDelete(int id) async {
    await _db.deleteTransactionById(id);
    debugPrint('[TransactionOffline] Permanently deleted transaction: $id');
  }

}
