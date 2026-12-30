import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/common_widgets/app_pill_button.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/core/services/purchase_settings_service.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/dashboard_refresh_service.dart';
import 'package:c_billing/core/services/inventory_integration_service.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/core/utils/money_format.dart';
import 'package:c_billing/core/utils/payment_amount_input.dart';
import 'package:c_billing/core/utils/product_id_matching.dart';
import 'package:c_billing/core/utils/qty.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_cart_checkout.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_cart_line.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_cart_totals.dart';
import 'package:c_billing/features/inventory_management/presentation/pages/purchase_page.dart';
import 'package:c_billing/features/inventory_management/presentation/widgets/purchase_supplier_pick_sheet.dart';
import 'package:c_billing/features/product/data/services/product_sync_service.dart';
import 'package:c_billing/features/product/offline/controllers/product_offline_controller.dart';
import 'package:c_billing/features/inventory_management/data/services/purchase_batch_sync_service.dart';
import 'package:c_billing/features/inventory_management/data/services/purchase_sync_service.dart';
import 'package:c_billing/features/supplier/domain/utils/supplier_ledger_math.dart';
import 'package:c_billing/features/supplier/offline/controllers/supplier_offline_controller.dart';
import 'package:c_billing/features/supplier/offline/controllers/supplier_transaction_offline_controller.dart';
import 'package:c_billing/core/ui/app_motion.dart';

/// Multi-product purchase session for one locked supplier.
class PurchaseCartSessionPage extends StatefulWidget {
  final PurchaseSupplierPick supplier;

  const PurchaseCartSessionPage({super.key, required this.supplier});

  @override
  State<PurchaseCartSessionPage> createState() =>
      _PurchaseCartSessionPageState();
}

class _PurchaseCartSessionPageState extends State<PurchaseCartSessionPage> {
  late AppLocalizations _l;
  final List<PurchaseCartLine> _lines = [];
  bool _busy = false;

  double get _grand => PurchaseCartTotals.grandTotal(_lines);
  /// Empty cart shows ₹0 amount due; with lines = previous pending + cart total.
  double get _due => PurchaseCartTotals.sessionAmountDue(
        previousPendingPayable: widget.supplier.pendingPayable,
        cartGrandTotal: _grand,
        cartHasLines: _lines.isNotEmpty,
      );

  @override
  void initState() {
    super.initState();
    _l = AppLocalizations(LanguageService.instance.currentLanguage);
  }

