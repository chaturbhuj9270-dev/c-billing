import 'package:c_billing/features/event_order/domain/utils/event_order_cancel_math.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:c_billing/core/utils/app_text_case.dart';
import 'package:intl/intl.dart';
import 'package:c_billing/features/customer/domain/entities/customer.dart';
import 'package:c_billing/features/customer/domain/entities/customer_transaction.dart';
import 'package:c_billing/features/event_order/offline/controllers/event_order_offline_controller.dart';
import 'package:c_billing/features/event_order/domain/entities/event_order.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_offline_controller.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_transaction_offline_controller.dart';
import 'package:c_billing/features/customer/offline/entities/customer_entity.dart';
import 'package:c_billing/features/customer/offline/entities/customer_transaction_entity.dart'
    as offline_tx;
import 'package:c_billing/features/customer/data/services/customer_transaction_sync_service.dart';
import 'package:c_billing/features/billing/data/services/bill_sync_service.dart';
import 'package:c_billing/features/customer/data/services/customer_sync_service.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/common_widgets/pull_to_refresh.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/app_scroll_behavior.dart';
import 'package:c_billing/core/utils/money_format.dart';
import 'package:c_billing/core/utils/payment_amount_input.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';

final _rowDateFormat = DateFormat('dd MMM yyyy, hh:mm a');

// Page to display customer details, pending balance, and transaction history Also provides functionality to receive payments
class CustomerDetailsPage extends StatefulWidget {
  final String customerId;
  final String? customerLocalId;

  const CustomerDetailsPage({
    super.key,
    required this.customerId,
    this.customerLocalId,
  });

  @override
  State<CustomerDetailsPage> createState() => _CustomerDetailsPageState();
}

class _CustomerDetailsPageState extends State<CustomerDetailsPage> {
  Customer? _customer;
  List<CustomerTransaction> _transactions = [];
  List<EventOrder> _eventOrders = [];
  bool _isLoading = true;
  String? _error;

  // Combined transactions data for display
  List<_CombinedTransaction> _combinedTransactions = [];
  double _totalEventsAmount = 0.0;
  double _totalAdvanceReceived = 0.0;

  String get _localIdHint {
    if (widget.customerLocalId != null &&
        widget.customerLocalId!.isNotEmpty) {
      return widget.customerLocalId!;
    }
    if (widget.customerId.startsWith('local_')) {
      return widget.customerId.substring(6);
    }
    return '';
  }

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<CustomerEntity?> _resolveLocalCustomer() async {
    final customers = CustomerOfflineController.instance;
    if (widget.customerId.isNotEmpty &&
        !widget.customerId.startsWith('local_')) {
      final byServer = await customers.getCustomerByServerId(widget.customerId);
      if (byServer != null) return byServer;
    }
    final localId = int.tryParse(_localIdHint);
    if (localId != null) {
      return customers.getCustomerById(localId);
    }
    return null;
  }

  Customer _mapCustomer(CustomerEntity entity) {
    final parts = entity.name.trim().split(RegExp(r'\s+'));
    final firstName = parts.isNotEmpty ? parts.first : '';
    final lastName = parts.length > 1 ? parts.sublist(1).join(' ') : '';
    return Customer(
      id: entity.serverId ?? 'local_${entity.id}',
      firstName: firstName,
      lastName: lastName,
      contact: entity.mobile,
      address: entity.address,
      gstin: entity.gstin,
      currentPendingAmount: entity.currentPendingAmount,
      totalPurchaseAmount: entity.totalPurchases,
      totalPaidAmount: 0,
      createdAt: entity.createdAt,
      updatedAt: entity.updatedAt,
      isActive: !entity.isDeleted,
    );
  }

