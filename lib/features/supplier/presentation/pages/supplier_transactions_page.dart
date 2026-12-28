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
import 'package:c_billing/core/utils/payment_amount_input.dart';
import 'package:flutter/material.dart';
import 'package:c_billing/core/utils/app_text_case.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../domain/utils/supplier_ledger_math.dart';
import '../../offline/controllers/supplier_offline_controller.dart';
import '../../offline/controllers/supplier_transaction_offline_controller.dart';
import '../../offline/entities/supplier_transaction_entity.dart';

final _rowDateFormat = DateFormat('dd MMM yyyy');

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
      GlassyToast.show(context, _localizations.addPayableFirst, kind: GlassyToastKind.warning);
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
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                            color: AppColors.accent(ctx),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _localizations.supplierLedgerEmptyHint,
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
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
                          textCapitalization: TextCapitalization.sentences,
                          inputFormatters: AppTextCase.formatters(
                            TextCapitalization.sentences,
                          ),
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
                        SizedBox(
                          height: 48,
                          child: FilledButton.icon(
                            onPressed: () async {
                              if (!(formKey.currentState?.validate() ??
                                  false)) {
                                return;
                              }
                              final amount =
                                  double.parse(amountCtrl.text.trim());
                              final note = noteCtrl.text.trim();
                              final ref =
                                  SupplierLedgerMath.manualPayableReference(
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
                            icon: const Icon(Icons.add_rounded, size: 20),
                            label: Text(
                              _localizations.addSupplierPayable,
                              style: const AppTextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.action(ctx),
                              foregroundColor: AppTheme.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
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
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                            color: AppColors.accent(ctx),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_localizations.pendingPayable}: '
                          '${MoneyFormat.rupee(_pendingPayable)}',
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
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
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onChanged: (value) {
                            final result = PaymentAmountInput.liveClamp(
                              rawText: value,
                              maxAmount: _pendingPayable,
                            );
                            if (result.exceeded &&
                                result.cappedDisplayText != null) {
                              amountCtrl.value = TextEditingValue(
                                text: result.cappedDisplayText!,
                                selection: TextSelection.collapsed(
                                  offset: result.cappedDisplayText!.length,
                                ),
                              );
                            }
                            setSheetState(() {});
                          },
                          validator: (v) {
                            final n = PaymentAmountInput.tryParse(v ?? '');
                            if (n == null || n <= 0) {
                              return _localizations.enterValidAmount;
                            }
                            if (PaymentAmountInput.exceeds(
                              requested: n,
                              maxAmount: _pendingPayable,
                            )) {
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
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            color: AppColors.secondaryText(ctx),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final m in const ['Cash', 'UPI', 'Bank'])
                              _PaymentMethodChip(
                                label: m,
                                selected: method == m,
                                onTap: () =>
                                    setSheetState(() => method = m),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: noteCtrl,
                          textCapitalization: TextCapitalization.sentences,
                          inputFormatters: AppTextCase.formatters(
                            TextCapitalization.sentences,
                          ),
                          decoration: InputDecoration(
                            labelText: _localizations.notes,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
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
                        SizedBox(
                          height: 48,
                          child: FilledButton.icon(
                            onPressed: () async {
                              if (!(formKey.currentState?.validate() ??
                                  false)) {
                                return;
                              }
                              final amount =
                                  PaymentAmountInput.clampPaymentAmount(
                                requested:
                                    PaymentAmountInput.tryParse(
                                          amountCtrl.text,
                                        ) ??
                                        0,
                                maxAmount: _pendingPayable,
                              );
                              if (amount <= 0) return;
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
                            icon: const Icon(Icons.payments_rounded, size: 20),
                            label: Text(
                              _localizations.recordSupplierPayment,
                              style: const AppTextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.action(ctx),
                              foregroundColor: AppTheme.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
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
          _buildHeader(),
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
                        SliverToBoxAdapter(child: RepaintBoundary(child: _buildSummary())),
                        if (_transactions.isEmpty)
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: _buildEmptyState(),
                          )
                        else ...[
                          SliverToBoxAdapter(
                            child: RepaintBoundary(child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                              child: Text(
                                _localizations.supplierLedger,
                                style: AppTextStyle(
                                  fontFamily: 'Poppins',
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  letterSpacing: 0.4,
                                  color: AppColors.mutedText(context),
                                ),
                              ),
                            )),
                          ),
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
                      ],
                    ),
                  ),
          ),
          if (!_isLoading) _buildActionBar(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    final initials = widget.supplierName.isNotEmpty
        ? widget.supplierName[0].toUpperCase()
        : 'S';
    return Column(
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
                          widget.supplierName,
                          style: const AppTextStyle(
                            color: AppTheme.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'Poppins',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (widget.supplierContact.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Icon(
                                Icons.phone_rounded,
                                size: 12,
                                color: AppTheme.white.withValues(alpha: 0.7),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                widget.supplierContact,
                                style: AppTextStyle(
                                  color: AppTheme.white.withValues(alpha: 0.78),
                                  fontSize: 12,
                                  fontFamily: 'Poppins',
                                ),
                              ),
                            ],
                          ),
                        ],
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

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 8, 32, 24),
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
            const SizedBox(height: 20),
            Text(
              _localizations.noSupplierTransactionsYet,
              textAlign: TextAlign.center,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w600,
                fontSize: 18,
                color: AppColors.accent(context),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _localizations.supplierLedgerEmptyHint,
              textAlign: TextAlign.center,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                color: AppColors.mutedText(context),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: _showAddPayableSheet,
                icon: const Icon(Icons.add_rounded, size: 20),
                label: Text(
                  _localizations.addSupplierPayable,
                  style: const AppTextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w600,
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
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton.icon(
                onPressed: _onRecordPaymentPressed,
                icon: const Icon(Icons.payments_rounded, size: 20),
                label: Text(
                  _localizations.recordSupplierPayment,
                  style: const AppTextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.actionBright(context),
                  side: BorderSide(color: AppColors.border(context)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionBar() {
    // Empty state already shows both CTAs; keep a compact sticky bar when
    // there is history so actions stay reachable without scrolling up.
    if (_transactions.isEmpty) return const SizedBox.shrink();

    return Material(
      elevation: 8,
      color: AppColors.card(context),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: _showAddPayableSheet,
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: Text(
                      _localizations.addSupplierPayable,
                      style: const AppTextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.actionBright(context),
                      side: BorderSide(color: AppColors.border(context)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: _onRecordPaymentPressed,
                    icon: const Icon(Icons.payments_rounded, size: 20),
                    label: Text(
                      _localizations.recordSupplierPayment,
                      style: const AppTextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w600,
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
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummary() {
    final pendingColor =
        _pendingPayable > 0 ? AppTheme.toneRose : AppTheme.green;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: _SummaryCard(
              icon: Icons.schedule_rounded,
              label: _localizations.pendingPayable,
              value: MoneyFormat.rupee(_pendingPayable),
              color: pendingColor,
              iconBackground: pendingColor.withValues(alpha: 0.1),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _SummaryCard(
              icon: Icons.arrow_upward_rounded,
              label: _localizations.paidToSupplier,
              value: MoneyFormat.rupee(_totalPaid),
              color: AppTheme.green,
              iconBackground: AppTheme.green.withValues(alpha: 0.1),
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
    final isReturnCredit =
        tx.transactionType == SupplierTransactionType.purchaseReturnCredit;
    final title = isPurchase
        ? (tx.description ?? _localizations.purchaseEntry)
        : isPayment
            ? _localizations.paymentToSupplier
            : isReturnCredit
                ? (tx.description ?? _localizations.purchaseReturnCreditEntry)
                : _localizations.adjustment;
    final subtitleParts = <String>[
      _rowDateFormat.format(tx.transactionDate),
    ];
    final amountPrefix =
        isPurchase ? '+' : (isPayment || isReturnCredit) ? '−' : '';
    final amountColor = isPurchase
        ? AppTheme.orange
        : (isPayment || isReturnCredit)
            ? AppTheme.green
            : AppColors.secondaryText(context);
    final isDark = AppColors.isDark(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border(context)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: isDark ? 0.18 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: amountColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isPurchase
                    ? Icons.inventory_2_rounded
                    : isPayment
                        ? Icons.arrow_upward_rounded
                        : Icons.tune_rounded,
                color: amountColor,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: AppColors.primaryText(context),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitleParts.join(' · '),
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      color: AppColors.mutedText(context),
                    ),
                  ),
                  if (isPayment && (tx.paymentMethod ?? '').isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.accentSoft(context, 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        tx.paymentMethod!,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.actionBright(context),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$amountPrefix${MoneyFormat.rupee(tx.amount)}',
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: amountColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${_localizations.payable}: '
                  '${MoneyFormat.rupee(tx.balanceAfter)}',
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
      ),
    );
  }
}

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
      padding: const EdgeInsets.all(16),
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
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: color,
                    fontFamily: 'Poppins',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: AppTextStyle(
                    fontSize: 12,
                    color: AppColors.mutedText(context),
                    fontFamily: 'Poppins',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentMethodChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PaymentMethodChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.selectedFill(context)
              : AppColors.card(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? AppColors.selectedFill(context)
                : AppColors.border(context),
          ),
        ),
        child: Text(
          label,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontWeight: FontWeight.w600,
            fontSize: 13,
            color: selected
                ? AppColors.selectedOnFill(context)
                : AppColors.secondaryText(context),
          ),
        ),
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
