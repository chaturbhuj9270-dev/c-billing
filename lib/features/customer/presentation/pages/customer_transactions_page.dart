import 'package:c_billing/features/billing/domain/utils/bill_replacement.dart';
import 'package:c_billing/features/event_order/domain/utils/event_order_cancel_math.dart';
import 'package:c_billing/core/services/live_refresh_mixin.dart';
import 'package:c_billing/core/utils/money_format.dart';
import 'package:c_billing/core/utils/payment_amount_input.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:c_billing/core/utils/app_text_case.dart';
import 'package:intl/intl.dart';
import 'package:c_billing/core/services/dashboard_refresh_service.dart';
import '../../offline/controllers/customer_offline_controller.dart';
import '../../../billing/offline/controllers/bill_offline_controller.dart';
import '../../../billing/offline/entities/bill_entity.dart';
import '../../offline/controllers/customer_transaction_offline_controller.dart';
import '../../offline/entities/customer_transaction_entity.dart';
import '../../offline/utils/bill_ledger_links.dart';
import '../../data/services/customer_sync_service.dart';
import '../../data/services/customer_transaction_sync_service.dart';
import '../../../billing/data/services/bill_sync_service.dart';
import '../../../billing/domain/entities/bill.dart';
import '../../../billing/presentation/pages/bills_list_page.dart';
import '../../../event_order/offline/controllers/event_order_offline_controller.dart';
import '../../../event_order/offline/entities/event_order_entity.dart';
import '../../../event_order/domain/entities/event_order.dart';
import '../../../event_order/domain/utils/event_order_math.dart';
import '../../../event_order/data/services/event_order_sync_service.dart';
import '../../domain/receive_payment_split.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/common_widgets/range_calendar_sheet.dart';
import 'package:c_billing/common_widgets/app_horizontal_chip_strip.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/common_widgets/pull_to_refresh.dart';
import 'package:c_billing/core/services/live_sync_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/core/ui/app_scroll_behavior.dart';
import 'package:c_billing/core/ui/app_motion.dart';

// Built once: creating these for every ledger row slowed scrolling.
final _rowDateFormat = DateFormat('dd MMM yyyy, hh:mm a');
final _wholeRupees = NumberFormat('#,##,##0', 'en_IN');
final _exactRupees = NumberFormat('#,##,##0.00', 'en_IN');

// Date filter options for transactions
enum TransactionDateFilter { thisMonth, thisYear, lastYear, custom, all }

// Premium Customer Transactions Page Allows viewing and settling customer payments
class CustomerTransactionsPage extends StatefulWidget {
  final String customerId;
  final String customerLocalId;
  final String customerName;
  final String customerContact;
  final double currentPendingAmount;

  /// When true (e.g. desktop Collect), open the receive-payment sheet on launch.
  final bool autoOpenReceivePayment;

  const CustomerTransactionsPage({
    super.key,
    required this.customerId,
    required this.customerLocalId,
    required this.customerName,
    required this.customerContact,
    required this.currentPendingAmount,
    this.autoOpenReceivePayment = false,
  });

  @override
  State<CustomerTransactionsPage> createState() =>
      _CustomerTransactionsPageState();
}