  CustomerTransaction _mapTransaction(offline_tx.CustomerTransactionEntity e) {
    final TransactionType type;
    switch (e.transactionType) {
      case offline_tx.TransactionType.payment:
        type = TransactionType.received;
      case offline_tx.TransactionType.billCreated:
        type = TransactionType.billGenerated;
      case offline_tx.TransactionType.billReturn:
        type = TransactionType.refund;
      case offline_tx.TransactionType.adjustment:
        type = TransactionType.adjusted;
    }

    PaymentMode? paymentMode;
    final method = e.paymentMethod;
    if (method != null && method.isNotEmpty) {
      paymentMode = PaymentModeExtension.fromString(method.toUpperCase());
    }

    return CustomerTransaction(
      id: e.serverId ?? 'local_${e.id}',
      customerId: e.customerId,
      billId: e.referenceType == 'bill' ? e.referenceId : null,
      billNumber: e.referenceType == 'bill' ? e.referenceId : null,
      amount: e.amount.abs(),
      transactionType: type,
      paymentMode: paymentMode,
      balanceAfterTransaction: e.balanceAfter,
      notes: e.description == null
          ? null
          : EventOrderCancelMath.refundLabel(e.description!),
      createdAt: e.createdAt,
    );
  }

  Future<void> _loadData({bool silent = false}) async {
    try {
      if (!silent) {
        setState(() {
          _isLoading = true;
          _error = null;
        });
      }

      // Offline-first: read customer + ledger from local DB (no Firestore index).
      final localCustomer = await _resolveLocalCustomer();
      if (localCustomer == null) {
        setState(() {
          _error = 'Customer not found';
          _isLoading = false;
        });
        return;
      }

      final customer = _mapCustomer(localCustomer);
      final txCtrl = CustomerTransactionOfflineController.instance;

      var txEntities =
          await txCtrl.getTransactionsByCustomerId(customer.id);
      if (txEntities.isEmpty &&
          _localIdHint.isNotEmpty &&
          _localIdHint != customer.id) {
        txEntities =
            await txCtrl.getTransactionsByCustomerId(_localIdHint);
      }
      if (txEntities.isEmpty &&
          localCustomer.serverId != null &&
          localCustomer.serverId != customer.id) {
        txEntities = await txCtrl
            .getTransactionsByCustomerId(localCustomer.serverId!);
      }

      final transactions = txEntities.map(_mapTransaction).toList();
      if (transactions.length > 100) {
        transactions.removeRange(100, transactions.length);
      }

      final totalPaid = transactions
          .where((t) => t.transactionType == TransactionType.received)
          .fold<double>(0, (total, t) => total + t.amount);
      final customerWithPaid = customer.copyWith(totalPaidAmount: totalPaid);

      debugPrint(
        '[CustomerDetails] Loading events for customerId: ${widget.customerId}',
      );
      final eventOrderEntities = await EventOrderOfflineController.instance
          .getEventOrdersByCustomerIds({
            widget.customerId,
            customer.id,
            if (_localIdHint.isNotEmpty) _localIdHint,
            if (localCustomer.serverId != null) localCustomer.serverId!,
          });

      final eventOrders = eventOrderEntities.map((e) => e.toDomain()).toList();

      double totalEventsAmount = 0.0;
      double totalAdvanceReceived = 0.0;
      for (final order in eventOrders) {
        if (order.status != OrderStatus.cancelled) {
          totalEventsAmount += order.totalAmount;
          totalAdvanceReceived += order.advanceAmount;
        }
      }

      final combined = <_CombinedTransaction>[];
      for (final tx in transactions) {
        combined.add(
          _CombinedTransaction(
            type: _TransactionType.billTransaction,
            date: tx.createdAt,
            transaction: tx,
          ),
        );
      }
      for (final order in eventOrders) {
        combined.add(
          _CombinedTransaction(
            type: _TransactionType.eventOrder,
            date: order.createdAt,
            eventOrder: order,
          ),
        );
      }
      combined.sort((a, b) => b.date.compareTo(a.date));

      setState(() {
        _customer = customerWithPaid;
        _transactions = transactions;
        _eventOrders = eventOrders;
        _combinedTransactions = combined;
        _totalEventsAmount = totalEventsAmount;
        _totalAdvanceReceived = totalAdvanceReceived;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  void _showReceivePaymentDialog() {
    if (_customer == null) return;

    showAppBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.transparent,
      builder: (context) => ReceivePaymentSheet(
        customer: _customer!,
        onPaymentReceived: (amount) {
          // Optimistic UI update so pending drops immediately, then reconcile from DB.
          final current = _customer;
          if (current != null && mounted) {
            setState(() {
              _customer = current.copyWith(
                currentPendingAmount: (current.currentPendingAmount - amount)
                    .clamp(0.0, double.infinity)
                    .toDouble(),
                totalPaidAmount: current.totalPaidAmount + amount,
              );
            });
          }
          _loadData(silent: true);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold(context),
      body: Column(
        children: [
          AppTopBar(title: _customer?.fullName ?? 'Customer Details'),
          Expanded(
            child: _isLoading
          ? Center(
              child: CircularProgressIndicator(color: AppColors.accent(context)),
            )
          : _error != null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline, size: 48, color: AppTheme.toneRose),
                  const SizedBox(height: 16),
                  Text(_error!, style: const AppTextStyle(fontFamily: 'Poppins')),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _loadData,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            )
          : PullToRefresh(
              onRefresh: () => PullToRefresh.syncAndReload(
                entities: const {
                  'customers',
                  'customer_transactions',
                  'bills',
                  'eventOrders',
                },
                reload: () => _loadData(),
              ),
              child: CustomScrollView(
                physics: AppScrollPhysics.alwaysScrollable(),
                slivers: [
                  // Customer Info Card
                  SliverToBoxAdapter(child: RepaintBoundary(child: _buildCustomerInfoCard())),
                  // Balance Card
                  SliverToBoxAdapter(child: RepaintBoundary(child: _buildBalanceCard())),
                  // Events/Orders Summary Card
                  if (_eventOrders.isNotEmpty)
                    SliverToBoxAdapter(child: RepaintBoundary(child: _buildEventsSummaryCard())),
                  // Transaction History Header
                  SliverToBoxAdapter(child: RepaintBoundary(child: _buildTransactionHeader())),
                  // Transaction List
                  _combinedTransactions.isEmpty
                      ? SliverFillRemaining(
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.receipt_long,
                                  size: 48,
                                  color: AppTheme.grey400,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'No transactions yet',
                                  style: AppTextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 16,
                                    color: AppColors.mutedText(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => _buildCombinedTransactionItem(
                              _combinedTransactions[index],
                            ),
                            childCount: _combinedTransactions.length,
                          ),
                        ),
                  const SliverToBoxAdapter(child: SizedBox(height: 100)),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: _customer != null && _customer!.hasPendingBalance
          ? FloatingActionButton.extended(
              onPressed: _showReceivePaymentDialog,
              backgroundColor: AppColors.action(context),
              icon: const Icon(Icons.payments),
              label: const Text(
                'Receive Payment',
                style: AppTextStyle(fontFamily: 'Poppins'),
              ),
            )
          : null,
    );
  }

  Widget _buildCustomerInfoCard() {
    if (_customer == null) return const SizedBox.shrink();

    return Container(
      margin: EdgeInsets.all(16),
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: AppColors.action(context).withValues(alpha: 0.1),
                child: Text(
                  _customer!.firstName.isNotEmpty
                      ? _customer!.firstName[0].toUpperCase()
                      : '?',
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.accent(context),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _customer!.fullName,
                      style: const AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.phone, size: 14, color: AppColors.mutedText(context)),
                        const SizedBox(width: 4),
                        Text(
                          _customer!.contact,
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 14,
                            color: AppColors.mutedText(context),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_customer!.address != null && _customer!.address!.isNotEmpty) ...[
            const Divider(height: 24),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.location_on, size: 16, color: AppColors.mutedText(context)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _customer!.address!,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      color: AppColors.mutedText(context),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBalanceCard() {
    if (_customer == null) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: _customer!.hasPendingBalance
              ? [AppTheme.coral, AppTheme.paletteFFEE5A5A]
              : [
                  AppColors.action(context),
                  AppColors.primaryDark(context),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color:
                (_customer!.hasPendingBalance
                        ? AppTheme.coral
                        : AppColors.action(context))
                    .withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _customer!.hasPendingBalance ? 'Pending Balance' : 'Balance',
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  color: AppColors.card(context),
                ),
              ),
              Icon(
                _customer!.hasPendingBalance
                    ? Icons.warning_amber_rounded
                    : Icons.check_circle,
                color: AppTheme.white,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '₹${_customer!.currentPendingAmount.toStringAsFixed(2)}',
            style: const AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: AppTheme.white,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildStatItem(
                  'Total Purchases',
                  '₹${_customer!.totalPurchaseAmount.toStringAsFixed(0)}',
                ),
              ),
              Container(
                width: 1,
                height: 30,
                color: AppTheme.white.withValues(alpha: 0.3),
              ),
              Expanded(
                child: _buildStatItem(
                  'Total Paid',
                  '₹${_customer!.totalPaidAmount.toStringAsFixed(0)}',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppTheme.white,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 11,
            color: AppTheme.white.withValues(alpha: 0.7),
          ),
        ),
      ],
    );
  }

  Widget _buildTransactionHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            'Transaction History',
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            '${_transactions.length} transactions',
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              color: AppColors.mutedText(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionItem(CustomerTransaction transaction) {
    final dateFormat = _rowDateFormat;
    final isCredit = transaction.reducesReceivable;

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: Row(
        children: [
          // Icon
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: isCredit
                  ? AppTheme.green.withValues(alpha: 0.1)
                  : AppTheme.orange.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              isCredit ? Icons.arrow_downward : Icons.receipt_long,
              color: isCredit ? AppTheme.green : AppTheme.orange,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          // Details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  transaction.transactionTypeDisplay,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  dateFormat.format(transaction.createdAt),
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    color: AppColors.mutedText(context),
                  ),
                ),
                if (transaction.billNumber != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Bill: ${transaction.billNumber}',
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11,
                      color: AppColors.mutedText(context),
                    ),
                  ),
                ],
                if (transaction.paymentMode != null) ...[
                  SizedBox(height: 4),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.accentSoft(context, 0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      transaction.paymentMode!.displayName,
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: AppColors.accent(context),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          // Amount and Balance
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${isCredit ? '-' : '+'}₹${transaction.amount.toStringAsFixed(2)}',
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: isCredit ? AppTheme.green : AppTheme.orange,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Bal: ₹${transaction.balanceAfterTransaction.toStringAsFixed(2)}',
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 11,
                  color: AppColors.mutedText(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Build Events/Orders summary card
  Widget _buildEventsSummaryCard() {
    if (_eventOrders.isEmpty) return const SizedBox.shrink();

    final activeOrders = _eventOrders
        .where((o) => o.status != OrderStatus.cancelled)
        .toList();
    final pendingOrders = activeOrders
        .where((o) => o.remainingAmount > 0)
        .length;

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.accentSoft(context, 0.2),
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.accentSoft(context, 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.event_note,
                  color: AppColors.accent(context),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Orders',
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Spacer(),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.action(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${activeOrders.length}',
                  style: const AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Stats row
          Row(
            children: [
              Expanded(
                child: _buildEventStatItem(
                  'Total Amount',
                  '₹${_totalEventsAmount.toStringAsFixed(0)}',
                  AppTheme.blue,
                ),
              ),
              Expanded(
                child: _buildEventStatItem(
                  'Advance Paid',
                  '₹${_totalAdvanceReceived.toStringAsFixed(0)}',
                  AppTheme.green,
                ),
              ),
              Expanded(
                child: _buildEventStatItem(
                  'Due',
                  '₹${(_totalEventsAmount - _totalAdvanceReceived).toStringAsFixed(0)}',
                  AppTheme.orange,
                ),
              ),
            ],
          ),
          if (pendingOrders > 0) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.orange.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: AppTheme.orange700, size: 16),
                  const SizedBox(width: 8),
                  Text(
                    '$pendingOrders ${pendingOrders == 1 ? 'order' : 'orders'} with pending payment',
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      color: AppTheme.orange700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEventStatItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 11,
            color: AppColors.mutedText(context),
          ),
        ),
      ],
    );
  }

  // Build combined transaction item (bills + events/orders)
  Widget _buildCombinedTransactionItem(_CombinedTransaction item) {
    if (item.type == _TransactionType.billTransaction &&
        item.transaction != null) {
      return _buildTransactionItem(item.transaction!);
    } else if (item.type == _TransactionType.eventOrder &&
        item.eventOrder != null) {
      return _buildEventOrderItem(item.eventOrder!);
    }
    return const SizedBox.shrink();
  }

  // Build event order item for transaction list
  Widget _buildEventOrderItem(EventOrder order) {
    final dateFormat = _rowDateFormat;
    final statusColor = _getStatusColor(order.status);

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: AppColors.accentSoft(context, 0.15),
        ),
      ),
      child: Row(
        children: [
          // Icon
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.accentSoft(context, 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              Icons.shopping_bag,
              color: AppColors.accent(context),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          // Details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        order.orderName,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        order.status.displayName,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  dateFormat.format(order.eventDate),
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    color: AppColors.mutedText(context),
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.blue.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'Order',
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.blue,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Amount
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '₹${order.totalAmount.toStringAsFixed(0)}',
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.accent(context),
                ),
              ),
              const SizedBox(height: 4),
              if (order.advanceAmount > 0)
                Text(
                  'Adv: ₹${order.advanceAmount.toStringAsFixed(0)}',
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 10,
                    color: AppTheme.green600,
                  ),
                ),
              if (order.remainingAmount > 0)
                Text(
                  'Due: ₹${order.remainingAmount.toStringAsFixed(0)}',
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 10,
                    color: AppTheme.orange600,
                  ),
                ),
            ],
          ),
        ],
      ),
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
        return AppColors.action(context);
    }
  }
}

// Bottom sheet for receiving payment from customer
class ReceivePaymentSheet extends StatefulWidget {
  final Customer customer;
  final ValueChanged<double> onPaymentReceived;

  const ReceivePaymentSheet({
    super.key,
    required this.customer,
    required this.onPaymentReceived,
  });

  @override
  State<ReceivePaymentSheet> createState() => _ReceivePaymentSheetState();
}

class _ReceivePaymentSheetState extends State<ReceivePaymentSheet> {
  final _amountController = TextEditingController();
  final _notesController = TextEditingController();
  final _referenceController = TextEditingController();
  PaymentMode _selectedPaymentMode = PaymentMode.cash;
  bool _isProcessing = false;
  bool _amountExceeded = false;

  @override
  void dispose() {
    _amountController.dispose();
    _notesController.dispose();
    _referenceController.dispose();
    super.dispose();
  }

  double get _maxPending => widget.customer.currentPendingAmount;

  double get _enteredAmount {
    return PaymentAmountInput.clampToMax(
      requested: PaymentAmountInput.tryParse(_amountController.text) ?? 0.0,
      maxAmount: _maxPending,
    );
  }

  double get _newBalance {
    return (_maxPending - _enteredAmount).clamp(0.0, double.infinity);
  }

  bool get _isValidAmount {
    return _enteredAmount > 0 &&
        !PaymentAmountInput.exceeds(
          requested: _enteredAmount,
          maxAmount: _maxPending,
        );
  }

  void _onAmountChanged(String value) {
    final result = PaymentAmountInput.liveClamp(
      rawText: value,
      maxAmount: _maxPending,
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

  Future<void> _processPayment() async {
    if (!_isValidAmount) return;

    setState(() => _isProcessing = true);

    final paidAmount = PaymentAmountInput.clampPaymentAmount(
      requested: _enteredAmount,
      maxAmount: _maxPending,
    );
    final notes = _notesController.text.trim().isNotEmpty
        ? _notesController.text.trim()
        : 'Payment received';
    final paymentMode = _selectedPaymentMode;
    final referenceNumber = _referenceController.text.trim().isNotEmpty
        ? _referenceController.text.trim()
        : null;
    final customerId = widget.customer.id;
    final customerName = widget.customer.fullName;
    final txCtrl = CustomerTransactionOfflineController.instance;

    try {
      // Offline-first: ledger + pending update happen locally first.
      // allocateToBills may split into per-bill rows — never dual-write one full
      // Firebase RECEIVED (sync/import would double-credit and collapse AR).
      final paymentNotes = referenceNumber == null || referenceNumber.isEmpty
          ? notes
          : '$notes (ref: $referenceNumber)';
      await txCtrl.addPaymentTransaction(
        customerId: customerId,
        customerName: customerName,
        amount: paidAmount,
        description: paymentNotes,
        paymentMethod: paymentMode.name,
        allocateToBills: true,
      );

      if (!mounted) return;

      // Close sheet + refresh UI immediately (do not wait for cloud).
      Navigator.pop(context);
      GlassyToast.show(
        context,
        'Payment of ₹${paidAmount.toStringAsFixed(2)} recorded',
      );
      widget.onPaymentReceived(paidAmount);

      // Push ledger rows + updated bill paid/pending.
      unawaited(CustomerTransactionSyncService.instance.syncNow());
      unawaited(BillSyncService.instance.syncNow());
      unawaited(CustomerSyncService.instance.syncNow());
    } catch (e) {
      if (!mounted) return;
      GlassyToast.show(
        context,
        'Could not save payment: $e',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: RepaintBoundary(child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const GlassSheetHandle(),
            const SizedBox(height: 12),
            // Header
            const Text(
              'Receive Payment',
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'From: ${widget.customer.fullName}',
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                color: AppColors.mutedText(context),
              ),
            ),
            const SizedBox(height: 20),
            // Current Pending
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.coral.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.coral.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Current Pending',
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    '₹${widget.customer.currentPendingAmount.toStringAsFixed(2)}',
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.coral,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            // Amount Input
            const Text(
              'Amount Received',
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: const AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 24,
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                prefixText: '₹ ',
                prefixStyle: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                ),
                hintText: '0.00',
                helperText: _amountExceeded
                    ? 'Cannot exceed pending ${MoneyFormat.rupee(_maxPending)}'
                    : null,
                helperStyle: AppTextStyle(
                  color: AppColors.mutedText(context),
                  fontFamily: 'Poppins',
                  fontSize: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: AppColors.accent(context),
                    width: 2,
                  ),
                ),
              ),
              onChanged: _onAmountChanged,
            ),
            // Quick amount buttons
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                _buildQuickAmountButton(500),
                _buildQuickAmountButton(1000),
                _buildQuickAmountButton(2000),
                _buildQuickAmountButton(
                  _maxPending,
                  label: 'Full',
                ),
              ],
            ),
            const SizedBox(height: 20),
            // Payment Mode
            const Text(
              'Payment Mode',
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: PaymentMode.values.map((mode) {
                final isSelected = _selectedPaymentMode == mode;
                return ChoiceChip(
                  label: Text(
                    mode.displayName,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      color: isSelected ? AppTheme.white : AppColors.primaryText(context),
                    ),
                  ),
                  selected: isSelected,
                  selectedColor: AppColors.action(context),
                  onSelected: (_) =>
                      setState(() => _selectedPaymentMode = mode),
                );
              }).toList(),
            ),
            // Reference Number (for non-cash)
            if (_selectedPaymentMode != PaymentMode.cash) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _referenceController,
                style: const AppTextStyle(fontFamily: 'Poppins'),
                decoration: InputDecoration(
                  labelText: 'Reference Number',
                  hintText: 'Transaction ID / Cheque No.',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
            // Notes
            const SizedBox(height: 16),
            TextField(
              controller: _notesController,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: AppTextCase.formatters(
                TextCapitalization.sentences,
              ),
              style: const AppTextStyle(fontFamily: 'Poppins'),
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'Notes (Optional)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 20),
            // New Balance Preview
            if (_enteredAmount > 0)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.green.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.green.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'New Pending Balance',
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      '₹${_newBalance.toStringAsFixed(2)}',
                      style: const AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.green,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 24),
            // Submit Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isValidAmount && !_isProcessing
                    ? _processPayment
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.action(context),
                  foregroundColor: AppTheme.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  disabledBackgroundColor: AppTheme.grey300,
                ),
                child: _isProcessing
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            AppTheme.white,
                          ),
                        ),
                      )
                    : Text(
                        'Receive ₹${_enteredAmount.toStringAsFixed(2)}',
                        style: const AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 16),
          ],
        )),
    );
  }

  Widget _buildQuickAmountButton(double amount, {String? label}) {
    return OutlinedButton(
      onPressed: () {
        final capped = PaymentAmountInput.clampToMax(
          requested: amount,
          maxAmount: _maxPending,
        );
        _amountController.text = MoneyFormat.amount(capped);
        setState(() => _amountExceeded = false);
      },
      style: OutlinedButton.styleFrom(
        side: BorderSide(color: AppColors.accent(context)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: Text(
        label ?? '₹${amount.toStringAsFixed(0)}',
        style: AppTextStyle(
          fontFamily: 'Poppins',
          color: AppColors.accent(context),
        ),
      ),
    );
  }
}

// Transaction type for combined list
enum _TransactionType { billTransaction, eventOrder }

// Combined transaction model for unified display
class _CombinedTransaction {
  final _TransactionType type;
  final DateTime date;
  final CustomerTransaction? transaction;
  final EventOrder? eventOrder;

  _CombinedTransaction({
    required this.type,
    required this.date,
    this.transaction,
    this.eventOrder,
  });
}
