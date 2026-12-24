import 'dart:async';

import 'package:flutter/material.dart';
import '../../../billing/offline/controllers/bill_offline_controller.dart';
import '../../../billing/offline/entities/bill_entity.dart';
import '../../../customer/offline/controllers/customer_offline_controller.dart';
import '../../../customer/offline/controllers/customer_transaction_offline_controller.dart';
import '../../../event_order/offline/controllers/event_order_offline_controller.dart';
import '../../../event_order/offline/entities/event_order_entity.dart';
import '../../../event_order/domain/entities/event_order.dart';
import 'package:intl/intl.dart';
import 'package:c_billing/common_widgets/app_tab_bar.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/common_widgets/pull_to_refresh.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/dashboard_refresh_service.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/app_scroll_behavior.dart';
import 'package:c_billing/core/utils/money_format.dart';
import 'package:c_billing/features/customer/domain/customer_finance_load_policy.dart';

// Premium Customer Finance/History Page Shows all bills and events/orders for a specific customer
class CustomerFinancePage extends StatefulWidget {
  final String customerId; // Server ID (Firebase document ID)
  final String? customerLocalId; // Local ID
  final String customerName;
  final String customerContact;
  final double currentPendingAmount;

  const CustomerFinancePage({
    super.key,
    required this.customerId,
    this.customerLocalId,
    required this.customerName,
    required this.customerContact,
    required this.currentPendingAmount,
  });

  @override
  State<CustomerFinancePage> createState() => _CustomerFinancePageState();
}