  Future<bool> _confirmDiscard() async {
    if (_lines.isEmpty) return true;
    final ok = await showAppDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_l.purchaseCartTitle),
        content: Text(_l.discardCartConfirm),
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
    final locked = widget.supplier.toLockedSupplierMap();
    // Full purchase form (same fields as Add Purchase) in cartLineMode —
    // pops a PurchaseCartLine without writing stock/ledger yet.
    final line = await showAppPage<PurchaseCartLine>(
      context,
      PurchasePage(
        cartLineMode: true,
        lockedSupplier: locked,
      ),
    );
    if (line == null || !mounted) return;
    // One product's stock can only be counted in one unit.
    for (final other in _lines) {
      if (other.productId == line.productId &&
          (line.purchaseLink != null || other.purchaseLink != null) &&
          !PurchaseSettingsService.unitNamesMatch(other.unit, line.unit)) {
        GlassyToast.show(
          context,
          _l.soldUnitStockMismatch(
            Qty.formatDisplay(other.quantity),
            other.unit,
            line.unit,
          ),
          kind: GlassyToastKind.warning,
        );
        return;
      }
    }
    setState(() => _lines.add(line));
  }

  Future<void> _payAndSave() async {
    if (_lines.isEmpty) {
      GlassyToast.show(context, _l.cartEmptyHint, kind: GlassyToastKind.warning);
      return;
    }
    final paid = await _showPaymentSheet(defaultAmount: _due);
    if (paid == null || !mounted) return;
    await _commit(
      paymentAmount: paid.amount,
      paymentMethod: paid.method,
    );
  }

  Future<void> _saveOnCredit() async {
    if (_lines.isEmpty) {
      GlassyToast.show(context, _l.cartEmptyHint, kind: GlassyToastKind.warning);
      return;
    }
    await _commit(paymentAmount: 0, paymentMethod: 'Cash');
  }

  Future<_PayResult?> _showPaymentSheet({required double defaultAmount}) {
    return showAppFormSheet<_PayResult>(
      context: context,
      initialChildSize: 0.58,
      minChildSize: 0.4,
      maxChildSize: 0.88,
      builder: (ctx, scroll) => _PurchaseCartPaymentBody(
        scrollController: scroll,
        localizations: _l,
        amountDue: defaultAmount,
      ),
    );
  }

  Future<void> _commit({
    required double paymentAmount,
    required String paymentMethod,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    final executed = <String>[];
    try {
      // (1) processPurchase per line — each posts supplier payable.
      for (final line in List<PurchaseCartLine>.from(_lines)) {
        final result =
            await InventoryIntegrationService.instance.processPurchase(
          productId: line.productId,
          productName: line.productName,
          supplierId: widget.supplier.id,
          supplierName: widget.supplier.fullName,
          companyId: line.companyId,
          companyName: line.companyName,
          modelName: line.modelName,
          category: line.category,
          quantity: line.quantity,
          unit: line.unit,
          purchasePrice: line.purchasePrice,
          salesPrice: line.salesPrice,
          batchNumber: line.batchNumber,
          productionDate: line.productionDate,
          expiryDate: line.expiryDate,
          warrantyMonths: line.warrantyMonths,
          notes: line.notes,
          isGstApplied: line.isGstApplied,
          isInterstate: line.isInterstate,
          cgstPercent: line.cgstPercent,
          sgstPercent: line.sgstPercent,
          gstMode: line.gstMode,
          hsnCode: line.hsnCode,
          supplierGstin: widget.supplier.gstNumber,
          claimItc: line.claimItc,
          taxSnapshot: line.taxSnapshot,
        );
        if (!result.success) {
          throw Exception(
            result.errorMessage ?? _l.purchaseProcessingFailed,
          );
        }
        await _applyProductSideEffects(line);
      }
      executed.add(PurchaseCartCheckout.orderedSteps.first);

      PurchaseSyncService.instance.syncNow();
      PurchaseBatchSyncService.instance.syncNow();
      ProductSyncService.instance.syncNow();

      // (2) payment against updated pending (old + new lines).
      final livePending = await _livePendingPayable();
      final pay = PurchaseCartTotals.clampPaymentAmount(
        requested: paymentAmount,
        amountDue: livePending,
      );
      if (pay > SupplierLedgerMath.epsilon &&
          SupplierLedgerMath.canRecordPayment(
            pendingPayable: livePending,
            paymentAmount: pay,
          )) {
        await SupplierTransactionOfflineController.instance
            .addPaymentTransaction(
          supplierId: widget.supplier.id,
          supplierName: widget.supplier.fullName,
          amount: pay,
          paymentMethod: paymentMethod,
          description: 'Purchase cart payment',
        );
        executed.add(PurchaseCartCheckout.orderedSteps[1]);
      }

      assert(PurchaseCartCheckout.paymentAfterPurchases(executed));

      DashboardRefreshService.instance.notifyDataChanged(
        DataChangeType.purchase,
      );
      DashboardRefreshService.instance.notifyDataChanged(
        DataChangeType.product,
      );
      DashboardRefreshService.instance.notifyDataChanged(
        DataChangeType.supplier,
      );

      if (!mounted) return;
      GlassyToast.show(
        context,
        pay > SupplierLedgerMath.epsilon
            ? _l.purchaseCartPaidSaved
            : _l.purchaseCartSaved,
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        GlassyToast.show(
          context,
          GlassyToastStyle.userFacingMessage(
            e,
            fallback: _l.purchaseProcessingFailed,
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
    return _due;
  }

  Future<void> _applyProductSideEffects(PurchaseCartLine line) async {
    try {
      final localId = parseLocalProductId(line.productId);
      final existing = localId != null
          ? await ProductOfflineController.instance.getProductById(localId)
          : await ProductOfflineController.instance
              .getProductByServerId(line.productId);
      if (existing == null) return;
      final hasPack = line.packUnit != null &&
          line.packUnit!.trim().isNotEmpty &&
          (line.unitsPerPack ?? 0) > 1;
      if (hasPack) {
        await ProductOfflineController.instance.updateProduct(
          id: existing.id,
          purchasePrice: line.purchasePrice,
          salesPrice: line.salesPrice,
          unit: line.unit,
          packUnit: line.packUnit,
          unitsPerPack: line.unitsPerPack,
          packSalesPrice: line.packSalesPrice,
          innerUnit: line.innerUnit,
          innerUnitsPerPack: line.innerUnitsPerPack,
          baseQtyPerInner: line.baseQtyPerInner,
          storageLocation: line.storageLocation,
          customFieldsJson: line.customFieldsJson,
          unitLevels: line.unitLevels,
          defaultSalesUnit: line.defaultSalesUnit,
          purchaseLink: line.purchaseLink,
          updateVariantFields: true,
          packFieldsOnly: true,
          updateStorageLocation: true,
        );
      } else {
        await ProductOfflineController.instance.updateProduct(
          id: existing.id,
          unit: line.purchaseLink == null ? null : line.unit,
          salesPrice:
              line.purchaseLink != null &&
                  !PurchaseSettingsService.unitNamesMatch(
                    existing.unit ?? '',
                    line.unit,
                  )
              ? line.salesPrice
              : null,
          purchaseLink: line.purchaseLink,
          customFieldsJson: line.customFieldsJson,
          storageLocation: line.storageLocation,
          updateStorageLocation: true,
        );
      }
    } catch (e) {
      debugPrint('[PurchaseCart] product side-effects: $e');
    }
  }


  /// Warm copper for pending amounts (light + dark readable; not purple).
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

  /// Display name like the mockup (Mahesh Mane), not forced ALL CAPS.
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
    // Keep title + badge fully visible; supplier card only peeks into green.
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
            // Reserve space for the overhanging supplier card.
            SizedBox(height: supplierCardHeight - cardOverlap + 8),
            Expanded(
              child: Stack(
                children: [
                  if (_lines.isEmpty)
                    // Vertically center empty illustration (no in-body CTA —
                    // glassy floating + FAB is the only add control).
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
                  _l.purchaseCartTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const AppTextStyle(
                    fontFamily: 'Poppins',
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
                  style: const AppTextStyle(
                    fontFamily: 'Poppins',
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
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  color: AppColors.actionBright(context),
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
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: AppColors.primaryText(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _l.supplier,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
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
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    color: AppColors.mutedText(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  MoneyFormat.rupee(widget.supplier.pendingPayable),
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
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
                      Icons.shopping_cart_outlined,
                      size: 34,
                      color: AppColors.actionBright(context),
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
              _l.yourCartIsEmpty,
              textAlign: TextAlign.center,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.primaryText(context),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _l.cartEmptyForSupplier(_supplierDisplayName()),
              textAlign: TextAlign.center,
              style: AppTextStyle(
                fontFamily: 'Poppins',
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
    final qtyLabel =
        '${Qty.formatDisplay(line.displayQty)} ${line.displayUnit}';
    final action = AppColors.action(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      decoration: BoxDecoration(
        color: AppColors.card(context),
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
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: AppColors.actionBright(context),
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
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: AppColors.primaryText(context),
                    ),
                  ),
                ),
                Text(
                  '  ·  $qtyLabel',
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    color: AppColors.mutedText(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            MoneyFormat.rupee(line.lineTotal),
            style: AppTextStyle(
              fontFamily: 'Poppins',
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
    );
  }

  /// Circular glassy + FAB — translucent so footer / lines show underneath.
  Widget _buildGlassyAddFab(BuildContext context) {
    final action = AppColors.action(context);
    final isDark = AppColors.isDark(context);
    const size = 58.0;
    return Tooltip(
      message: _l.addProductToCart,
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
                    color: isDark ? AppTheme.white : AppColors.actionBright(context),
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
            _moneyRow(_l.cartGrandTotal, _grand),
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
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _l.amountDue,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryText(context),
                        ),
                      ),
                      if (!empty) ...[
                        const SizedBox(height: 2),
                        Text(
                          _l.amountDueBreakdown,
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 11,
                            color: AppColors.mutedText(context),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Text(
                  MoneyFormat.rupee(_due),
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: empty
                        ? AppColors.mutedText(context)
                        : AppColors.primaryText(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final credit = _OutlinedCreditButton(
                  label: _l.saveOnCredit,
                  loading: _busy,
                  onPressed: _busy || empty ? null : _saveOnCredit,
                  color: action,
                );
                final pay = AppPillButton(
                  label: _l.payAndSave,
                  icon: Icons.payments_rounded,
                  expanded: true,
                  loading: _busy,
                  onPressed: _busy || empty ? null : _payAndSave,
                );
                if (constraints.maxWidth < 340) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      pay,
                      const SizedBox(height: 8),
                      credit,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: credit),
                    const SizedBox(width: 10),
                    Expanded(child: pay),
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
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppColors.mutedText(context),
            ),
          ),
        ),
        Text(
          MoneyFormat.rupee(amount),
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: amountColor ?? AppColors.primaryText(context),
          ),
        ),
      ],
    );
  }
}

class _OutlinedCreditButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final Color color;

  const _OutlinedCreditButton({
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
            : Icon(Icons.schedule_rounded, size: 18, color: color),
        label: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyle(
            fontFamily: 'Poppins',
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

class _PayResult {
  final double amount;
  final String method;
  const _PayResult({required this.amount, required this.method});
}

class _PurchaseCartPaymentBody extends StatefulWidget {
  final ScrollController scrollController;
  final AppLocalizations localizations;
  final double amountDue;

  const _PurchaseCartPaymentBody({
    required this.scrollController,
    required this.localizations,
    required this.amountDue,
  });

  @override
  State<_PurchaseCartPaymentBody> createState() =>
      _PurchaseCartPaymentBodyState();
}

class _PurchaseCartPaymentBodyState extends State<_PurchaseCartPaymentBody> {
  late final TextEditingController _amountCtrl;
  String _method = 'Cash';
  bool _amountExceeded = false;

  @override
  void initState() {
    super.initState();
    _amountCtrl = TextEditingController(
      text: MoneyFormat.amount(widget.amountDue),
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
      maxAmount: widget.amountDue,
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
    final methods = [
      ('Cash', 'Cash', Icons.payments_rounded),
      ('UPI', 'UPI', Icons.qr_code_2_rounded),
      ('Check', l.purchasePaymentCheck, Icons.account_balance_rounded),
    ];
    return AppFormSheetScaffold(
      scrollController: widget.scrollController,
      icon: Icons.payments_rounded,
      title: l.payAndSave,
      subtitle: '${l.amountDue}: ${MoneyFormat.rupee(widget.amountDue)}',
      onClose: () => Navigator.pop(context),
      footer: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: AppPillButton(
          label: l.payAndSave,
          icon: Icons.check_circle_rounded,
          expanded: true,
          onPressed: () {
            final raw = PaymentAmountInput.tryParse(_amountCtrl.text) ?? 0;
            final amount = PurchaseCartTotals.clampPaymentAmount(
              requested: raw,
              amountDue: widget.amountDue,
            );
            Navigator.pop(
              context,
              _PayResult(amount: amount, method: _method),
            );
          },
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppFormSectionCard(
            children: [
              TextField(
                controller: _amountCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                style: const AppTextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                ),
                decoration: InputDecoration(
                  labelText: l.amountDue,
                  prefixText: '₹ ',
                  helperText: _amountExceeded
                      ? l.cannotExceedMax(
                          MoneyFormat.amount(widget.amountDue),
                        )
                      : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onChanged: _onAmountChanged,
              ),
            ],
          ),
          const SizedBox(height: 14),
          AppFormSectionCard(
            title: l.supplierPaymentMethod,
            children: [
              Row(
                children: [
                  for (var i = 0; i < methods.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: _PaymentMethodTile(
                        label: methods[i].$2,
                        icon: methods[i].$3,
                        selected: _method == methods[i].$1,
                        onTap: () => setState(() => _method = methods[i].$1),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PaymentMethodTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _PaymentMethodTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final action = AppColors.action(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            color: selected
                ? action.withValues(alpha: 0.12)
                : AppColors.scaffold(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? action : AppColors.border(context),
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 22,
                color: selected ? AppColors.actionBright(context) : AppColors.mutedText(context),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? AppColors.actionBright(context)
                      : AppColors.primaryText(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
