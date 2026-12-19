import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/common_widgets/app_pill_button.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/dashboard_refresh_service.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/services/purchase_settings_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/core/utils/money_format.dart';
import 'package:c_billing/core/utils/payment_amount_input.dart';
import 'package:c_billing/core/utils/qty.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_tax_calculator.dart';
import 'package:c_billing/features/inventory_management/presentation/widgets/purchase_supplier_pick_sheet.dart';
import 'package:c_billing/features/purchase_return/data/services/purchase_return_service.dart';
import 'package:c_billing/features/purchase_return/domain/entities/purchase_return.dart';
import 'package:c_billing/features/purchase_return/domain/utils/return_cart_checkout.dart';
import 'package:c_billing/features/purchase_return/domain/utils/return_cart_line.dart';
import 'package:c_billing/features/purchase_return/domain/utils/return_cart_totals.dart';
import 'package:c_billing/features/purchase_return/presentation/widgets/returnable_product_pick_sheet.dart';
import 'package:c_billing/features/shop/data/repositories/shop_repository.dart';
import 'package:c_billing/features/supplier/domain/utils/supplier_ledger_math.dart';
import 'package:c_billing/features/supplier/offline/controllers/supplier_offline_controller.dart';
import 'package:c_billing/features/supplier/offline/controllers/supplier_transaction_offline_controller.dart';

/// Multi-product purchase-return session for one locked supplier.
class ReturnCartSessionPage extends StatefulWidget {
  final PurchaseSupplierPick supplier;

  const ReturnCartSessionPage({super.key, required this.supplier});

  @override
  State<ReturnCartSessionPage> createState() => _ReturnCartSessionPageState();
}

class _ReturnCartSessionPageState extends State<ReturnCartSessionPage> {
  late AppLocalizations _l;
  final List<ReturnCartLine> _lines = [];
  bool _busy = false;

  double get _grand => ReturnCartTotals.returnTotal(_lines);
  double get _sessionCredit => ReturnCartTotals.sessionReturnCredit(
        returnGrandTotal: _grand,
        cartHasLines: _lines.isNotEmpty,
      );

  @override
  void initState() {
    super.initState();
    _l = AppLocalizations(LanguageService.instance.currentLanguage);
  }

  Future<bool> _confirmDiscard() async {
    if (_lines.isEmpty) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_l.returnCartTitle),
        content: Text(_l.discardReturnCartConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(_l.no),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_l.yes),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _addProduct() async {
    final line = await ReturnableProductPickSheet.show(
      context,
      supplierId: widget.supplier.id,
      excludeProductIds: _lines.map((e) => e.productId).toSet(),
    );
    if (line == null || !mounted) return;
    setState(() {
      final idx = _lines.indexWhere((e) => e.productId == line.productId);
      if (idx >= 0) {
        _lines[idx] = line;
      } else {
        _lines.add(line);
      }
    });
  }

  Future<void> _editLineQty(int index) async {
    final line = _lines[index];
    final qty = await showAppFormSheet<double>(
      context: context,
      initialChildSize: 0.42,
      minChildSize: 0.32,
      maxChildSize: 0.65,
      builder: (ctx, scroll) => _EditReturnQtyBody(
        scrollController: scroll,
        localizations: _l,
        productName: line.productName,
        availableQty: line.availableQty,
        initialQty: line.quantity,
      ),
    );
    if (qty == null || !mounted) return;
    final clamped = ReturnCartTotals.clampReturnQty(
      requested: qty,
      availableQty: line.availableQty,
    );
    if (clamped <= 0) {
      setState(() => _lines.removeAt(index));
      return;
    }
    final tax = PurchaseTaxCalculator.calculate(
      quantity: clamped,
      purchasePrice: line.rate,
      cgstPercent: line.cgstPercent,
      sgstPercent: line.sgstPercent,
      isGstApplied: line.cgstPercent > 0 || line.sgstPercent > 0,
    );
    setState(() {
      _lines[index] = line.copyWith(quantity: clamped, amount: tax.totalAmount);
    });
  }