class _CustomerFinancePageState extends State<CustomerFinancePage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  List<BillEntity> _bills = [];
  List<EventOrderEntity> _eventOrders = [];
  bool _isLoading = true;

  // Stats
  double _totalBillAmount = 0;
  double _totalPaidAmount = 0;
  double _totalPendingAmount = 0;
  double _totalEventAmount = 0;
  double _totalAdvanceAmount = 0;
  double _totalEventPending = 0;
  double _shownPending = 0;
  int _totalBillCount = 0;
  int _totalEventCount = 0;
  int _loadSerial = 0;
  final List<StreamSubscription<void>> _refreshSubscriptions = [];

  AppLocalizations get _localizations =>
      AppLocalizations.of(LanguageService.instance.currentLanguage);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() {});
      }
    });
    _loadData();
    final refresh = DashboardRefreshService.instance;
    for (final stream in [
      refresh.onCustomerChanged,
      refresh.onBillChanged,
      refresh.onEventOrderChanged,
    ]) {
      _refreshSubscriptions.add(
        stream.listen((_) {
          if (mounted) _loadData(silent: true);
        }),
      );
    }
  }

  @override
  void dispose() {
    for (final subscription in _refreshSubscriptions) {
      subscription.cancel();
    }
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData({bool silent = false}) async {
    final serial = ++_loadSerial;
    if (!silent && mounted) setState(() => _isLoading = true);

    try {
      debugPrint(
        '[CustomerFinance] Loading data for customerId: ${widget.customerId}, localId: ${widget.customerLocalId}',
      );

      // Union every customer id form (serverId, local_N, numeric) — do not
      // "first non-empty wins" or older local_* bills/events disappear.
      final customerKeys = <String>{
        if (widget.customerId.isNotEmpty) widget.customerId,
        if (widget.customerLocalId != null &&
            widget.customerLocalId!.isNotEmpty)
          widget.customerLocalId!,
      };

      // Heal bill paid/pending from customer ledger on open / explicit refresh
      // only. Silent reloads must not repair: recompute notifies customer
      // listeners, and repairing again freezes the wallet screen.
      final repairKey = widget.customerId.isNotEmpty
          ? widget.customerId
          : (widget.customerLocalId ?? '');
      if (repairKey.isNotEmpty &&
          customerFinanceShouldRepairLedger(silent: silent)) {
        try {
          await CustomerTransactionOfflineController.instance
              .repairAndRecomputePending(repairKey);
        } catch (e) {
          debugPrint('[CustomerFinance] Ledger/bill repair failed: $e');
        }
      }

      final bills = await BillOfflineController.instance
          .getBillsByCustomerIds(customerKeys);
      debugPrint(
        '[CustomerFinance] Bills found for $customerKeys: ${bills.length}',
      );

      final eventOrders = await EventOrderOfflineController.instance
          .getEventOrdersByCustomerIds(customerKeys);
      debugPrint(
        '[CustomerFinance] Events found for $customerKeys: ${eventOrders.length}',
      );

      // Sort events: upcoming first (latest on top), then passed events (latest on top)
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      // Separate upcoming and passed events
      final upcomingEvents = eventOrders
          .where((e) => !e.eventDate.isBefore(today))
          .toList();
      final passedEvents = eventOrders
          .where((e) => e.eventDate.isBefore(today))
          .toList();

      // Sort upcoming events by date descending (latest scheduled first)
      upcomingEvents.sort((a, b) => b.eventDate.compareTo(a.eventDate));
      // Sort passed events by date descending (most recently passed first)
      passedEvents.sort((a, b) => b.eventDate.compareTo(a.eventDate));

      // Combine: upcoming first, then passed
      final sortedEventOrders = [...upcomingEvents, ...passedEvents];

      // Calculate bill stats
      double totalBill = 0;
      double totalPaid = 0;
      double totalPending = 0;

      for (final bill in bills) {
        totalBill += bill.finalAmount;
        totalPaid += bill.paidAmount;
        totalPending += bill.pendingAmount;
      }

      // Calculate event stats
      double totalEvent = 0;
      double totalAdvance = 0;
      double totalEventPending = 0;

      for (final order in sortedEventOrders) {
        totalEvent += order.totalAmount;
        totalAdvance += order.advanceAmount;
        totalEventPending += order.remainingAmount;
      }

      var livePending = widget.currentPendingAmount;
      var foundCustomer = false;
      final customers = CustomerOfflineController.instance;
      if (widget.customerId.isNotEmpty) {
        final byServer = await customers.getCustomerByServerId(
          widget.customerId,
        );
        if (byServer != null) {
          livePending = byServer.currentPendingAmount;
          foundCustomer = true;
        }
      }
      final localId = int.tryParse(widget.customerLocalId ?? '');
      if (!foundCustomer && localId != null) {
        final byLocal = await customers.getCustomerById(localId);
        if (byLocal != null) livePending = byLocal.currentPendingAmount;
      }
      final openEventPending = sortedEventOrders
          .where(
            (order) =>
                order.status != OrderStatus.cancelled.index &&
                order.status != OrderStatus.convertedToBill.index,
          )
          .fold<double>(0, (total, order) => total + order.remainingAmount);

      if (!mounted || serial != _loadSerial) return;
      setState(() {
        _bills = bills;
        _eventOrders = sortedEventOrders;
        _totalBillAmount = totalBill;
        _totalPaidAmount = totalPaid;
        _totalPendingAmount = totalPending;
        _totalEventAmount = totalEvent;
        _totalAdvanceAmount = totalAdvance;
        _totalEventPending = totalEventPending;
        _shownPending = livePending + openEventPending;
        _totalBillCount = bills.length;
        _totalEventCount = eventOrders.length;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading customer finance data: $e');
      if (!mounted || serial != _loadSerial) return;
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold(context),
      body: Column(
        children: [
          // Premium Header
          _buildHeader(),

          // Content Area
          Expanded(
            child: _isLoading
                ? Center(
                    child: CircularProgressIndicator(color: AppColors.accent(context)),
                  )
                : Column(
                    children: [
                      // Stats Cards
                      _buildStatsSection(),

                      // Tab Bar
                      _buildTabBar(),

                      // Tab Content
                      Expanded(
                        child: TabBarView(
                          controller: _tabController,
                          children: [
                            _buildBillsList(),
                            _buildEventOrdersList(),
                          ],
                        ),
                      ),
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
          title: _localizations.financeHistory,
          subtitle: widget.customerName,
          actions: [
            AppTopBar.action(
              icon: Icons.refresh_rounded,
              onTap: _loadData,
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
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppTheme.white.withValues(alpha: 0.15),
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  // Avatar
                  Hero(
                    tag: 'customer_avatar_${widget.customerId}',
                    child: Container(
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
                        border: Border.all(
                          color: AppTheme.white.withValues(alpha: 0.3),
                          width: 2,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          initials,
                          style: const AppTextStyle(
                            color: AppTheme.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Poppins',
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  // Name and Contact
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.customerName,
                          style: const AppTextStyle(
                            color: AppTheme.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'Poppins',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              Icons.phone_rounded,
                              size: 13,
                              color: AppTheme.white.withValues(alpha: 0.7),
                            ),
                            SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                widget.customerContact,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyle(
                                  color: AppTheme.white.withValues(alpha: 0.78),
                                  fontSize: 13,
                                  fontFamily: 'Poppins',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Pending / credit badge. Display only — does not write ledger.
                  if (_shownPending > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.red.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppTheme.red.withValues(alpha: 0.3),
                          width: 1,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            MoneyFormat.rupee(_shownPending),
                            style: const AppTextStyle(
                              color: AppTheme.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              fontFamily: 'Poppins',
                            ),
                          ),
                          Text(
                            _localizations.pending,
                            style: AppTextStyle(
                              color: AppTheme.white.withValues(alpha: 0.7),
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                              fontFamily: 'Poppins',
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (_shownPending < 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.green.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppTheme.green.withValues(alpha: 0.3),
                          width: 1,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            MoneyFormat.rupee(_shownPending.abs()),
                            style: const AppTextStyle(
                              color: AppTheme.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              fontFamily: 'Poppins',
                            ),
                          ),
                          Text(
                            _localizations.customerCredit,
                            style: AppTextStyle(
                              color: AppTheme.white.withValues(alpha: 0.7),
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                              fontFamily: 'Poppins',
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.green.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppTheme.green.withValues(alpha: 0.3),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            color: AppTheme.green300,
                            size: 14,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _localizations.clearBalance,
                            style: AppTextStyle(
                              color: AppTheme.green200,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'Poppins',
                            ),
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

  Widget _buildTabBar() {
    return AppTabBar(
      controller: _tabController,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      tabs: [
          Tab(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.receipt_long_rounded, size: 16),
                const SizedBox(width: 6),
                Text('${_localizations.bills} ($_totalBillCount)'),
              ],
            ),
          ),
          Tab(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.event_rounded, size: 16),
                const SizedBox(width: 6),
                Text('${_localizations.events} ($_totalEventCount)'),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildStatsSection() {
    final isEventTab = _tabController.index == 1;
    return Padding(
      padding: EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: _StatCard(
              icon: isEventTab
                  ? Icons.event_rounded
                  : Icons.receipt_long_rounded,
              label: isEventTab
                  ? _localizations.financeTotalOrders
                  : _localizations.totalBilled,
              value: MoneyFormat.rupee(
                isEventTab ? _totalEventAmount : _totalBillAmount,
              ),
              color: AppColors.accent(context),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _StatCard(
              icon: Icons.check_circle_rounded,
              label: isEventTab
                  ? _localizations.financeAdvance
                  : _localizations.received,
              value: MoneyFormat.rupee(
                isEventTab ? _totalAdvanceAmount : _totalPaidAmount,
              ),
              color: AppTheme.green,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _StatCard(
              icon: Icons.schedule_rounded,
              label: isEventTab
                  ? _localizations.financeRemaining
                  : _localizations.pending,
              value: MoneyFormat.rupee(
                isEventTab ? _totalEventPending : _totalPendingAmount,
              ),
              color: AppTheme.red,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _onPullRefresh() => PullToRefresh.syncAndReload(
        entities: const {
          'bills',
          'eventOrders',
          'customers',
          'customer_transactions',
        },
        reload: () => _loadData(),
      );

  Widget _buildBillsList() {
    if (_bills.isEmpty) {
      return PullToRefresh(
        onRefresh: _onPullRefresh,
        child: PullToRefresh.scrollableEmpty(
          child: _buildEmptyState(
            icon: Icons.receipt_long_rounded,
            title: _localizations.noBillsYet,
            subtitle: _localizations.billsWillAppearHere,
          ),
        ),
      );
    }

    return PullToRefresh(
      onRefresh: _onPullRefresh,
      child: ListView.builder(
        physics: AppScrollPhysics.alwaysScrollable(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: _bills.length,
        itemBuilder: (context, index) {
          final bill = _bills[index];
          return _BillCard(bill: bill);
        },
      ),
    );
  }

  Widget _buildEventOrdersList() {
    if (_eventOrders.isEmpty) {
      return PullToRefresh(
        onRefresh: _onPullRefresh,
        child: PullToRefresh.scrollableEmpty(
          child: _buildEmptyState(
            icon: Icons.event_rounded,
            title: _localizations.noEventsYet,
            subtitle: _localizations.eventsWillAppearHere,
          ),
        ),
      );
    }

    return PullToRefresh(
      onRefresh: _onPullRefresh,
      child: ListView.builder(
        physics: AppScrollPhysics.alwaysScrollable(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: _eventOrders.length,
        itemBuilder: (context, index) {
          final order = _eventOrders[index];
          return _EventOrderCard(order: order);
        },
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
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
                icon,
                size: 40,
                color: AppColors.accentSoft(context, 0.5),
              ),
            ),
            SizedBox(height: 20),
            Text(
              title,
              style: AppTextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.accent(context),
                fontFamily: 'Poppins',
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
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
}

// Statistics Card Widget
class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: AppTextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: color,
                fontFamily: 'Poppins',
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppTextStyle(
              fontSize: 11,
              color: AppColors.mutedText(context),
              fontFamily: 'Poppins',
            ),
          ),
        ],
      ),
    );
  }
}

// Bill Card Widget
class _BillCard extends StatelessWidget {
  final BillEntity bill;

  const _BillCard({required this.bill});

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd MMM yyyy');
    final isPaid = bill.paymentStatus == BillPaymentStatus.paid;
    final isPartial = bill.paymentStatus == BillPaymentStatus.partiallyPaid;

    Color statusColor;
    String statusText;
    IconData statusIcon;

    if (isPaid) {
      statusColor = AppTheme.green;
      statusText = 'Paid';
      statusIcon = Icons.check_circle_rounded;
    } else if (isPartial) {
      statusColor = AppTheme.orange;
      statusText = 'Partial';
      statusIcon = Icons.hourglass_bottom_rounded;
    } else {
      statusColor = AppTheme.red;
      statusText = 'Pending';
      statusIcon = Icons.schedule_rounded;
    }

    return Container(
      margin: EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft(context, 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.receipt_rounded,
                    color: AppColors.accent(context),
                    size: 20,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bill #${bill.id}',
                        style: AppTextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.accent(context),
                          fontFamily: 'Poppins',
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        dateFormat.format(bill.billDate),
                        style: AppTextStyle(
                          fontSize: 12,
                          color: AppColors.mutedText(context),
                          fontFamily: 'Poppins',
                        ),
                      ),
                    ],
                  ),
                ),
                // Status Badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(statusIcon, size: 14, color: statusColor),
                      const SizedBox(width: 4),
                      Text(
                        statusText,
                        style: AppTextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: statusColor,
                          fontFamily: 'Poppins',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 14),
            // Divider
            Container(height: 1, color: AppColors.chipFill(context)),
            SizedBox(height: 14),
            // Amount Details
            Row(
              children: [
                Expanded(
                  child: _AmountDetail(
                    label: 'Total',
                    amount: bill.finalAmount,
                    color: AppColors.accent(context),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _AmountDetail(
                    label: 'Paid',
                    amount: bill.paidAmount,
                    color: AppTheme.green,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _AmountDetail(
                    label: 'Due',
                    amount: bill.pendingAmount,
                    color: AppTheme.red,
                  ),
                ),
                const SizedBox(width: 12),
                // Items count
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.chipFill(context),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${bill.items.length} items',
                    style: AppTextStyle(
                      fontSize: 11,
                      color: AppColors.secondaryText(context),
                      fontFamily: 'Poppins',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// Amount Detail Widget
class _AmountDetail extends StatelessWidget {
  final String label;
  final double amount;
  final Color color;

  const _AmountDetail({
    required this.label,
    required this.amount,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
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
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '₹${amount.toStringAsFixed(0)}',
            style: AppTextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: color,
              fontFamily: 'Poppins',
            ),
          ),
        ),
      ],
    );
  }
}

// Event/Order Card Widget
class _EventOrderCard extends StatelessWidget {
  final EventOrderEntity order;

  const _EventOrderCard({required this.order});

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd MMM yyyy');
    final isEvent = order.orderType == OrderType.event.index;
    final status = OrderStatus.values[order.status];

    Color statusColor;
    IconData typeIcon;

    switch (status) {
      case OrderStatus.pending:
        statusColor = AppTheme.orange;
        break;
      case OrderStatus.confirmed:
        statusColor = AppTheme.blue;
        break;
      case OrderStatus.inProgress:
        statusColor = AppTheme.purple;
        break;
      case OrderStatus.delivered:
        statusColor = AppTheme.green;
        break;
      case OrderStatus.cancelled:
        statusColor = AppTheme.red;
        break;
      case OrderStatus.convertedToBill:
        statusColor = AppTheme.teal;
        break;
    }

    typeIcon = isEvent ? Icons.celebration_rounded : Icons.shopping_bag_rounded;

    return Container(
      margin: EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: (isEvent ? AppTheme.purple : AppTheme.blue).withValues(
                      alpha: 0.1,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    typeIcon,
                    color: isEvent ? AppTheme.purple : AppTheme.blue,
                    size: 20,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.orderName.isNotEmpty
                            ? order.orderName
                            : (isEvent ? 'Event' : 'Sales Order'),
                        style: AppTextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.accent(context),
                          fontFamily: 'Poppins',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today_rounded,
                            size: 12,
                            color: AppColors.mutedText(context),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            dateFormat.format(order.eventDate),
                            style: AppTextStyle(
                              fontSize: 12,
                              color: AppColors.mutedText(context),
                              fontFamily: 'Poppins',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Type Badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: (isEvent ? AppTheme.purple : AppTheme.blue).withValues(
                      alpha: 0.1,
                    ),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    isEvent ? 'Event' : 'Order',
                    style: AppTextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isEvent ? AppTheme.purple : AppTheme.blue,
                      fontFamily: 'Poppins',
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 14),
            // Divider
            Container(height: 1, color: AppColors.chipFill(context)),
            const SizedBox(height: 14),
            // Bottom Row
            Row(
              children: [
                // Status
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    status.displayName,
                    style: AppTextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: statusColor,
                      fontFamily: 'Poppins',
                    ),
                  ),
                ),
                Spacer(),
                // Amount Info
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '₹${order.totalAmount.toStringAsFixed(0)}',
                      style: AppTextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.accent(context),
                        fontFamily: 'Poppins',
                      ),
                    ),
                    if (order.advanceAmount > 0)
                      Text(
                        'Adv: ₹${order.advanceAmount.toStringAsFixed(0)}',
                        style: AppTextStyle(
                          fontSize: 11,
                          color: AppTheme.green600,
                          fontFamily: 'Poppins',
                        ),
                      ),
                  ],
                ),
              ],
            ),
            // Location if available
            if (order.eventLocation != null &&
                order.eventLocation!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    Icons.location_on_rounded,
                    size: 14,
                    color: AppColors.mutedText(context),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      order.eventLocation!,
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
            ],
          ],
        ),
      ),
    );
  }
}