class _CustomerTransactionsPageState extends State<CustomerTransactionsPage>
    with SingleTickerProviderStateMixin, LiveRefreshMixin<CustomerTransactionsPage> {
  @override
  Set<String> get liveRefreshEntities => const {'customer_transactions', 'customers', 'bills'};

  late AnimationController _animController;

  List<_CombinedItem> _combinedItems = [];
  bool _isLoading = true;
  TransactionDateFilter _selectedFilter = TransactionDateFilter.all;
  DateTime? _customStartDate;
  DateTime? _customEndDate;

  // Stats
  double _totalReceived = 0;
  double _currentPending = 0;
  final List<StreamSubscription<void>> _refreshSubscriptions = [];

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _currentPending = widget.currentPendingAmount;
    _listenForLedgerChanges();
    _syncAndLoadTransactions();
    if (widget.autoOpenReceivePayment && widget.currentPendingAmount > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showReceivePaymentSheet();
      });
    }
  }

  void _listenForLedgerChanges() {
    final refresh = DashboardRefreshService.instance;
    for (final stream in [
      refresh.onCustomerChanged,
      refresh.onBillChanged,
      refresh.onEventOrderChanged,
    ]) {
      _refreshSubscriptions.add(
        stream.listen((_) {
          if (mounted) _loadTransactions(silent: true);
        }),
      );
    }
  }

  // Sync transactions from server, then load from local storage
  Future<void> _syncAndLoadTransactions() async {
    // Prefer LiveSync light pull; if local ledger is empty after login wipe,
    // force a full server pull so macOS/desktop shows pending entries.
    try {
      await LiveSyncService.instance.refreshNow(
        liveRefreshEntities,
        minGap: Duration.zero,
      );
      final key = widget.customerId.isNotEmpty
          ? widget.customerId
          : widget.customerLocalId;
      if (key.isNotEmpty) {
        final local = await CustomerTransactionOfflineController.instance
            .getTransactionsByCustomerId(key);
        final alt = widget.customerLocalId != widget.customerId
            ? await CustomerTransactionOfflineController.instance
                .getTransactionsByCustomerId(widget.customerLocalId)
            : local;
        if (local.isEmpty && alt.isEmpty) {
          debugPrint(
            '[Transactions] Local ledger empty — forcing full refresh',
          );
          await CustomerTransactionSyncService.instance.forceFullRefresh();
        }
      }
    } catch (e) {
      debugPrint('[Transactions] Sync failed (will load local data): $e');
    }
    // Repair dual-write collapses even when pull returned nothing new.
    try {
      final key = widget.customerId.isNotEmpty
          ? widget.customerId
          : widget.customerLocalId;
      if (key.isNotEmpty) {
        await CustomerTransactionOfflineController.instance
            .repairAndRecomputePending(key);
      }
    } catch (e) {
      debugPrint('[Transactions] Ledger repair failed: $e');
    }
    if (!mounted) return;
    _loadTransactions();
  }

  @override
  void dispose() {
    for (final subscription in _refreshSubscriptions) {
      subscription.cancel();
    }
    _animController.dispose();
    super.dispose();
  }

  /// Bill-ledger pending only (does not include open event dues).
  Future<double> _ledgerPending() async {
    final controller = CustomerOfflineController.instance;
    if (widget.customerId.isNotEmpty) {
      final byServer = await controller.getCustomerByServerId(widget.customerId);
      if (byServer != null) return byServer.currentPendingAmount;
    }
    final localId = int.tryParse(widget.customerLocalId);
    if (localId != null) {
      final byLocal = await controller.getCustomerById(localId);
      if (byLocal != null) return byLocal.currentPendingAmount;
    }
    // widget.currentPendingAmount may already include event dues — do not
    // use it as a bill-only fallback (avoids double-counting below).
    return 0.0;
  }

  List<BillEntity> _filterBillsByDate(List<BillEntity> bills) {
    final now = DateTime.now();
    switch (_selectedFilter) {
      case TransactionDateFilter.thisMonth:
        return bills
            .where(
              (b) =>
                  b.billDate.year == now.year && b.billDate.month == now.month,
            )
            .toList();
      case TransactionDateFilter.thisYear:
        return bills.where((b) => b.billDate.year == now.year).toList();
      case TransactionDateFilter.lastYear:
        return bills.where((b) => b.billDate.year == now.year - 1).toList();
      case TransactionDateFilter.custom:
        if (_customStartDate == null || _customEndDate == null) return bills;
        final start = DateTime(
          _customStartDate!.year,
          _customStartDate!.month,
          _customStartDate!.day,
        );
        final end = DateTime(
          _customEndDate!.year,
          _customEndDate!.month,
          _customEndDate!.day,
          23,
          59,
          59,
        );
        return bills
            .where(
              (b) =>
                  !b.billDate.isBefore(start) && !b.billDate.isAfter(end),
            )
            .toList();
      case TransactionDateFilter.all:
        return bills;
    }
  }

  Future<void> _openBillView(BillEntity entity) async {
    final bill = Bill.fromBillEntity(entity);
    final changed = await showBillDetailsView(context, bill);
    if (changed && mounted) {
      _loadTransactions(silent: true);
    }
  }
  // Bills of this customer, keyed by every id a ledger entry may reference
  Map<String, BillEntity> _billsByRef = {};
  List<CustomerTransactionEntity> _duplicateEntries = [];

  bool get _canReceivePayment => !_isLoading && _currentPending > 0;

  Future<void> _loadTransactions({bool silent = false}) async {
    if (!silent) setState(() => _isLoading = true);

    try {
      final controller = CustomerTransactionOfflineController.instance;
      List<CustomerTransactionEntity> transactions;

      // Try both IDs
      final customerId = widget.customerId.isNotEmpty
          ? widget.customerId
          : widget.customerLocalId;

      switch (_selectedFilter) {
        case TransactionDateFilter.thisMonth:
          transactions = await controller.getThisMonthTransactions(customerId);
          // Also try with local ID
          if (transactions.isEmpty &&
              widget.customerLocalId != widget.customerId) {
            transactions = await controller.getThisMonthTransactions(
              widget.customerLocalId,
            );
          }
          break;
        case TransactionDateFilter.thisYear:
          transactions = await controller.getThisYearTransactions(customerId);
          if (transactions.isEmpty &&
              widget.customerLocalId != widget.customerId) {
            transactions = await controller.getThisYearTransactions(
              widget.customerLocalId,
            );
          }
          break;
        case TransactionDateFilter.lastYear:
          transactions = await controller.getLastYearTransactions(customerId);
          if (transactions.isEmpty &&
              widget.customerLocalId != widget.customerId) {
            transactions = await controller.getLastYearTransactions(
              widget.customerLocalId,
            );
          }
          break;
        case TransactionDateFilter.custom:
          if (_customStartDate != null && _customEndDate != null) {
            transactions = await controller.getTransactionsByDateRange(
              customerId: customerId,
              startDate: _customStartDate!,
              endDate: _customEndDate!,
            );
            if (transactions.isEmpty &&
                widget.customerLocalId != widget.customerId) {
              transactions = await controller.getTransactionsByDateRange(
                customerId: widget.customerLocalId,
                startDate: _customStartDate!,
                endDate: _customEndDate!,
              );
            }
          } else {
            transactions = [];
          }
          break;
        case TransactionDateFilter.all:
          transactions = await controller.getTransactionsByCustomerId(
            customerId,
          );
          if (transactions.isEmpty &&
              widget.customerLocalId != widget.customerId) {
            transactions = await controller.getTransactionsByCustomerId(
              widget.customerLocalId,
            );
          }
      }

      // Load this customer's bills for the per-bill total/received/pending
      final billsByRef = <String, BillEntity>{};
      try {
        final billIds = <String>{
          widget.customerId,
          widget.customerLocalId,
          if (int.tryParse(widget.customerLocalId) != null)
            'local_${widget.customerLocalId}',
        }..removeWhere((id) => id.isEmpty);
        final customerBills = await BillOfflineController.instance
            .getBillsByCustomerIds(billIds);
        final links = BillLedgerLinks(
          bills: customerBills,
          rows: _selectedFilter == TransactionDateFilter.all
              ? transactions
              : await controller.getTransactionsByCustomerId(customerId),
        );
        for (final tx in transactions) {
          final bill = links.billFor(tx.referenceId);
          if (bill != null) billsByRef[tx.referenceId!] = bill;
        }
      } catch (e) {
        debugPrint('[CustomerTransactions] Failed to load bills: $e');
      }

      // Load event orders for this customer
      debugPrint(
        '[CustomerTransactions] Loading events for customerId: $customerId, localId: ${widget.customerLocalId}',
      );
      final eventOrders = await EventOrderOfflineController.instance
          .getEventOrdersByCustomerIds({
            customerId,
            widget.customerLocalId,
          });
      debugPrint(
        '[CustomerTransactions] Events found: ${eventOrders.length}',
      );

      // Load bills for this customer (billed items history)
      var bills = await BillOfflineController.instance.getBillsByCustomerIds({
        customerId,
        widget.customerLocalId,
      });
      bills = _filterBillsByDate(bills);
      debugPrint(
        '[CustomerTransactions] Bills found: ${bills.length}',
      );

      // Debug: show all event orders customer IDs for troubleshooting
      if (eventOrders.isEmpty) {
        final allOrders = await EventOrderOfflineController.instance
            .getAllEventOrders();
        debugPrint(
          '[CustomerTransactions] Total event orders in DB: ${allOrders.length}',
        );
        for (final o in allOrders) {
          debugPrint(
            '[CustomerTransactions] Order customerId: "${o.customerId}" vs looking for: "$customerId" or "${widget.customerLocalId}"',
          );
        }
      }

      // Calculate stats
      double totalReceived = 0;
      for (final t in transactions) {
        if (t.transactionType == TransactionType.payment &&
            !BillReplacement.isCreditRow(t.description)) {
          totalReceived += t.amount;
        }
      }

      // Build combined list
      final combined = <_CombinedItem>[];

      // Add payment / adjustment / return ledger rows.
      // Skip billCreated rows — bills are shown as dedicated billed-item cards.
      for (final tx in transactions) {
        if (tx.transactionType == TransactionType.billCreated) continue;
        combined.add(
          _CombinedItem(
            type: _CombinedItemType.transaction,
            date: tx.createdAt,
            transaction: tx,
          ),
        );
      }

      // Add customer bills (tap opens bill view with line items)
      for (final bill in bills) {
        combined.add(
          _CombinedItem(
            type: _CombinedItemType.bill,
            date: bill.billDate,
            bill: bill,
          ),
        );
      }

      // Add event orders
      for (final order in eventOrders) {
        combined.add(
          _CombinedItem(
            type: _CombinedItemType.eventOrder,
            date: order.createdAt,
            eventOrder: order,
          ),
        );
      }

      // Sort by date descending (newest first)
      combined.sort((a, b) => b.date.compareTo(a.date));

      // The header always shows the live ledger plus open event dues. A date filter only changes which rows are listed.
      final ledgerPending = await _ledgerPending();
      final openEventPending = eventOrders
          .where(
            (order) =>
                order.status != OrderStatus.cancelled.index &&
                order.status != OrderStatus.convertedToBill.index,
          )
          .fold<double>(0, (total, order) => total + order.remainingAmount);
      final totalPending = ledgerPending + openEventPending;

      // Compute running balance for each item (bank-statement style) Walk from newest to oldest, undoing each item's effect
      var balance = totalPending;
      if (_selectedFilter != TransactionDateFilter.all &&
          transactions.isNotEmpty) {
        balance = transactions.first.balanceAfter + openEventPending;
      }
      for (int i = 0; i < combined.length; i++) {
        combined[i].runningBalance = balance;
        final item = combined[i];
        if (item.type == _CombinedItemType.transaction &&
            item.transaction != null) {
          final tx = item.transaction!;
          switch (tx.transactionType) {
            case TransactionType.payment:
              // Payment reduced balance, undo → add back
              balance += tx.amount;
              break;
            case TransactionType.billCreated:
              // Bill increased balance, undo → subtract
              balance -= tx.amount;
              break;
            case TransactionType.billReturn:
              // Return reduced balance, undo → add back
              balance += tx.amount;
              break;
            case TransactionType.adjustment:
              // Adjustment: amount could be +/-, undo it
              balance -= tx.amount;
              break;
          }
        } else if (item.type == _CombinedItemType.bill && item.bill != null) {
          // Bill creation increased AR by finalAmount; undo → subtract.
          balance -= item.bill!.finalAmount;
        } else if (item.type == _CombinedItemType.eventOrder &&
            item.eventOrder != null) {
          final order = item.eventOrder!;
          if (order.status != OrderStatus.cancelled.index &&
              order.status != OrderStatus.convertedToBill.index) {
            // Event added remaining to balance, undo → subtract
            balance -= order.remainingAmount;
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _combinedItems = combined;
        _billsByRef = billsByRef;
        _duplicateEntries =
            CustomerTransactionOfflineController.findDuplicateBillingEntries(
              transactions,
            );
        _totalReceived = totalReceived;
        _currentPending = totalPending;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading transactions: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold(context),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: _isLoading
                ? Center(
                    child: CircularProgressIndicator(color: AppColors.accent(context)),
                  )
                : Column(
                    children: [
                      _buildSummaryCards(),
                      if (_canReceivePayment) _buildReceivePaymentButton(),
                      if (_duplicateEntries.isNotEmpty) _buildDuplicateBanner(),
                      _buildFilterChips(),
                      Expanded(child: _buildTransactionsList()),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    final initials = widget.customerName.isNotEmpty
        ? widget.customerName[0].toUpperCase()
        : 'C';
    return Column(
      children: [
        AppTopBar(
          title: 'History',
          subtitle: widget.customerName,
          actions: [
            AppTopBar.action(
              icon: Icons.refresh_rounded,
              onTap: _syncAndLoadTransactions,
            ),
          ],
        ),
        Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          decoration: BoxDecoration(
            color: AppColors.appBar(context),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppTheme.white.withValues(alpha: 0.15),
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          AppTheme.white.withValues(alpha: 0.25),
                          AppTheme.white.withValues(alpha: 0.1),
                        ],
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        initials,
                        style: const AppTextStyle(
                          color: AppTheme.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'Poppins',
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.customerName,
                          style: const AppTextStyle(
                            color: AppTheme.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'Poppins',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Icon(
                              Icons.phone_rounded,
                              size: 12,
                              color: AppTheme.white.withValues(alpha: 0.7),
                            ),
                            SizedBox(width: 4),
                            Text(
                              widget.customerContact,
                              style: AppTextStyle(
                                color: AppTheme.white.withValues(alpha: 0.78),
                                fontSize: 12,
                                fontFamily: 'Poppins',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryCards() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: _SummaryCard(
              icon: Icons.arrow_downward_rounded,
              label: 'Received',
              value: '₹${_formatAmount(_totalReceived)}',
              color: AppTheme.green,
              iconBackground: AppTheme.green.withValues(alpha: 0.1),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _SummaryCard(
              icon: Icons.schedule_rounded,
              label: 'Pending',
              value: '₹${_formatAmount(_currentPending)}',
              color: _currentPending > 0 ? AppTheme.red : AppTheme.green,
              iconBackground: (_currentPending > 0 ? AppTheme.red : AppTheme.green)
                  .withValues(alpha: 0.1),
            ),
          ),
        ],
      ),
    );
  }

  String _formatAmount(double amount) {
    if (amount == amount.roundToDouble()) {
      return _wholeRupees.format(amount.round());
    }
    return _exactRupees.format(amount);
  }

  Widget _buildFilterChips() {
    return AppHorizontalChipStrip(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          _FilterChip(
            label: 'All',
            isSelected: _selectedFilter == TransactionDateFilter.all,
            onTap: () {
              setState(() => _selectedFilter = TransactionDateFilter.all);
              _loadTransactions();
            },
          ),
          const SizedBox(width: 8),
          _FilterChip(
            label: 'This Month',
            isSelected: _selectedFilter == TransactionDateFilter.thisMonth,
            onTap: () {
              setState(() => _selectedFilter = TransactionDateFilter.thisMonth);
              _loadTransactions();
            },
          ),
          const SizedBox(width: 8),
          _FilterChip(
            label: 'This Year',
            isSelected: _selectedFilter == TransactionDateFilter.thisYear,
            onTap: () {
              setState(() => _selectedFilter = TransactionDateFilter.thisYear);
              _loadTransactions();
            },
          ),
          const SizedBox(width: 8),
          _FilterChip(
            label: 'Last Year',
            isSelected: _selectedFilter == TransactionDateFilter.lastYear,
            onTap: () {
              setState(() => _selectedFilter = TransactionDateFilter.lastYear);
              _loadTransactions();
            },
          ),
          const SizedBox(width: 8),
          _FilterChip(
            label: 'Custom',
            isSelected: _selectedFilter == TransactionDateFilter.custom,
            onTap: _showCustomDatePicker,
          ),
        ],
      ),
    );
  }

  Future<void> _showCustomDatePicker() async {
    final picked = await showAppRangeCalendar(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: _customStartDate != null && _customEndDate != null
          ? DateTimeRange(start: _customStartDate!, end: _customEndDate!)
          : null,
    );

    if (picked != null) {
      setState(() {
        _customStartDate = DateTime(
          picked.start.year,
          picked.start.month,
          picked.start.day,
        );
        // Include the full end day (calendar returns midnight).
        _customEndDate = DateTime(
          picked.end.year,
          picked.end.month,
          picked.end.day,
          23,
          59,
          59,
        );
        _selectedFilter = TransactionDateFilter.custom;
      });
      _loadTransactions();
    }
  }

  Widget _buildDuplicateBanner() {
    final count = _duplicateEntries.length;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: AppTheme.orange.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.orange.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: AppTheme.orange, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '$count duplicate ledger ${count == 1 ? 'entry' : 'entries'} '
              'from earlier bills may be inflating the pending amount.',
              style: AppTextStyle(
                fontSize: 12,
                color: AppColors.accent(context),
                fontFamily: 'Poppins',
              ),
            ),
          ),
          TextButton(
            onPressed: _removeDuplicateEntries,
            child: const Text('Fix'),
          ),
        ],
      ),
    );
  }

  Future<void> _removeDuplicateEntries() async {
    final entries = List<CustomerTransactionEntity>.from(_duplicateEntries);
    if (entries.isEmpty) return;
    await CustomerTransactionOfflineController.instance.removeTransactions(
      entries,
    );
    unawaited(CustomerTransactionSyncService.instance.syncNow());
    unawaited(CustomerSyncService.instance.syncNow());
    await _loadTransactions(silent: true);
    if (mounted) {
      GlassyToast.show(
        context,
        '${entries.length} duplicate ${entries.length == 1 ? 'entry' : 'entries'} removed',
      );
    }
  }

  Widget _buildTransactionsList() {
    if (_combinedItems.isEmpty) {
      return PullToRefresh(
        onRefresh: _syncAndLoadTransactions,
        child: PullToRefresh.scrollableEmpty(child: _buildEmptyState()),
      );
    }

    return PullToRefresh(
      onRefresh: _syncAndLoadTransactions,
      child: ListView.builder(
        physics: AppScrollPhysics.alwaysScrollable(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        itemCount: _combinedItems.length,
        itemBuilder: (context, index) {
          final item = _combinedItems[index];
          if (item.type == _CombinedItemType.transaction &&
              item.transaction != null) {
            return _TransactionCard(
              transaction: item.transaction!,
              runningBalance: item.runningBalance,
              onDelete: () => _deleteTransaction(item.transaction!),
              onTap: () => _openBillFromTransaction(item.transaction!),
              bill: item.transaction!.referenceId == null
                  ? null
                  : _billsByRef[item.transaction!.referenceId!],
            );
          } else if (item.type == _CombinedItemType.bill &&
              item.bill != null) {
            return _BillHistoryCard(
              bill: item.bill!,
              runningBalance: item.runningBalance,
              onTap: () => _openBillView(item.bill!),
            );
          } else if (item.type == _CombinedItemType.eventOrder &&
              item.eventOrder != null) {
            return _EventOrderCard(
              eventOrder: item.eventOrder!,
              runningBalance: item.runningBalance,
            );
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.accentSoft(context, 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.receipt_long_rounded,
                size: 40,
                color: AppColors.accentSoft(context, 0.5),
              ),
            ),
            SizedBox(height: 20),
            Text(
              'No History Yet',
              style: AppTextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.accent(context),
                fontFamily: 'Poppins',
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Bills, payments, and orders for this customer will appear here',
              style: AppTextStyle(
                fontSize: 14,
                color: AppColors.mutedText(context),
                fontFamily: 'Poppins',
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReceivePaymentButton() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: SizedBox(
        width: double.infinity,
        height: 48,
        child: FilledButton.icon(
          onPressed: _showReceivePaymentSheet,
          icon: const Icon(Icons.payments_rounded, size: 20),
          label: const Text(
            'Receive Payment',
            style: AppTextStyle(
              fontWeight: FontWeight.w600,
              fontFamily: 'Poppins',
            ),
          ),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.action(context),
            foregroundColor: AppTheme.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showReceivePaymentSheet() async {
    if (!_canReceivePayment) {
      if (mounted) {
        GlassyToast.show(context, 'No pending amount to collect', kind: GlassyToastKind.warning);
      }
      return;
    }

    // Pending = invoice (ledger) balance + open event dues. A payment settles
    // the invoice balance first (ledger row), then open events oldest first by
    // raising their advance (no ledger row: the event due is already inside
    // pending, a row would reduce it twice).
    final ledgerPending = await _ledgerPending();
    final openEvents = await _openEventDues();
    if (!mounted) return;
    final eventDues = [
      for (final order in openEvents)
        EventDueEntry(key: '${order.id}', remaining: order.remainingAmount),
    ];
    final maxAmount = ReceivePaymentSplit.maxCollectable(
      ledgerPending: ledgerPending,
      eventDues: eventDues,
    );
    if (maxAmount <= 0.009) {
      GlassyToast.show(context, 'No pending amount to collect', kind: GlassyToastKind.warning);
      return;
    }
    final ledgerCap = ledgerPending > 0.009 ? ledgerPending : 0.0;

    final result = await showAppBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.transparent,
      builder: (context) => _ReceivePaymentSheet(
        customerName: widget.customerName,
        pendingAmount: maxAmount,
        invoicePending: ledgerCap,
      ),
    );

    if (result != null && mounted) {
      final amount = result['amount'] as double;
      final description = result['description'] as String?;
      final paymentMethod = result['paymentMethod'] as String?;

      // Never collect more than the customer owes.
      if (amount <= 0 || amount > maxAmount + 0.009) {
        GlassyToast.show(
          context,
          amount > maxAmount
              ? 'Amount cannot exceed pending ₹${maxAmount.toStringAsFixed(2)}'
              : 'Please enter a valid amount',
          kind: GlassyToastKind.warning,
        );
        return;
      }

      final plan = ReceivePaymentSplit.plan(
        amount: amount,
        ledgerPending: ledgerPending,
        eventDues: eventDues,
      );

      final customerId = widget.customerId.isNotEmpty
          ? widget.customerId
          : widget.customerLocalId;
      final txCtrl = CustomerTransactionOfflineController.instance;

      // Save offline first — pending updates locally immediately.
      // allocateToBills may create multiple per-bill rows; do NOT dual-write one
      // full Firebase RECEIVED (that collapses AR on sync/import). Sync pushes rows.
      if (plan.ledgerAmount > 0.009) {
        await txCtrl.addPaymentTransaction(
          customerId: customerId,
          customerName: widget.customerName,
          amount: plan.ledgerAmount,
          description: description,
          paymentMethod: paymentMethod,
          allocateToBills: true,
        );
      }

      // Remainder settles open events (oldest first) on the order itself.
      if (plan.eventAllocations.isNotEmpty) {
        await _settleEvents(
          plan.eventAllocations,
          openEvents,
          paymentMethod: paymentMethod,
          description: description,
        );
      }

      // Refresh UI right away (do not wait for cloud).
      _loadTransactions();
      if (mounted) {
        GlassyToast.show(
          context,
          'Payment of ${MoneyFormat.rupee(amount)} recorded',
        );
      }

      // Push ledger rows + updated bill paid/pending. Never also write the
      // payment to Firestore directly (double-counts the balance).
      unawaited(CustomerTransactionSyncService.instance.syncNow());
      unawaited(CustomerSyncService.instance.syncNow());
      unawaited(BillSyncService.instance.syncNow());
      if (plan.eventAllocations.isNotEmpty) {
        unawaited(EventOrderSyncService.instance.syncNow());
      }
    }
  }

  // Open events / orders of this customer that still have money to collect,
  // oldest booking first.
  Future<List<EventOrderEntity>> _openEventDues() async {
    final customerId = widget.customerId.isNotEmpty
        ? widget.customerId
        : widget.customerLocalId;
    final orders = await EventOrderOfflineController.instance
        .getEventOrdersByCustomerIds({customerId, widget.customerLocalId});
    final open = orders
        .where((o) => EventOrderMath.countsInBooksIndex(o.status))
        .where((o) => o.remainingAmount > 0.009)
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return open;
  }

  // Raises the advance of each order by its share (its due drops by the same
  // amount) and notes the receipt on the order. Never touches the ledger.
  Future<void> _settleEvents(
    List<EventAllocation> allocations,
    List<EventOrderEntity> openEvents, {
    String? paymentMethod,
    String? description,
  }) async {
    final byKey = {for (final o in openEvents) '${o.id}': o};
    final controller = EventOrderOfflineController.instance;
    final stamp = DateFormat('dd MMM yyyy').format(DateTime.now());
    for (final allocation in allocations) {
      final order = byKey[allocation.key];
      if (order == null) continue;
      final line =
          'Payment ${MoneyFormat.rupee(allocation.amount)} received on $stamp'
          '${paymentMethod == null ? '' : ' via $paymentMethod'}'
          '${(description == null || description.trim().isEmpty) ? '' : ' - ${description.trim()}'}';
      final existingNotes = (order.notes ?? '').trim();
      await controller.updateEventOrder(
        id: order.id,
        advanceAmount: order.advanceAmount + allocation.amount,
        notes: existingNotes.isEmpty ? line : '$existingNotes\n$line',
      );
    }
    DashboardRefreshService.instance.notifyDataChanged(
      DataChangeType.eventOrder,
    );
  }

  Future<void> _openBillFromTransaction(
    CustomerTransactionEntity transaction,
  ) async {
    final ref = transaction.referenceId;
    if (ref == null || ref.isEmpty) return;
    if (transaction.transactionType != TransactionType.billCreated &&
        transaction.transactionType != TransactionType.billReturn &&
        transaction.referenceType != 'bill') {
      return;
    }

    final keys = <String>{ref};
    if (ref.startsWith('local_')) {
      keys.add(ref.substring(6));
    } else {
      keys.add('local_$ref');
    }
    final localId = int.tryParse(
      ref.startsWith('local_') ? ref.substring(6) : ref,
    );

    final all = await BillOfflineController.instance.getBillsByCustomerIds({
      widget.customerId,
      widget.customerLocalId,
    });
    BillEntity? match;
    for (final bill in all) {
      final serverId = bill.serverId;
      if (serverId != null && keys.contains(serverId)) {
        match = bill;
        break;
      }
      if (keys.contains('local_${bill.id}') ||
          keys.contains('${bill.id}') ||
          (localId != null && bill.id == localId)) {
        match = bill;
        break;
      }
    }
    if (match == null || !mounted) return;
    await _openBillView(match);
  }

  Future<void> _deleteTransaction(CustomerTransactionEntity transaction) async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Transaction?'),
        content: const Text('This will reverse the effect on pending amount.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: AppTheme.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await CustomerTransactionOfflineController.instance.deleteTransaction(
        transaction.id,
      );
      _loadTransactions();
    }
  }
}

// Summary Card Widget
class _SummaryCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final Color iconBackground;

  const _SummaryCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.iconBackground,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: iconBackground,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: AppTextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: color,
                    fontFamily: 'Poppins',
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: AppTextStyle(
                    fontSize: 12,
                    color: AppColors.mutedText(context),
                    fontFamily: 'Poppins',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Filter Chip Widget
class _FilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.selectedFill(context)
              : AppColors.card(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? AppColors.selectedFill(context)
                : AppColors.border(context),
            width: 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppTheme.black.withValues(
                      alpha: AppColors.isDark(context) ? 0.35 : 0.15,
                    ),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: AppTextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: isSelected
                ? AppColors.selectedOnFill(context)
                : AppColors.secondaryText(context),
            fontFamily: 'Poppins',
          ),
        ),
      ),
    );
  }
}

// Transaction Card Widget
class _TransactionCard extends StatelessWidget {
  final CustomerTransactionEntity transaction;
  final double runningBalance;
  final VoidCallback onDelete;
  final VoidCallback? onTap;
  // The bill this entry belongs to (bill entries only); drives the
  // total / received / pending strip.
  final BillEntity? bill;

  const _TransactionCard({
    required this.transaction,
    required this.runningBalance,
    required this.onDelete,
    this.onTap,
    this.bill,
  });

  @override
  Widget build(BuildContext context) {
    final dateFormat = _rowDateFormat;
    final isCredit = transaction.transactionType == TransactionType.payment ||
        transaction.transactionType == TransactionType.billReturn ||
        (transaction.transactionType == TransactionType.adjustment &&
            transaction.amount < 0);

    IconData icon;
    Color color;
    String typeLabel;

    switch (transaction.transactionType) {
      case TransactionType.payment:
        icon = Icons.arrow_downward_rounded;
        color = AppTheme.green;
        typeLabel = 'Payment Received';
        break;
      case TransactionType.billCreated:
        icon = Icons.receipt_rounded;
        color = AppTheme.orange;
        typeLabel = 'Bill Created';
        break;
      case TransactionType.billReturn:
        icon = Icons.undo_rounded;
        color = AppTheme.green;
        typeLabel = 'Bill Return';
        break;
      case TransactionType.adjustment:
        icon = Icons.tune_rounded;
        color = AppTheme.purple;
        typeLabel = 'Adjustment';
        break;
    }

    return Dismissible(
      key: Key(transaction.id.toString()),
      direction: DismissDirection.endToStart,
      confirmDismiss: (direction) async {
        onDelete();
        return false;
      },
      background: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: AppTheme.error,
          borderRadius: BorderRadius.circular(16),
        ),
        alignment: Alignment.centerRight,
        padding: EdgeInsets.only(right: 20),
        child: Icon(Icons.delete_rounded, color: AppTheme.white),
      ),
      child: Material(
        color: AppTheme.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
        margin: EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: AppColors.card(context),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: AppTheme.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Icon
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 14),
              // Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            typeLabel,
                            style: AppTextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.accent(context),
                              fontFamily: 'Poppins',
                            ),
                          ),
                        ),
                        Text(
                          '${isCredit ? '-' : '+'}${MoneyFormat.rupee(transaction.amount.abs())}',
                          style: AppTextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: isCredit ? AppTheme.green : AppTheme.orange,
                            fontFamily: 'Poppins',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    // Payment method or description
                    if (transaction.paymentMethod != null ||
                        transaction.description != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            if (transaction.paymentMethod != null) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  transaction.paymentMethod!,
                                  style: AppTextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: color,
                                    fontFamily: 'Poppins',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            if (transaction.description != null)
                              Expanded(
                                child: Text(
                                  EventOrderCancelMath.refundLabel(
                                    transaction.description!,
                                  ),
                                  style: AppTextStyle(
                                    fontSize: 12,
                                    color: AppColors.mutedText(context),
                                    fontFamily: 'Poppins',
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                        ),
                      ),
                    // Date and balance
                    Row(
                      children: [
                        Icon(
                          Icons.access_time_rounded,
                          size: 12,
                          color: AppColors.mutedText(context),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          dateFormat.format(transaction.transactionDate),
                          style: AppTextStyle(
                            fontSize: 11,
                            color: AppColors.mutedText(context),
                            fontFamily: 'Poppins',
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'Bal: ₹${_wholeRupees.format(runningBalance.round())}',
                          style: AppTextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: runningBalance > 0
                                ? AppTheme.error
                                : AppTheme.green400,
                            fontFamily: 'Poppins',
                          ),
                        ),
                      ],
                    ),
                    if (bill != null &&
                        transaction.transactionType ==
                            TransactionType.billCreated) ...[
                      const SizedBox(height: 10),
                      _BillAmountsStrip(bill: bill!),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
          ),
        ),
      ),
    );
  }
}

