import 'package:flutter/material.dart';
import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/common_widgets/app_pill_button.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/utils/money_format.dart';
import 'package:c_billing/core/utils/qty.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_tax_calculator.dart';
import 'package:c_billing/features/product/offline/controllers/product_offline_controller.dart';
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

  Future<void> _onProductTap(ReturnableBatchInfo product) async {
    final line = await showAppFormSheet<ReturnCartLine>(
      context: context,
      initialChildSize: 0.48,
      minChildSize: 0.36,
      maxChildSize: 0.72,
      builder: (ctx, scroll) => _ReturnQtySheet(
        scrollController: scroll,
        localizations: widget.localizations,
        product: product,
      ),
    );
    if (line == null || !mounted) return;
    Navigator.of(context).pop(line);
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.localizations;
    return AppFormSheetScaffold(
      scrollController: widget.scrollController,
      icon: Icons.undo_rounded,
      title: l.addProductToReturn,
      subtitle: l.returnCartTitle,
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
                borderSide: BorderSide(color: AppColors.border(context)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: AppColors.border(context)),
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
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
              child: Column(
                children: [
                  Icon(
                    Icons.inventory_2_outlined,
                    size: 40,
                    color: AppColors.mutedText(context),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _all.isEmpty
                        ? l.noReturnableProducts
                        : l.noProductsMatchSearch,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Literata',
                      fontSize: 14,
                      color: AppColors.mutedText(context),
                    ),
                  ),
                ],
              ),
            )
          else
            ..._filtered.map((p) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: AppColors.card(context),
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _onProductTap(p),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border(context)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.productName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Literata',
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: AppColors.primaryText(context),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${l.availableToReturn}: '
                                  '${Qty.formatDisplay(p.quantityRemaining)}'
                                  '  ·  ${MoneyFormat.rupee(p.purchasePrice)}',
                                  style: TextStyle(
                                    fontFamily: 'Literata',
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
  double _cgst = 0;
  double _sgst = 0;
  bool _loadingGst = true;

  @override
  void initState() {
    super.initState();
    final avail = widget.product.quantityRemaining;
    _qtyCtrl = TextEditingController(
      text: avail == avail.roundToDouble()
          ? avail.toInt().toString()
          : Qty.formatDisplay(avail),
    );
    _loadGst();
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadGst() async {
    try {
      final id = widget.product.productId;
      final isServerId =
          id.isNotEmpty && !id.startsWith('local_') && id.length >= 10;
      final entity = isServerId
          ? await ProductOfflineController.instance.getProductByServerId(id)
          : await ProductOfflineController.instance.getProductById(
              int.tryParse(
                    id.startsWith('local_') ? id.substring(6) : id,
                  ) ??
                  -1,
            );
      if (entity != null && mounted) {
        setState(() {
          _cgst = entity.cgstPercent;
          _sgst = entity.sgstPercent;
          _loadingGst = false;
        });
        return;
      }
    } catch (_) {}
    if (mounted) setState(() => _loadingGst = false);
  }

  /// Same basis as purchase_return_screen `_returnLineAmount`.
  double _lineAmount(double qty) {
    if (qty <= 0) return 0;
    final tax = PurchaseTaxCalculator.calculate(
      quantity: qty,
      purchasePrice: widget.product.purchasePrice,
      cgstPercent: _cgst,
      sgstPercent: _sgst,
      isGstApplied: _cgst > 0 || _sgst > 0,
    );
    return tax.totalAmount;
  }

  void _confirm() {
    final raw = Qty.tryParse(_qtyCtrl.text) ?? 0;
    final qty = ReturnCartTotals.clampReturnQty(
      requested: raw,
      availableQty: widget.product.quantityRemaining,
    );
    if (qty <= 0) return;
    final p = widget.product;
    final amount = _lineAmount(qty);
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
        cgstPercent: _cgst,
        sgstPercent: _sgst,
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
    final previewAmount = _lineAmount(previewQty);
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
          loading: _loadingGst,
          onPressed: _loadingGst ? null : _confirm,
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppFormSectionCard(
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
                  helperText:
                      '${l.availableToReturn}: ${Qty.formatDisplay(p.quantityRemaining)}',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l.returnCartTotal,
                      style: TextStyle(
                        fontFamily: 'Literata',
                        fontSize: 13,
                        color: AppColors.mutedText(context),
                      ),
                    ),
                  ),
                  Text(
                    MoneyFormat.rupee(previewAmount),
                    style: TextStyle(
                      fontFamily: 'Literata',
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: AppColors.primaryText(context),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
