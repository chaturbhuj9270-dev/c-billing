import 'dart:async';

import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/common_widgets/pull_to_refresh.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/dashboard_refresh_service.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/services/live_refresh_mixin.dart';
import 'package:c_billing/core/services/live_sync_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/app_scroll_behavior.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/core/utils/money_format.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../domain/utils/supplier_ledger_math.dart';
import '../../offline/controllers/supplier_offline_controller.dart';
import '../../offline/controllers/supplier_transaction_offline_controller.dart';
import '../../offline/entities/supplier_transaction_entity.dart';

/// Supplier ledger: purchases + payments with payable / paid summary.
class SupplierTransactionsPage extends StatefulWidget {
  final String supplierId;
  final String supplierLocalId;
  final String supplierName;
  final String supplierContact;
  final double currentPendingPayable;
  final bool autoOpenRecordPayment;

  const SupplierTransactionsPage({
    super.key,
    required this.supplierId,
    required this.supplierLocalId,
    required this.supplierName,
    required this.supplierContact,
    required this.currentPendingPayable,
    this.autoOpenRecordPayment = false,
  });

  @override
  State<SupplierTransactionsPage> createState() =>
      _SupplierTransactionsPageState();
}

class _SupplierTransactionsPageState extends State<SupplierTransactionsPage>
    with LiveRefreshMixin<SupplierTransactionsPage> {
  @override
  Set<String> get liveRefreshEntities => const {
        'supplier_transactions',
        'suppliers',
        'purchases',
      };

  late AppLocalizations _localizations;
  List<SupplierTransactionEntity> _transactions = [];
  bool _isLoading = true;
  double _pendingPayable = 0;
  double _totalPaid = 0;
  StreamSubscription<void>? _refreshSub;

  bool get _canRecordPayment =>
      _pendingPayable > SupplierLedgerMath.epsilon;

  @override
  void initState() {
    super.initState();
    _localizations = AppLocalizations.of(
      LanguageService.instance.currentLanguage,
    );
    _pendingPayable = widget.currentPendingPayable;
    _refreshSub = DashboardRefreshService.instance.onSupplierChanged.listen((
      _,
    ) {
      if (mounted) _loadTransactions(silent: true);
    });
    _syncAndLoad();
    if (widget.autoOpenRecordPayment && widget.currentPendingPayable > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showRecordPaymentSheet();
      });
    }
  }

  @override
  void dispose() {
    _refreshSub?.cancel();
    super.dispose();
  }

  Future<void> _syncAndLoad() async {
    try {
      await LiveSyncService.instance.refreshNow(
        liveRefreshEntities,
        minGap: Duration.zero,
      );
    } catch (_) {}
    await _loadTransactions();
  }

  Future<void> _loadTransactions({bool silent = false}) async {
    if (!silent && mounted) setState(() => _isLoading = true);
    try {
      final ctrl = SupplierTransactionOfflineController.instance;
      final rows = await ctrl.getTransactionsBySupplierId(widget.supplierId);
      final pending = await ctrl.getPendingPayable(widget.supplierId);
      final paid = await ctrl.getTotalPaid(widget.supplierId);
      if (!mounted) return;
      setState(() {
        _transactions = rows;
        _pendingPayable = pending;
        _totalPaid = paid;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('[SupplierTransactions] load failed: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _onRecordPaymentPressed() {
    if (!_canRecordPayment) {
      GlassyToast.show(context, _localizations.addPayableFirst);
      return;
    }
    _showRecordPaymentSheet();
  }

  Future<void> _showAddPayableSheet() async {
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    var date = DateTime.now();
    final formKey = GlobalKey<FormState>();

    await showAppBottomSheet(
      context: context,
      backgroundColor: AppTheme.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: GlassFixedSheet(
                child: Form(
                  key: formKey,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const GlassSheetHandle(),
                        const SizedBox(height: 8),
                        Text(
                          _localizations.addSupplierPayable,
                          style: TextStyle(
                            fontFamily: 'Literata',
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                            color: AppColors.accent(ctx),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _localizations.supplierLedgerEmptyHint,
                          style: TextStyle(
                            fontFamily: 'Literata',
                            fontSize: 13,
                            color: AppColors.secondaryText(ctx),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: amountCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'^\d*\.?\d{0,2}'),
                            ),
                          ],
                          decoration: InputDecoration(
                            labelText: _localizations.amount,
                            prefixText: '₹ ',
                          ),
                          validator: (v) {
                            final n = double.tryParse((v ?? '').trim());
                            if (n == null || n <= 0) {
                              return _localizations.enterValidAmount;
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: noteCtrl,
                          decoration: InputDecoration(
                            labelText: _localizations.notes,
                            hintText: _localizations.manualPayableEntry,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(_localizations.date),
                          subtitle: Text(
                            DateFormat('dd MMM yyyy').format(date),
                          ),
                          trailing: const Icon(Icons.calendar_today_rounded),
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: date,
                              firstDate: DateTime(2000),
                              lastDate: DateTime.now().add(
                                const Duration(days: 1),
                              ),
                            );
                            if (picked != null) {
                              setSheetState(() => date = picked);
                            }
                          },
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: () async {
                            if (!(formKey.currentState?.validate() ?? false)) {
                              return;
                            }
                            final amount = double.parse(amountCtrl.text.trim());
                            final note = noteCtrl.text.trim();
                            final ref = SupplierLedgerMath.manualPayableReference(
                              const Uuid().v4(),
                            );
                            try {
                              await SupplierTransactionOfflineController
                                  .instance
                                  .addPurchaseTransaction(
                                supplierId: widget.supplierId,
                                supplierName: widget.supplierName,
                                amount: amount,
                                invoiceReferenceId: ref,
                                referenceType: 'manual',
                                description: note.isEmpty
                                    ? _localizations.manualPayableEntry
                                    : note,
                                transactionDate: date,
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (mounted) {
                                GlassyToast.show(
                                  context,
                                  _localizations.supplierPayableRecorded,
                                );
                                await _loadTransactions();
                              }
                            } catch (e) {
                              if (mounted) {
                                GlassyToast.show(
                                  context,
                                  '$e',
                                  isError: true,
                                );
                              }
                            }
                          },
                          child: Text(_localizations.addSupplierPayable),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    amountCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _showRecordPaymentSheet() async {
    if (!_canRecordPayment) return;
    final amountCtrl = TextEditingController(
      text: _pendingPayable > 0 ? _pendingPayable.toStringAsFixed(2) : '',
    );
    final noteCtrl = TextEditingController();
    var method = 'Cash';
    var date = DateTime.now();
    final formKey = GlobalKey<FormState>();

    await showAppBottomSheet(
      context: context,
      backgroundColor: AppTheme.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: GlassFixedSheet(
                child: Form(
                  key: formKey,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const GlassSheetHandle(),
                        const SizedBox(height: 8),
                        Text(
                          _localizations.recordSupplierPayment,
                          style: TextStyle(
                            fontFamily: 'Literata',
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                            color: AppColors.accent(ctx),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_localizations.pendingPayable}: '
                          '${MoneyFormat.rupee(_pendingPayable)}',
                          style: TextStyle(
                            fontFamily: 'Literata',
                            fontSize: 13,
                            color: AppColors.secondaryText(ctx),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: amountCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'^\d*\.?\d{0,2}'),
                            ),
                          ],
                          decoration: InputDecoration(
                            labelText: _localizations.amount,
                            prefixText: '₹ ',
                          ),
                          validator: (v) {
                            final n = double.tryParse((v ?? '').trim());
                            if (n == null || n <= 0) {
                              return _localizations.enterValidAmount;
                            }
                            if (n > _pendingPayable + 0.009) {
                              return _localizations
                                  .cannotExceedPendingPayable(
                                _pendingPayable.toStringAsFixed(2),
                              );
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _localizations.supplierPaymentMethod,
                          style: TextStyle(
                            fontFamily: 'Literata',
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            color: AppColors.secondaryText(ctx),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final m in const ['Cash', 'UPI', 'Bank'])
                              ChoiceChip(
                                label: Text(m),
                                selected: method == m,
                                onSelected: (_) =>
                                    setSheetState(() => method = m),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: noteCtrl,
                          decoration: InputDecoration(
                            labelText: _localizations.notes,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(_localizations.date),
                          subtitle: Text(
                            DateFormat('dd MMM yyyy').format(date),
                          ),
                          trailing: const Icon(Icons.calendar_today_rounded),
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: date,
                              firstDate: DateTime(2000),
                              lastDate: DateTime.now().add(
                                const Duration(days: 1),
                              ),
                            );
                            if (picked != null) {
                              setSheetState(() => date = picked);
                            }
                          },
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: () async {
                            if (!(formKey.currentState?.validate() ?? false)) {
                              return;
                            }
                            final amount = double.parse(amountCtrl.text.trim());
                            try {
                              await SupplierTransactionOfflineController
                                  .instance
                                  .addPaymentTransaction(
                                supplierId: widget.supplierId,
                                supplierName: widget.supplierName,
                                amount: amount,
                                paymentMethod: method,
                                description: noteCtrl.text.trim().isEmpty
                                    ? null
                                    : noteCtrl.text.trim(),
                                transactionDate: date,
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (mounted) {
                                GlassyToast.show(
                                  context,
                                  _localizations.supplierPaymentRecorded,
                                );
                                await _loadTransactions();
                              }
                            } catch (e) {
                              if (mounted) {
                                GlassyToast.show(
                                  context,
                                  '$e',
                                  isError: true,
                                );
                              }
                            }
                          },
                          child: Text(_localizations.recordSupplierPayment),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    amountCtrl.dispose();
    noteCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold(context),
      body: Column(
        children: [
          AppTopBar(
            title: _localizations.supplierLedger,
            subtitle: widget.supplierName,
            actions: [
              AppTopBar.action(
                icon: Icons.refresh_rounded,
                onTap: _syncAndLoad,
              ),
            ],
          ),
          Expanded(
            child: _isLoading
                ? Center(
                    child: CircularProgressIndicator(
                      color: AppColors.accent(context),
                    ),
                  )
                : PullToRefresh(
                    onRefresh: _syncAndLoad,
                    child: CustomScrollView(
                      physics: AppScrollPhysics.alwaysScrollable(),
                      slivers: [
                        SliverToBoxAdapter(child: _buildSummary()),
                        if (_transactions.isEmpty)
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: _buildEmptyState(),
                          )
                        else
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                            sliver: SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (context, index) =>
                                    _buildRow(_transactions[index]),
                                childCount: _transactions.length,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
          if (!_isLoading) _buildActionBar(),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            _localizations.noSupplierTransactionsYet,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Literata',
              fontWeight: FontWeight.w600,
              fontSize: 15,
              color: AppColors.mutedText(context),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _localizations.supplierLedgerEmptyHint,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Literata',
              fontSize: 13,
              color: AppColors.mutedText(context),
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _showAddPayableSheet,
            icon: const Icon(Icons.add_rounded),
            label: Text(_localizations.addSupplierPayable),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _onRecordPaymentPressed,
            icon: const Icon(Icons.payments_rounded),
            label: Text(_localizations.recordSupplierPayment),
          ),
        ],
      ),
    );
  }

  Widget _buildActionBar() {
    // Empty state already shows both CTAs; keep a compact sticky bar when
    // there is history so actions stay reachable without scrolling up.
    if (_transactions.isEmpty) return const SizedBox.shrink();

    return Material(
      elevation: 6,
      color: AppColors.card(context),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _showAddPayableSheet,
                  icon: const Icon(Icons.add_rounded),
                  label: Text(_localizations.addSupplierPayable),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _onRecordPaymentPressed,
                  icon: const Icon(Icons.payments_rounded),
                  label: Text(_localizations.recordSupplierPayment),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummary() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: _SummaryCard(
              label: _localizations.pendingPayable,
              value: MoneyFormat.rupee(_pendingPayable),
              color: _pendingPayable > 0
                  ? AppTheme.orange
                  : AppColors.accent(context),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _SummaryCard(
              label: _localizations.paidToSupplier,
              value: MoneyFormat.rupee(_totalPaid),
              color: AppColors.accent(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(SupplierTransactionEntity tx) {
    final isPurchase =
        tx.transactionType == SupplierTransactionType.purchaseCreated;
    final isPayment = tx.transactionType == SupplierTransactionType.payment;
    final title = isPurchase
        ? (tx.description ?? _localizations.purchaseEntry)
        : isPayment
            ? _localizations.paymentToSupplier
            : _localizations.adjustment;
    final subtitleParts = <String>[
      DateFormat('dd MMM yyyy').format(tx.transactionDate),
      if (isPayment && (tx.paymentMethod ?? '').isNotEmpty) tx.paymentMethod!,
    ];
    final amountPrefix = isPurchase ? '+' : isPayment ? '−' : '';
    final amountColor = isPurchase
        ? AppTheme.orange
        : isPayment
            ? AppColors.accent(context)
            : AppColors.secondaryText(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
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
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: amountColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isPurchase
                  ? Icons.inventory_2_rounded
                  : isPayment
                      ? Icons.payments_rounded
                      : Icons.tune_rounded,
              color: amountColor,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'Literata',
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: AppColors.accent(context),
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitleParts.join(' · '),
                  style: TextStyle(
                    fontFamily: 'Literata',
                    fontSize: 12,
                    color: AppColors.mutedText(context),
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$amountPrefix${MoneyFormat.rupee(tx.amount)}',
                style: TextStyle(
                  fontFamily: 'Literata',
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: amountColor,
                ),
              ),
              Text(
                '${_localizations.payable}: '
                '${MoneyFormat.rupee(tx.balanceAfter)}',
                style: TextStyle(
                  fontFamily: 'Literata',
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
}

class _SummaryCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SummaryCard({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Literata',
              fontSize: 12,
              color: AppColors.mutedText(context),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Literata',
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Opens the ledger for a supplier map from the list / form.
void openSupplierTransactionsPage(
  BuildContext context, {
  required Map<String, dynamic> supplier,
  bool autoOpenRecordPayment = false,
}) {
  final serverId = (supplier['id'] ?? '').toString();
  final localId = supplier['localId'];
  final supplierId = serverId.isNotEmpty
      ? serverId
      : (localId != null ? 'local_$localId' : '');
  final name =
      '${supplier['firstName'] ?? ''} ${supplier['lastName'] ?? ''}'.trim();
  final pending =
      (supplier['pendingPayable'] as num?)?.toDouble() ?? 0.0;

  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => SupplierTransactionsPage(
        supplierId: supplierId,
        supplierLocalId: localId?.toString() ?? '',
        supplierName: name.isNotEmpty ? name : 'Supplier',
        supplierContact: (supplier['contact'] ?? '').toString(),
        currentPendingPayable: pending,
        autoOpenRecordPayment: autoOpenRecordPayment,
      ),
    ),
  );
}

/// Refresh pending from local DB (after ledger write) for list maps.
Future<double> readSupplierPendingPayable(String supplierKey) {
  return SupplierTransactionOfflineController.instance
      .getPendingPayable(supplierKey);
}

/// Ensure supplier maps from offline controller include pending.
Future<void> ensureSupplierPendingOnMaps(List<Map<String, dynamic>> maps) async {
  final ctrl = SupplierOfflineController.instance;
  final all = await ctrl.getAllSuppliers();
  final byLocal = {for (final s in all) s.id: s};
  final byServer = {
    for (final s in all)
      if (s.serverId != null && s.serverId!.isNotEmpty) s.serverId!: s,
  };
  for (final m in maps) {
    final localId = m['localId'] as int?;
    final id = (m['id'] ?? '').toString();
    final entity = (localId != null ? byLocal[localId] : null) ??
        byServer[id];
    if (entity != null) {
      m['pendingPayable'] = entity.pendingPayable;
    }
  }
}