  Future<void> _returnOnly() async {
    if (_lines.isEmpty) {
      GlassyToast.show(
        context,
        _l.yourReturnCartIsEmpty,
        kind: GlassyToastKind.warning,
      );
      return;
    }
    await _commit(updateLedger: false);
  }

  Future<void> _returnAndUpdateLedger() async {
    if (_lines.isEmpty) {
      GlassyToast.show(
        context,
        _l.yourReturnCartIsEmpty,
        kind: GlassyToastKind.warning,
      );
      return;
    }
    final maxCredit = ReturnCartTotals.maxLedgerCredit(
      returnGrandTotal: _grand,
      pendingPayable: widget.supplier.pendingPayable,
    );
    if (maxCredit <= SupplierLedgerMath.epsilon) {
      // Nothing to credit against — process return only.
      await _commit(updateLedger: false);
      return;
    }
    final credit = await _showLedgerCreditSheet(maxCredit: maxCredit);
    if (credit == null || !mounted) return;
    await _commit(updateLedger: true, credit: credit);
  }

  Future<double?> _showLedgerCreditSheet({required double maxCredit}) {
    return showAppFormSheet<double>(
      context: context,
      initialChildSize: 0.48,
      minChildSize: 0.36,
      maxChildSize: 0.75,
      builder: (ctx, scroll) => _LedgerCreditBody(
        scrollController: scroll,
        localizations: _l,
        maxCredit: maxCredit,
      ),
    );
  }