// Bill history card — shows billed items; tap opens bill view
class _BillHistoryCard extends StatelessWidget {
  final BillEntity bill;
  final double runningBalance;
  final VoidCallback onTap;

  const _BillHistoryCard({
    required this.bill,
    required this.runningBalance,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dateFormat = _rowDateFormat;
    final isPaid = bill.paymentStatus == BillPaymentStatus.paid;
    final isPartial = bill.paymentStatus == BillPaymentStatus.partiallyPaid;
    final statusColor = isPaid
        ? AppTheme.green
        : isPartial
            ? AppTheme.orange
            : AppTheme.red;
    final statusText = isPaid
        ? 'Paid'
        : isPartial
            ? 'Partial'
            : 'Pending';

    final itemPreview = bill.items
        .take(3)
        .map((i) {
          final qty = i.quantity == i.quantity.roundToDouble()
              ? i.quantity.toInt().toString()
              : i.quantity.toStringAsFixed(2);
          return '${i.productName ?? 'Item'} × $qty';
        })
        .join(' · ');
    final extraCount = bill.items.length > 3 ? bill.items.length - 3 : 0;

    return Material(
      color: AppTheme.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.card(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.accentSoft(context, 0.35),
            ),
            boxShadow: [
              BoxShadow(
                color: AppTheme.black.withValues(alpha: 0.03),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.accentSoft(context, 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.receipt_long_rounded,
                      color: AppColors.accent(context),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bill #${bill.serverId ?? bill.id}',
                          style: AppTextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryText(context),
                            fontFamily: 'Poppins',
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          dateFormat.format(bill.billDate),
                          style: AppTextStyle(
                            fontSize: 11,
                            color: AppColors.mutedText(context),
                            fontFamily: 'Poppins',
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '₹${_exactRupees.format(bill.finalAmount)}',
                        style: AppTextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.accent(context),
                          fontFamily: 'Poppins',
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          statusText,
                          style: AppTextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: statusColor,
                            fontFamily: 'Poppins',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (bill.items.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.chipFill(context),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${bill.items.length} billed item${bill.items.length == 1 ? '' : 's'}',
                        style: AppTextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.secondaryText(context),
                          fontFamily: 'Poppins',
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        extraCount > 0
                            ? '$itemPreview · +$extraCount more'
                            : itemPreview,
                        style: AppTextStyle(
                          fontSize: 12,
                          color: AppColors.primaryText(context),
                          fontFamily: 'Poppins',
                          height: 1.35,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Text(
                    'Tap to view bill',
                    style: AppTextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.accent(context),
                      fontFamily: 'Poppins',
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: AppColors.accent(context),
                  ),
                  const Spacer(),
                  Text(
                    'Bal: ₹${_wholeRupees.format(runningBalance.round())}',
                    style: AppTextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: runningBalance > 0
                          ? AppTheme.error
                          : AppTheme.green400,
                      fontFamily: 'Poppins',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Total / received / pending for one bill
class _BillAmountsStrip extends StatelessWidget {
  final BillEntity bill;

  const _BillAmountsStrip({required this.bill});

  @override
  Widget build(BuildContext context) {
    final fmt = _wholeRupees;
    final total = bill.finalAmount;
    final received = bill.paidAmount;
    final pending = bill.pendingAmount < 0 ? 0.0 : bill.pendingAmount;

    Widget cell(String label, double value, Color color) {
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: AppTextStyle(
                fontSize: 10,
                color: AppColors.mutedText(context),
                fontFamily: 'Poppins',
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '₹${fmt.format(value.round())}',
              style: AppTextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: color,
                fontFamily: 'Poppins',
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.scaffold(context),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: Row(
        children: [
          cell('Bill Total', total, AppColors.accent(context)),
          cell('Received', received, AppTheme.green),
          cell(
            'Pending',
            pending,
            pending > 0.009 ? AppTheme.error : AppTheme.green,
          ),
        ],
      ),
    );
  }
}

// Receive Payment Bottom Sheet
class _ReceivePaymentSheet extends StatefulWidget {
  final String customerName;

  /// Most that can be collected: invoice balance + open event dues.
  final double pendingAmount;

  /// Invoice (ledger) part of [pendingAmount]; the rest is open event dues.
  /// Null keeps the single "Pending" line.
  final double? invoicePending;

  const _ReceivePaymentSheet({
    required this.customerName,
    required this.pendingAmount,
    this.invoicePending,
  });

  @override
  State<_ReceivePaymentSheet> createState() => _ReceivePaymentSheetState();
}

class _ReceivePaymentSheetState extends State<_ReceivePaymentSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();
  String _selectedPaymentMethod = 'Cash';
  bool _amountExceeded = false;

  final _paymentMethods = [
    'Cash',
    'UPI',
    'Bank Transfer',
    'Card',
    'Cheque',
    'Other',
  ];

  void _onAmountChanged(String value) {
    final result = PaymentAmountInput.liveClamp(
      rawText: value,
      maxAmount: widget.pendingAmount,
    );
    if (result.exceeded && result.cappedDisplayText != null) {
      _amountController.value = TextEditingValue(
        text: result.cappedDisplayText!,
        selection: TextSelection.collapsed(
          offset: result.cappedDisplayText!.length,
        ),
      );
    }
    setState(() => _amountExceeded = result.exceeded);
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GlassSheetHandle(),
              SizedBox(height: 12),
              // Title
              Text(
                'Receive Payment',
                style: AppTextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.accent(context),
                  fontFamily: 'Poppins',
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'From ${widget.customerName}',
                style: AppTextStyle(
                  fontSize: 14,
                  color: AppColors.mutedText(context),
                  fontFamily: 'Poppins',
                ),
              ),
              const SizedBox(height: 8),
              // Pending amount info
              if (widget.pendingAmount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.red.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 16,
                        color: AppTheme.error,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _pendingLine(),
                        style: AppTextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.red700,
                          fontFamily: 'Poppins',
                        ),
                      ),
                    ],
                  ),
                ),
              SizedBox(height: 20),
              // Amount field
              TextFormField(
                controller: _amountController,
                // Live-clamp to pending; muted hint when user typed over max.
                autovalidateMode: AutovalidateMode.onUserInteraction,
                keyboardType: TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: AppTextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppColors.accent(context),
                  fontFamily: 'Poppins',
                ),
                decoration: InputDecoration(
                  labelText: 'Amount',
                  prefixText: '₹ ',
                  prefixStyle: AppTextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: AppColors.accent(context),
                    fontFamily: 'Poppins',
                  ),
                  labelStyle: AppTextStyle(
                    color: AppColors.mutedText(context),
                    fontFamily: 'Poppins',
                  ),
                  helperText: _amountExceeded
                      ? 'Cannot exceed pending ${MoneyFormat.rupee(widget.pendingAmount)}'
                      : null,
                  helperStyle: AppTextStyle(
                    color: AppColors.mutedText(context),
                    fontFamily: 'Poppins',
                    fontSize: 12,
                  ),
                  filled: true,
                  fillColor: AppColors.scaffold(context),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: AppColors.accent(context),
                      width: 2,
                    ),
                  ),
                ),
                onChanged: _onAmountChanged,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter amount';
                  }
                  final amount = PaymentAmountInput.tryParse(value);
                  if (amount == null || amount <= 0) {
                    return 'Please enter a valid amount';
                  }
                  if (PaymentAmountInput.exceeds(
                    requested: amount,
                    maxAmount: widget.pendingAmount,
                  )) {
                    return 'Cannot exceed pending ${MoneyFormat.rupee(widget.pendingAmount)}';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              // Payment method selection
              Text(
                'Payment Method',
                style: AppTextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.secondaryText(context),
                  fontFamily: 'Poppins',
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _paymentMethods.map((method) {
                  final isSelected = _selectedPaymentMethod == method;
                  return GestureDetector(
                    onTap: () =>
                        setState(() => _selectedPaymentMethod = method),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.action(context)
                            : AppColors.chipFill(context),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.action(context)
                              : AppColors.border(context),
                        ),
                      ),
                      child: Text(
                        method,
                        style: AppTextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isSelected ? AppTheme.white : AppTheme.grey700,
                          fontFamily: 'Poppins',
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              SizedBox(height: 16),
              // Description field
              TextFormField(
                controller: _descriptionController,
                textCapitalization: TextCapitalization.sentences,
                inputFormatters: AppTextCase.formatters(
                  TextCapitalization.sentences,
                ),
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Notes (Optional)',
                  labelStyle: AppTextStyle(
                    color: AppColors.mutedText(context),
                    fontFamily: 'Poppins',
                  ),
                  filled: true,
                  fillColor: AppColors.scaffold(context),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              // Save button
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: _savePayment,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.action(context),
                    foregroundColor: AppTheme.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Record Payment',
                    style: AppTextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Poppins',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
    );
  }

  String _pendingLine() {
    final total = 'Pending: ${MoneyFormat.rupee(widget.pendingAmount)}';
    final invoice = widget.invoicePending;
    if (invoice == null) return total;
    final events = widget.pendingAmount - invoice;
    if (events <= 0.009 || invoice <= 0.009) {
      return events > 0.009 ? '$total (orders)' : total;
    }
    return '$total (invoices ${MoneyFormat.rupee(invoice)} + orders ${MoneyFormat.rupee(events)})';
  }

  void _savePayment() {
    if (_formKey.currentState!.validate()) {
      final raw = PaymentAmountInput.tryParse(_amountController.text) ?? 0;
      final amount = PaymentAmountInput.clampPaymentAmount(
        requested: raw,
        maxAmount: widget.pendingAmount,
      );
      if (amount <= 0) return;
      Navigator.pop(context, {
        'amount': amount,
        'description': _descriptionController.text.isEmpty
            ? null
            : _descriptionController.text,
        'paymentMethod': _selectedPaymentMethod,
      });
    }
  }
}

// Event order card widget for transaction list
class _EventOrderCard extends StatelessWidget {
  final EventOrderEntity eventOrder;
  final double runningBalance;

  const _EventOrderCard({
    required this.eventOrder,
    required this.runningBalance,
  });

  @override
  Widget build(BuildContext context) {
    final dateFormat = _rowDateFormat;
    final statusColor = _getStatusColor(OrderStatus.values[eventOrder.status]);
    final statusName = OrderStatus.values[eventOrder.status].name;

    return Container(
      margin: EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft(context, 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.shopping_bag,
                    color: AppColors.accent(context),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.blue.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Order',
                              style: AppTextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.blue,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              statusName[0].toUpperCase() +
                                  statusName.substring(1),
                              style: AppTextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: statusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 4),
                      Text(
                        eventOrder.orderName,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.accent(context),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.scaffold(context),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildAmountItem(
                    'Total',
                    eventOrder.totalAmount,
                    AppTheme.blue,
                  ),
                  _buildAmountItem(
                    'Advance',
                    eventOrder.advanceAmount,
                    AppTheme.green,
                  ),
                  _buildAmountItem(
                    'Due',
                    eventOrder.remainingAmount,
                    AppTheme.orange,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.calendar_today_rounded,
                  size: 14,
                  color: AppColors.mutedText(context),
                ),
                const SizedBox(width: 6),
                Text(
                  dateFormat.format(eventOrder.eventDate),
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    color: AppColors.mutedText(context),
                  ),
                ),
                const Spacer(),
                Text(
                  'Bal: ₹${_wholeRupees.format(runningBalance.round())}',
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: runningBalance > 0
                        ? AppTheme.error
                        : AppTheme.green400,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAmountItem(String label, double amount, Color color) {
    return Column(
      children: [
        Text(
          label,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 11,
            color: AppTheme.grey,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          MoneyFormat.rupee(amount),
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }

  Color _getStatusColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return AppTheme.orange;
      case OrderStatus.confirmed:
        return AppTheme.blue;
      case OrderStatus.inProgress:
        return AppTheme.purple;
      case OrderStatus.delivered:
        return AppTheme.green;
      case OrderStatus.cancelled:
        return AppTheme.red;
      case OrderStatus.convertedToBill:
        return AppTheme.teal;
    }
  }
}

// Combined item type for unified display
enum _CombinedItemType { transaction, bill, eventOrder }

// Combined item model for unified display
class _CombinedItem {
  final _CombinedItemType type;
  final DateTime date;
  final CustomerTransactionEntity? transaction;
  final BillEntity? bill;
  final EventOrderEntity? eventOrder;
  double runningBalance = 0;

  _CombinedItem({
    required this.type,
    required this.date,
    this.transaction,
    this.bill,
    this.eventOrder,
  });
}
