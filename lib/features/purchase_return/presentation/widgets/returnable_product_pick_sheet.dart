import 'package:flutter/material.dart';
import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/common_widgets/app_pill_button.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/utils/money_format.dart';
import 'package:c_billing/core/utils/qty.dart';
import 'package:c_billing/features/purchase_return/data/services/purchase_return_service.dart';
import 'package:c_billing/features/purchase_return/domain/utils/return_cart_line.dart';
import 'package:c_billing/features/purchase_return/domain/utils/return_cart_totals.dart';

/// AppFormSheet: pick a returnable product for the locked supplier.
///
/// Does **not** write stock — only builds an in-memory [ReturnCartLine].
abstract final class ReturnableProductPickSheet {
  static Future<ReturnCartLine?> show(
    BuildContext context, {
    required String supplierId,
    required Set<String> excludeProductIds,
  }) {
    final l = AppLocalizations(LanguageService.instance.currentLanguage);
    return showAppFormSheet<ReturnCartLine>(
      context: context,
      initialChildSize: 0.78,
      minChildSize: 0.45,
      maxChildSize: 0.95,
      builder: (sheetContext, controller) => _ReturnableProductPickBody(
        scrollController: controller,
        localizations: l,
        supplierId: supplierId,
        excludeProductIds: excludeProductIds,
      ),
    );
  }
}

class _ReturnableProductPickBody extends StatefulWidget {
  final ScrollController scrollController;
  final AppLocalizations localizations;
  final String supplierId;
  final Set<String> excludeProductIds;

  const _ReturnableProductPickBody({
    required this.scrollController,
    required this.localizations,
    required this.supplierId,
    required this.excludeProductIds,
  });

  @override
  State<_ReturnableProductPickBody> createState() =>
      _ReturnableProductPickBodyState();
}

class _ReturnableProductPickBodyState extends State<_ReturnableProductPickBody> {
  final _searchCtrl = TextEditingController();
  List<ReturnableBatchInfo> _all = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
    _searchCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final rows = await PurchaseReturnService.instance
          .getReturnableProductsForSupplier(widget.supplierId);
      if (!mounted) return;
      setState(() {
        _all = rows
            .where((p) => !widget.excludeProductIds.contains(p.productId))
            .toList();
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _all = const [];
        _loading = false;
      });
    }
  }

  List<ReturnableBatchInfo> get _filtered {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return _all;
    return _all.where((p) {
      return p.productName.toLowerCase().contains(q) ||
          p.companyName.toLowerCase().contains(q) ||
          p.modelName.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _pick(ReturnableBatchInfo product) async {
    final line = await showAppFormSheet<ReturnCartLine>(
      context: context,
      initialChildSize: 0.48,
      minChildSize: 0.35,
      maxChildSize: 0.75,
      builder: (ctx, scroll) => _ReturnQtySheet(
        scrollController: scroll,
        localizations: widget.localizations,
        product: product,
      ),
    );
    if (line != null && mounted) {
      Navigator.pop(context, line);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.localizations;
    return AppFormSheetScaffold(
      scrollController: widget.scrollController,
      icon: Icons.inventory_2_outlined,
      title: l.addProductToReturn,
      subtitle: l.selectSupplierToReturn,
      onClose: () => Navigator.pop(context),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: l.searchProducts,
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: AppColors.scaffold(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              isDense: true,
            ),
          ),
          const SizedBox(height: 14),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Text(
                l.noReturnableProducts,
                textAlign: TextAlign.center,
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  color: AppColors.mutedText(context),
                ),
              ),
            )
          else
            ..._filtered.map((p) {
              final action = AppColors.action(context);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _pick(p),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      decoration: BoxDecoration(
                        color: AppColors.card(context),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border(context)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: action.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(Icons.inventory_2_rounded, color: AppColors.actionBright(context)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.productName,
                                  style: AppTextStyle(
                                    fontFamily: 'Poppins',
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                    color: AppColors.primaryText(context),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${l.availableToReturn}: ${Qty.formatDisplay(p.quantityRemaining)} · ${MoneyFormat.rupee(p.purchasePrice)}',
                                  style: AppTextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 12,
                                    color: AppColors.mutedText(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.mutedText(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _ReturnQtySheet extends StatefulWidget {
  final ScrollController scrollController;
  final AppLocalizations localizations;
  final ReturnableBatchInfo product;

  const _ReturnQtySheet({
    required this.scrollController,
    required this.localizations,
    required this.product,
  });

  @override
  State<_ReturnQtySheet> createState() => _ReturnQtySheetState();
}

class _ReturnQtySheetState extends State<_ReturnQtySheet> {
  late final TextEditingController _qtyCtrl;

  @override
  void initState() {
    super.initState();
    final avail = widget.product.quantityRemaining;
    _qtyCtrl = TextEditingController(
      text: avail == avail.roundToDouble()
          ? avail.toInt().toString()
          : Qty.formatDisplay(avail),
    );
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    super.dispose();
  }

  void _confirm() {
    final raw = Qty.tryParse(_qtyCtrl.text) ?? 0;
    final qty = ReturnCartTotals.clampReturnQty(
      requested: raw,
      availableQty: widget.product.quantityRemaining,
    );
    if (qty <= 0) return;
    final p = widget.product;
    final amount = ReturnCartTotals.exclusiveLineAmount(
      quantity: qty,
      purchasePrice: p.purchasePrice,
    );
    Navigator.pop(
      context,
      ReturnCartLine(
        id: 'rc_${DateTime.now().millisecondsSinceEpoch}_${p.productId}',
        productId: p.productId,
        productName: p.productName,
        companyName: p.companyName,
        modelName: p.modelName,
        batchId: p.batchId,
        localBatchId: p.localBatchId,
        quantity: qty,
        availableQty: p.quantityRemaining,
        rate: p.purchasePrice,
        amount: amount,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.localizations;
    final p = widget.product;
    final previewQty = ReturnCartTotals.clampReturnQty(
      requested: Qty.tryParse(_qtyCtrl.text) ?? 0,
      availableQty: p.quantityRemaining,
    );
    final previewAmount = ReturnCartTotals.exclusiveLineAmount(
      quantity: previewQty,
      purchasePrice: p.purchasePrice,
    );
    return AppFormSheetScaffold(
      scrollController: widget.scrollController,
      icon: Icons.scale_rounded,
      title: p.productName,
      subtitle:
          '${l.availableToReturn}: ${Qty.formatDisplay(p.quantityRemaining)}',
      onClose: () => Navigator.pop(context),
      footer: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: AppPillButton(
          label: l.addProductToReturn,
          icon: Icons.check_rounded,
          expanded: true,
          onPressed: _confirm,
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _qtyCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: l.returnQty,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            MoneyFormat.rupee(previewAmount),
            textAlign: TextAlign.end,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w800,
              fontSize: 18,
              color: AppColors.primaryText(context),
            ),
          ),
        ],
      ),
    );
  }
}