  Future<void> _commit({
    required bool updateLedger,
    double credit = 0,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    final executed = <String>[];
    try {
      var preferExpiryFirst = PurchaseSettingsService.instance.useFefo;
      try {
        final shop = await ShopRepository().getShopDetails();
        preferExpiryFirst = preferExpiryFirst || shop.isPharmacy;
      } catch (_) {}

      final items = _lines
          .map(
            (line) => PurchaseReturnItem(
              id: '',
              productId: line.productId,
              productName: line.productName,
              companyName: line.companyName,
              modelName: line.modelName,
              batchId: line.batchId,
              localBatchId: line.localBatchId,
              quantity: line.quantity,
              rate: line.rate,
              amount: line.amount,
            ),
          )
          .toList();

      final result = await PurchaseReturnService.instance.processReturn(
        supplierId: widget.supplier.id,
        supplierName: widget.supplier.fullName,
        returnDate: DateTime.now(),
        reason: '',
        items: items,
        preferExpiryFirst: preferExpiryFirst,
      );
      if (!result.success || result.purchaseReturn == null) {
        throw Exception(result.errorMessage ?? _l.returnCartProcessed);
      }
      executed.add(ReturnCartCheckout.orderedSteps.first);

      if (updateLedger) {
        final livePending = await _livePendingPayable();
        final creditAmt = ReturnCartTotals.clampLedgerCredit(
          requested: credit,
          returnGrandTotal: _grand,
          pendingPayable: livePending,
        );
        if (creditAmt > SupplierLedgerMath.epsilon) {
          final pret = result.purchaseReturn!;
          final ref = (pret.debitNoteNumber != null &&
                  pret.debitNoteNumber!.trim().isNotEmpty)
              ? pret.debitNoteNumber!.trim()
              : pret.id;
          await SupplierTransactionOfflineController.instance
              .addPurchaseReturnCreditTransaction(
            supplierId: widget.supplier.id,
            supplierName: widget.supplier.fullName,
            amount: creditAmt,
            returnReferenceId: ref,
            description: _l.purchaseReturnCreditEntry,
          );
          executed.add(ReturnCartCheckout.orderedSteps[1]);
        }
      }

      assert(ReturnCartCheckout.creditAfterProcessReturn(executed));

      DashboardRefreshService.instance.notifyInventoryTransactionChanged(
        includeSupplier: true,
      );

      if (!mounted) return;
      GlassyToast.show(
        context,
        updateLedger &&
                executed.contains('addPurchaseReturnCreditTransaction')
            ? _l.returnCartProcessedWithLedger
            : _l.returnCartProcessed,
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        GlassyToast.show(
          context,
          GlassyToastStyle.userFacingMessage(
            e,
            fallback: _l.returnCartProcessed,
          ),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<double> _livePendingPayable() async {
    try {
      final all = await SupplierOfflineController.instance.getAllSuppliers();
      for (final s in all) {
        final sid = (s.serverId != null && s.serverId!.isNotEmpty)
            ? s.serverId!
            : 'local_${s.id}';
        if (sid == widget.supplier.id ||
            'local_${s.id}' == widget.supplier.id ||
            (s.serverId != null && s.serverId == widget.supplier.id)) {
          return s.pendingPayable;
        }
      }
    } catch (_) {}
    return widget.supplier.pendingPayable;
  }

  Color _pendingAccent(BuildContext context) {
    return AppColors.isDark(context)
        ? const Color(0xFFD4A574)
        : const Color(0xFFB87333);
  }

  String _supplierInitials() {
    final parts = widget.supplier.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      final w = parts.first;
      return w.substring(0, w.length >= 2 ? 2 : 1).toUpperCase();
    }
    return ('${parts.first[0]}${parts.last[0]}').toUpperCase();
  }

  String _supplierDisplayName() {
    final raw = widget.supplier.fullName.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (raw.isEmpty) return raw;
    return raw.split(' ').map((w) {
      if (w.isEmpty) return w;
      final lower = w.toLowerCase();
      return '${lower[0].toUpperCase()}${lower.substring(1)}';
    }).join(' ');
  }

  Future<void> _onBack() async {
    final nav = Navigator.of(context);
    if (await _confirmDiscard() && mounted) {
      nav.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    const headerBody = 56.0;
    const cardOverlap = 20.0;
    const supplierCardHeight = 88.0;

    return PopScope(
      canPop: _lines.isEmpty,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        await _onBack();
      },
      child: Scaffold(
        backgroundColor: AppColors.scaffold(context),
        body: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                _buildGreenHeader(
                  context,
                  topInset: topInset,
                  headerBody: headerBody,
                  bottomPad: cardOverlap,
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  top: topInset + headerBody + cardOverlap - 8,
                  child: _buildSupplierCard(context),
                ),
              ],
            ),
            SizedBox(height: supplierCardHeight - cardOverlap + 8),
            Expanded(
              child: Stack(
                children: [
                  if (_lines.isEmpty)
                    Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                        child: _buildEmptyState(context),
                      ),
                    )
                  else
                    ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                      children: [
                        ...List.generate(_lines.length, (i) {
                          return Padding(
                            padding: EdgeInsets.only(
                              bottom: i == _lines.length - 1 ? 0 : 8,
                            ),
                            child: _buildLineCard(context, i),
                          );
                        }),
                      ],
                    ),
                  Positioned(
                    right: 16,
                    bottom: 16,
                    child: _buildGlassyAddFab(context),
                  ),
                ],
              ),
            ),
            _buildFooter(context),
          ],
        ),
      ),
    );
  }

  Widget _buildGreenHeader(
    BuildContext context, {
    required double topInset,
    required double headerBody,
    required double bottomPad,
  }) {
    final action = AppColors.action(context);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.only(top: topInset, bottom: bottomPad),
      decoration: BoxDecoration(
        color: action,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: SizedBox(
        height: headerBody,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Material(
                color: AppTheme.white.withValues(alpha: 0.16),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _busy ? null : _onBack,
                  child: const SizedBox(
                    width: 40,
                    height: 40,
                    child: Icon(
                      Icons.arrow_back_rounded,
                      color: AppTheme.white,
                      size: 22,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _l.returnCartTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Literata',
                    fontWeight: FontWeight.w800,
                    fontSize: 20,
                    color: AppTheme.white,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _l.cartItemsBadge(_lines.length),
                  style: const TextStyle(
                    fontFamily: 'Literata',
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: AppTheme.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSupplierCard(BuildContext context) {
    final action = AppColors.action(context);
    final pending = _pendingAccent(context);
    final isDark = AppColors.isDark(context);
    return Material(
      color: AppColors.card(context),
      elevation: 0,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        decoration: BoxDecoration(
          color: AppColors.card(context),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border(context)),
          boxShadow: [
            BoxShadow(
              color: AppTheme.black.withValues(alpha: isDark ? 0.35 : 0.08),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: action.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Text(
                _supplierInitials(),
                style: TextStyle(
                  fontFamily: 'Literata',
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  color: action,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _supplierDisplayName(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Literata',
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: AppColors.primaryText(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _l.supplier,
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
                  _l.pendingPayable,
                  style: TextStyle(
                    fontFamily: 'Literata',
                    fontSize: 11,
                    color: AppColors.mutedText(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  MoneyFormat.rupee(widget.supplier.pendingPayable),
                  style: TextStyle(
                    fontFamily: 'Literata',
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: pending,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final action = AppColors.action(context);
    return CustomPaint(
      painter: _DashedRoundedRectPainter(
        color: action.withValues(alpha: 0.35),
        radius: 18,
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(24, 36, 24, 36),
        decoration: BoxDecoration(
          color: AppColors.card(context).withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 78,
              height: 78,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: action.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.undo_rounded,
                      size: 34,
                      color: action,
                    ),
                  ),
                  Positioned(
                    right: 4,
                    top: 4,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: action,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.card(context),
                          width: 2,
                        ),
                      ),
                      child: const Icon(
                        Icons.add_rounded,
                        size: 14,
                        color: AppTheme.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text(
              _l.yourReturnCartIsEmpty,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Literata',
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.primaryText(context),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _l.returnCartEmptyForSupplier(_supplierDisplayName()),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Literata',
                fontSize: 13,
                height: 1.35,
                color: AppColors.mutedText(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLineCard(BuildContext context, int index) {
    final line = _lines[index];
    final qtyLabel = Qty.formatDisplay(line.quantity);
    final action = AppColors.action(context);
    return Material(
      color: AppColors.card(context),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: _busy ? null : () => _editLineQty(index),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border(context)),
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: action.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${index + 1}',
                  style: TextStyle(
                    fontFamily: 'Literata',
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: action,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        line.productName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Literata',
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: AppColors.primaryText(context),
                        ),
                      ),
                    ),
                    Text(
                      '  ·  $qtyLabel',
                      style: TextStyle(
                        fontFamily: 'Literata',
                        fontSize: 12,
                        color: AppColors.mutedText(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                MoneyFormat.rupee(line.amount),
                style: TextStyle(
                  fontFamily: 'Literata',
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: AppColors.primaryText(context),
                ),
              ),
              IconButton(
                tooltip: _l.cancel,
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                icon: Icon(
                  Icons.close_rounded,
                  size: 20,
                  color: AppColors.mutedText(context),
                ),
                onPressed: _busy
                    ? null
                    : () => setState(() => _lines.removeAt(index)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGlassyAddFab(BuildContext context) {
    final action = AppColors.action(context);
    final isDark = AppColors.isDark(context);
    const size = 58.0;
    return Tooltip(
      message: _l.addProductToReturn,
      child: Material(
        color: AppTheme.transparent,
        child: InkWell(
          onTap: _busy ? null : _addProduct,
          customBorder: const CircleBorder(),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppTheme.black.withValues(alpha: isDark ? 0.35 : 0.12),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipOval(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: action.withValues(alpha: 0.45),
                      width: 1.4,
                    ),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        AppTheme.white.withValues(alpha: isDark ? 0.22 : 0.48),
                        action.withValues(alpha: isDark ? 0.16 : 0.18),
                      ],
                    ),
                  ),
                  child: Icon(
                    Icons.add_rounded,
                    size: 30,
                    color: isDark ? AppTheme.white : action,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final pending = _pendingAccent(context);
    final action = AppColors.action(context);
    final empty = _lines.isEmpty;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: isDark ? 0.35 : 0.06),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _moneyRow(_l.returnCartTotal, _sessionCredit),
            const SizedBox(height: 6),
            _moneyRow(
              _l.previousPendingPayable,
              widget.supplier.pendingPayable,
              amountColor: pending,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: CustomPaint(
                painter: _DottedDividerPainter(
                  color: AppColors.border(context),
                ),
                child: const SizedBox(width: double.infinity, height: 1),
              ),
            ),
            LayoutBuilder(
              builder: (context, constraints) {
                final returnOnly = _OutlinedReturnButton(
                  label: _l.returnOnly,
                  loading: _busy,
                  onPressed: _busy || empty ? null : _returnOnly,
                  color: action,
                );
                final withLedger = AppPillButton(
                  label: _l.returnAndUpdateLedger,
                  icon: Icons.account_balance_wallet_rounded,
                  expanded: true,
                  loading: _busy,
                  onPressed: _busy || empty ? null : _returnAndUpdateLedger,
                );
                if (constraints.maxWidth < 340) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      withLedger,
                      const SizedBox(height: 8),
                      returnOnly,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: returnOnly),
                    const SizedBox(width: 10),
                    Expanded(child: withLedger),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _moneyRow(
    String label,
    double amount, {
    Color? amountColor,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Literata',
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppColors.mutedText(context),
            ),
          ),
        ),
        Text(
          MoneyFormat.rupee(amount),
          style: TextStyle(
            fontFamily: 'Literata',
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: amountColor ?? AppColors.primaryText(context),
          ),
        ),
      ],
    );
  }
}

class _OutlinedReturnButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final Color color;

  const _OutlinedReturnButton({
    required this.label,
    required this.color,
    this.onPressed,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: enabled ? onPressed : null,
        icon: loading
            ? SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: color,
                ),
              )
            : Icon(Icons.undo_rounded, size: 18, color: color),
        label: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'Literata',
            fontWeight: FontWeight.w800,
            fontSize: 14,
            color: enabled ? color : AppColors.mutedText(context),
          ),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide(
            color: enabled ? color : AppColors.border(context),
            width: 1.5,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
        ),
      ),
    );
  }
}

class _DottedDividerPainter extends CustomPainter {
  final Color color;
  const _DottedDividerPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    const dash = 4.0;
    const gap = 3.0;
    var x = 0.0;
    final y = size.height / 2;
    while (x < size.width) {
      canvas.drawLine(Offset(x, y), Offset(x + dash, y), paint);
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _DottedDividerPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _DashedRoundedRectPainter extends CustomPainter {
  final Color color;
  final double radius;
  const _DashedRoundedRectPainter({
    required this.color,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0.7, 0.7, size.width - 1.4, size.height - 1.4),
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      const dash = 6.0;
      const gap = 4.0;
      while (distance < metric.length) {
        final next = (distance + dash).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRoundedRectPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}

class _EditReturnQtyBody extends StatefulWidget {
  final ScrollController scrollController;
  final AppLocalizations localizations;
  final String productName;
  final double availableQty;
  final double initialQty;

  const _EditReturnQtyBody({
    required this.scrollController,
    required this.localizations,
    required this.productName,
    required this.availableQty,
    required this.initialQty,
  });

  @override
  State<_EditReturnQtyBody> createState() => _EditReturnQtyBodyState();
}

class _EditReturnQtyBodyState extends State<_EditReturnQtyBody> {
  late final TextEditingController _qtyCtrl;

  @override
  void initState() {
    super.initState();
    final q = widget.initialQty;
    _qtyCtrl = TextEditingController(
      text: q == q.roundToDouble()
          ? q.toInt().toString()
          : Qty.formatDisplay(q),
    );
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.localizations;
    return AppFormSheetScaffold(
      scrollController: widget.scrollController,
      icon: Icons.edit_rounded,
      title: widget.productName,
      subtitle:
          '${l.availableToReturn}: ${Qty.formatDisplay(widget.availableQty)}',
      onClose: () => Navigator.pop(context),
      footer: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: AppPillButton(
          label: l.returnQty,
          icon: Icons.check_rounded,
          expanded: true,
          onPressed: () {
            final raw = Qty.tryParse(_qtyCtrl.text) ?? 0;
            Navigator.pop(
              context,
              ReturnCartTotals.clampReturnQty(
                requested: raw,
                availableQty: widget.availableQty,
              ),
            );
          },
        ),
      ),
      body: AppFormSectionCard(
        children: [
          TextField(
            controller: _qtyCtrl,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(
              fontFamily: 'Literata',
              fontWeight: FontWeight.w700,
              fontSize: 18,
            ),
            decoration: InputDecoration(
              labelText: l.returnQty,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LedgerCreditBody extends StatefulWidget {
  final ScrollController scrollController;
  final AppLocalizations localizations;
  final double maxCredit;

  const _LedgerCreditBody({
    required this.scrollController,
    required this.localizations,
    required this.maxCredit,
  });

  @override
  State<_LedgerCreditBody> createState() => _LedgerCreditBodyState();
}

class _LedgerCreditBodyState extends State<_LedgerCreditBody> {
  late final TextEditingController _amountCtrl;
  bool _amountExceeded = false;

  @override
  void initState() {
    super.initState();
    _amountCtrl = TextEditingController(
      text: MoneyFormat.amount(widget.maxCredit),
    );
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  void _onAmountChanged(String value) {
    final result = PaymentAmountInput.liveClamp(
      rawText: value,
      maxAmount: widget.maxCredit,
    );
    if (result.exceeded && result.cappedDisplayText != null) {
      _amountCtrl.value = TextEditingValue(
        text: result.cappedDisplayText!,
        selection: TextSelection.collapsed(
          offset: result.cappedDisplayText!.length,
        ),
      );
    }
    setState(() => _amountExceeded = result.exceeded);
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.localizations;
    return AppFormSheetScaffold(
      scrollController: widget.scrollController,
      icon: Icons.account_balance_wallet_rounded,
      title: l.updateSupplierLedger,
      subtitle: '${l.ledgerCreditAmount}: ${MoneyFormat.rupee(widget.maxCredit)}',
      onClose: () => Navigator.pop(context),
      footer: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: AppPillButton(
          label: l.returnAndUpdateLedger,
          icon: Icons.check_circle_rounded,
          expanded: true,
          onPressed: () {
            final raw = PaymentAmountInput.tryParse(_amountCtrl.text) ?? 0;
            final amount = PaymentAmountInput.clampPaymentAmount(
              requested: raw,
              maxAmount: widget.maxCredit,
            );
            Navigator.pop(context, amount);
          },
        ),
      ),
      body: AppFormSectionCard(
        children: [
          TextField(
            controller: _amountCtrl,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(
              fontFamily: 'Literata',
              fontWeight: FontWeight.w700,
              fontSize: 18,
            ),
            decoration: InputDecoration(
              labelText: l.ledgerCreditAmount,
              prefixText: '₹ ',
              helperText: _amountExceeded
                  ? l.cannotExceedMax(MoneyFormat.amount(widget.maxCredit))
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onChanged: _onAmountChanged,
          ),
        ],
      ),
    );
  }
}
