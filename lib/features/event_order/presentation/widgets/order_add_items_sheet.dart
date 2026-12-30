import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/pack_unit_conversion.dart';
import 'package:c_billing/core/services/unit_chain.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/utils/money_format.dart';
import 'package:c_billing/core/utils/qty.dart';
import 'package:c_billing/features/billing/domain/utils/billing_product_ranking.dart';
import 'package:c_billing/features/product/offline/entities/product_entity.dart';
import 'package:c_billing/core/ui/app_motion.dart';

/// Quantity, rate per stock unit and discount chosen for one order line.
typedef OrderLineInput = ({int quantity, double rate, double discount});

/// Units a product can be ordered in, stock unit first. The order always
/// stores stock units, so 2 Strip of 10 is saved as 20 at the per-unit price.
List<UnitLevel> orderUnitsOf(ProductEntity? product) {
  if (product == null) return const [UnitLevel('', 1)];
  final base = UnitLevel(
    product.unit?.trim() ?? '',
    1,
    product.salesPrice,
  );
  if (!product.hasPackSell) return [base];
  UnitLevel level(String unit, int factor, double? price) => UnitLevel(
    unit,
    factor,
    PackUnitConversion.sellPricePerBaseUnit(
          baseSalesPrice: product.salesPrice,
          packSalesPrice: price,
          sellingAsPack: true,
          unitsPerPack: factor,
        ) *
        factor,
  );
  final mids = UnitChain.midLevels(
    stockUnit: product.unit,
    packUnit: product.packUnit,
    unitsPerPack: product.unitsPerPack,
    innerUnit: product.innerUnit,
    innerUnitsPerPack: product.innerUnitsPerPack,
    baseQtyPerInner: product.baseQtyPerInner,
    uomConversionsJson: product.uomConversionsJson,
  );
  return [
    base,
    for (final m in mids.reversed) level(m.unit, m.factor, m.salesPrice),
    level(
      product.packUnit!.trim(),
      product.unitsPerPack,
      product.packSalesPrice,
    ),
  ];
}

/// Same look as billing's quantity dialog, plus rate and discount because an
/// order can be booked at an agreed price. Returns null when closed, and a
/// quantity of 0 when the line should be removed.
Future<OrderLineInput?> showOrderQuantityDialog({
  required BuildContext context,
  required AppLocalizations l10n,
  required String productName,
  ProductEntity? product,
  OrderLineInput? existing,
}) => showAppDialog<OrderLineInput>(
  context: context,
  builder: (_) => _OrderQuantityDialog(
    l10n: l10n,
    productName: productName,
    product: product,
    existing: existing,
  ),
);

class _OrderQuantityDialog extends StatefulWidget {
  const _OrderQuantityDialog({
    required this.l10n,
    required this.productName,
    this.product,
    this.existing,
  });

  final AppLocalizations l10n;
  final String productName;
  final ProductEntity? product;
  final OrderLineInput? existing;

  @override
  State<_OrderQuantityDialog> createState() => _OrderQuantityDialogState();
}

class _OrderQuantityDialogState extends State<_OrderQuantityDialog> {
  late final List<UnitLevel> _units = orderUnitsOf(widget.product);
  late UnitLevel _unit = _units.first;
  late final _qty = TextEditingController(
    text: '${widget.existing?.quantity ?? 1}',
  );
  late final _rate = TextEditingController(
    text: _amountText(_listRate),
  );
  late final _discount = TextEditingController(
    text: (widget.existing?.discount ?? 0) > 0
        ? Qty.formatDisplay(widget.existing!.discount)
        : '',
  );

  /// False until the rate is typed, so ₹50 for 3 is not saved as 3 × 16.67.
  bool _rateTyped = false;

  /// Empty for 0, so the field shows its placeholder.
  String _amountText(double amount) =>
      amount > 0 ? MoneyFormat.amount(amount) : '';

  /// Price of one [_unit]; an order line keeps its own rate.
  double get _listRate => _unit.factor == 1 && widget.existing != null
      ? widget.existing!.rate
      : _unit.salesPrice ?? 0;

  double get _unitRate =>
      _rateTyped ? double.tryParse(_rate.text.trim()) ?? 0 : _listRate;
  int get _typedQty => int.tryParse(_qty.text) ?? 0;
  double get _discountPercent => double.tryParse(_discount.text.trim()) ?? 0;

  bool get _valid =>
      _typedQty > 0 &&
      _unitRate > 0 &&
      _discountPercent >= 0 &&
      _discountPercent <= 100;

  @override
  void dispose() {
    _qty.dispose();
    _rate.dispose();
    _discount.dispose();
    super.dispose();
  }

  void _selectUnit(UnitLevel unit) {
    if (unit.unit == _unit.unit) return;
    setState(() {
      final stockQty = _typedQty * _unit.factor;
      _unit = unit;
      // 20 Tablet → 2 Strip; an uneven quantity starts at 1 of the new unit.
      _qty.text = stockQty > 0 && stockQty % unit.factor == 0
          ? '${stockQty ~/ unit.factor}'
          : '1';
      _rateTyped = false;
      _rate.text = _amountText(_listRate);
    });
  }

  void _step(int by) => setState(() {
    final next = _typedQty + by;
    if (next >= 1) _qty.text = '$next';
  });

  void _submit() => Navigator.pop<OrderLineInput>(context, (
    quantity: _typedQty * _unit.factor,
    rate: _unitRate / _unit.factor,
    discount: _discountPercent,
  ));

  AppTextStyle _style(double size, FontWeight weight, Color color) =>
      AppTextStyle(
        fontFamily: 'Poppins',
        fontSize: size,
        fontWeight: weight,
        color: color,
      );

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    final product = widget.product;
    final muted = AppColors.mutedText(context);
    final total =
        _typedQty * _unitRate * (1 - _discountPercent.clamp(0, 100) / 100);
    return AlertDialog(
      backgroundColor: AppColors.card(context),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.accentSoft(context, 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.edit,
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
                  widget.productName,
                  style: _style(
                    16,
                    FontWeight.w700,
                    AppColors.primaryText(context),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (product != null)
                  Text(
                    [
                      if (product.companyName.isNotEmpty) product.companyName,
                      '${l10n.stock}: '
                          '${Qty.formatDisplay(product.currentStock)} '
                          '${product.unit ?? ''}',
                    ].join(' · ').trim(),
                    style: _style(12, FontWeight.w400, muted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: RepaintBoundary(child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_units.length > 1) ...[
                _unitToggle(context),
                const SizedBox(height: 16),
              ],
              Row(
                children: [
                  _stepButton(Icons.remove, AppTheme.error, () => _step(-1)),
                  Expanded(
                    child: TextField(
                      key: const Key('order_qty'),
                      controller: _qty,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      onTap: () => _qty.selection = TextSelection(
                        baseOffset: 0,
                        extentOffset: _qty.text.length,
                      ),
                      onChanged: (_) => setState(() {}),
                      style: _style(
                        20,
                        FontWeight.w700,
                        AppColors.primaryText(context),
                      ),
                      decoration: _decoration(
                        suffix: _unit.unit,
                        error: _typedQty > 0
                            ? null
                            : l10n.pleaseEnterValidNumber,
                      ),
                    ),
                  ),
                  _stepButton(
                    Icons.add,
                    AppColors.actionBright(context),
                    () => _step(1),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: _numberField(
                      key: const Key('order_rate'),
                      controller: _rate,
                      label: _unit.unit.isEmpty
                          ? l10n.rate
                          : '${l10n.rate} / ${_unit.unit}',
                      prefix: '₹ ',
                      onChanged: () => _rateTyped = true,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: _numberField(
                      key: const Key('order_discount'),
                      controller: _discount,
                      label: '${l10n.discount} %',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.action(context).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Text(
                      l10n.total,
                      style: _style(13, FontWeight.w600, muted),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        MoneyFormat.rupee(total),
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _style(
                          16,
                          FontWeight.w800,
                          AppColors.actionBright(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          )),
        ),
      ),
      actions: [
        if (widget.existing != null)
          TextButton(
            onPressed: () => Navigator.pop<OrderLineInput>(context, (
              quantity: 0,
              rate: 0,
              discount: 0,
            )),
            child: Text(
              l10n.delete,
              style: _style(14, FontWeight.w500, AppTheme.red700),
            ),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel, style: _style(14, FontWeight.w500, muted)),
        ),
        ElevatedButton(
          onPressed: _valid ? _submit : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.action(context),
            foregroundColor: AppTheme.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            elevation: 0,
          ),
          child: Text(
            widget.existing != null ? l10n.update : l10n.addToOrder,
            style: const AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _unitToggle(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: AppColors.chipFill(context),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        for (final unit in _units)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _selectUnit(unit),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 2,
                ),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: unit.unit == _unit.unit
                      ? AppColors.action(context)
                      : AppTheme.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    (unit.unit.isEmpty ? 'pcs' : unit.unit).toUpperCase(),
                    style: _style(
                      14,
                      FontWeight.w600,
                      unit.unit == _unit.unit
                          ? AppTheme.white
                          : AppColors.mutedText(context),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _stepButton(IconData icon, Color color, VoidCallback onTap) =>
      IconButton(
        onPressed: onTap,
        icon: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
      );

  Widget _numberField({
    required Key key,
    required TextEditingController controller,
    required String label,
    String? prefix,
    VoidCallback? onChanged,
  }) => TextField(
    key: key,
    controller: controller,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [
      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
    ],
    onChanged: (_) => setState(() => onChanged?.call()),
    style: _style(14, FontWeight.w600, AppColors.primaryText(context)),
    decoration: _decoration(label: label, prefix: prefix).copyWith(
      hintText: '0',
      hintStyle: _style(14, FontWeight.w400, AppColors.mutedText(context)),
      floatingLabelBehavior: FloatingLabelBehavior.always,
    ),
  );

  InputDecoration _decoration({
    String? label,
    String? prefix,
    String? suffix,
    String? error,
  }) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
        );
    return InputDecoration(
      labelText: label,
      labelStyle: _style(12, FontWeight.w400, AppColors.mutedText(context)),
      prefixText: prefix,
      suffixText: suffix,
      errorText: error,
      errorStyle: const TextStyle(fontSize: 11),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: border(AppColors.border(context)),
      enabledBorder: border(AppColors.border(context)),
      focusedBorder: border(AppColors.accent(context), 2),
    );
  }
}

/// Add Items drawer of an order: same look and steps as billing's drawer. It
/// stays open so several products can be added in one go. Products without
/// stock are listed too, because an order does not deduct stock.
class OrderAddItemsSheet extends StatefulWidget {
  const OrderAddItemsSheet({
    super.key,
    required this.products,
    required this.billCounts,
    required this.l10n,
    required this.lineOf,
    required this.onLineChanged,
    required this.onAddNew,
  });

  final List<ProductEntity> products;

  /// Bills per product name; the most billed products are listed first.
  final Map<String, int> billCounts;
  final AppLocalizations l10n;

  /// The order line of a product, or null when it is not on the order.
  final OrderLineInput? Function(ProductEntity product) lineOf;

  /// A quantity of 0 removes the line.
  final void Function(ProductEntity product, OrderLineInput line)
  onLineChanged;
  final VoidCallback onAddNew;

  @override
  State<OrderAddItemsSheet> createState() => _OrderAddItemsSheetState();
}

class _OrderAddItemsSheetState extends State<OrderAddItemsSheet> {
  final _search = TextEditingController();
  late final _all = BillingProductRanking.bestSellersFirst(
    widget.products,
    nameOf: (p) => p.name,
    billCounts: widget.billCounts,
  );
  late final _topNames = BillingProductRanking.topNames(
    _all.map((p) => p.name),
    widget.billCounts,
  );
  late List<ProductEntity> _shown = _all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _filter(String text) {
    final query = text.trim().toLowerCase();
    bool has(String? value) => value?.toLowerCase().contains(query) ?? false;
    setState(() {
      _shown = query.isEmpty
          ? _all
          : BillingProductRanking.searchResults(
              _all.where(
                (p) =>
                    has(p.name) ||
                    has(p.companyName) ||
                    has(p.category) ||
                    has(p.composition) ||
                    has(p.storageLocation) ||
                    has(p.barcode) ||
                    '${p.indexNo}' == query,
              ),
              query: query,
              nameOf: (p) => p.name,
              codeOf: (p) => p.indexNo,
              billCounts: widget.billCounts,
            );
    });
  }

  Future<void> _edit(ProductEntity product) async {
    final line = await showOrderQuantityDialog(
      context: context,
      l10n: widget.l10n,
      productName: product.name,
      product: product,
      existing: widget.lineOf(product),
    );
    if (line == null || !mounted) return;
    setState(() => widget.onLineChanged(product, line));
  }

  AppTextStyle _style(double size, FontWeight weight, Color color) =>
      AppTextStyle(
        fontFamily: 'Poppins',
        fontSize: size,
        fontWeight: weight,
        color: color,
      );

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    final added = widget.products
        .where((p) => widget.lineOf(p) != null)
        .length;
    final addedText = '$added ${l10n.items.toLowerCase()}';
    final muted = AppColors.mutedText(context);
    final noBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide.none,
    );
    return GlassDraggableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.42,
      maxChildSize: 0.9,
      builder: (_, controller) => ColoredBox(
        color: AppColors.scaffold(context),
        child: Column(
          children: [
            AppFormSheetHeader(
              icon: Icons.add_shopping_cart_rounded,
              title: l10n.addItems,
              subtitle: l10n.tapToAddItems,
              trailing: IconButton(
                tooltip: l10n.addNewProduct,
                onPressed: widget.onAddNew,
                style: IconButton.styleFrom(
                  backgroundColor: AppTheme.white.withValues(alpha: 0.16),
                ),
                icon: const Icon(Icons.add, color: AppTheme.white, size: 20),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: TextField(
                controller: _search,
                onChanged: _filter,
                style: _style(
                  14,
                  FontWeight.w400,
                  AppColors.primaryText(context),
                ),
                decoration: InputDecoration(
                  hintText: l10n.searchProducts,
                  hintStyle: TextStyle(color: muted),
                  prefixIcon: Icon(Icons.search, color: muted),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear, size: 20),
                          onPressed: () {
                            _search.clear();
                            _filter('');
                          },
                        ),
                  filled: true,
                  fillColor: AppColors.scaffold(context),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  border: noBorder,
                  enabledBorder: noBorder,
                  focusedBorder: noBorder,
                ),
              ),
            ),
            Expanded(
              child: _shown.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.inventory_2_outlined,
                            size: 48,
                            color: AppTheme.grey400,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            l10n.noProductsFound,
                            style: _style(14, FontWeight.w400, muted),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      controller: controller,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: _shown.length,
                      itemBuilder: (context, i) => _row(context, _shown[i]),
                    ),
            ),
            AppFormSheetFooter(
              cancelLabel: l10n.cancel,
              onCancel: () => Navigator.pop(context),
              primaryLabel: l10n.done,
              primaryIcon: Icons.check_rounded,
              onPrimary: () => Navigator.pop(context),
              leading: Text(
                addedText,
                style: _style(13, FontWeight.w400, muted),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, ProductEntity product) {
    final line = widget.lineOf(product);
    final action = AppColors.action(context);
    final bright = AppColors.actionBright(context);
    final units = orderUnitsOf(product);
    final stock = product.currentStock;
    final stockColor = stock > 10
        ? bright
        : stock > 0
        ? AppTheme.toneAmber
        : AppTheme.error;
    String price(UnitLevel u) =>
        '${MoneyFormat.rupee(u.salesPrice ?? 0)}'
        '${u.unit.isEmpty ? '' : '/${u.unit}'}';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.inputFill(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: line != null ? action : AppColors.border(context),
          width: line != null ? 1.5 : 1,
        ),
      ),
      child: Material(
        color: AppTheme.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _edit(product),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.isDark(context)
                        ? AppTheme.headerDarkStart
                        : action.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    product.indexNo > 0 ? '${product.indexNo}' : '#',
                    style: _style(14, FontWeight.w700, bright),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              product.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _style(
                                14,
                                FontWeight.w600,
                                AppColors.primaryText(context),
                              ),
                            ),
                          ),
                          if (_topNames.contains(
                            BillingProductRanking.keyOf(product.name),
                          )) ...[
                            const SizedBox(width: 6),
                            _badge(widget.l10n.topProductLabel, bright),
                          ],
                        ],
                      ),
                      if (product.companyName.isNotEmpty)
                        Text(
                          product.companyName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _style(
                            11,
                            FontWeight.w400,
                            AppColors.mutedText(context),
                          ),
                        ),
                      const SizedBox(height: 3),
                      Wrap(
                        spacing: 6,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            units.length > 1
                                ? '${price(units.first)} · ${price(units.last)}'
                                : MoneyFormat.rupee(product.salesPrice),
                            style: _style(13, FontWeight.w700, bright),
                          ),
                          _badge(
                            '${Qty.formatDisplay(stock)} left',
                            stockColor,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (line != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: action,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.check,
                          color: AppTheme.white,
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${line.quantity}',
                          style: _style(13, FontWeight.w700, AppTheme.white),
                        ),
                      ],
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: action.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(Icons.add, color: bright, size: 20),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _badge(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Text(text, style: _style(10, FontWeight.w600, color)),
  );
}

/// Typed quantity between the − and + buttons of an order line, as in billing.
class OrderQuantityField extends StatefulWidget {
  const OrderQuantityField({
    super.key,
    required this.quantity,
    required this.unit,
    required this.onChanged,
  });

  final int quantity;
  final String unit;
  final ValueChanged<int> onChanged;

  @override
  State<OrderQuantityField> createState() => _OrderQuantityFieldState();
}

class _OrderQuantityFieldState extends State<OrderQuantityField> {
  late final _controller = TextEditingController(text: '${widget.quantity}');
  late final _focus = FocusNode()..addListener(_onFocus);

  @override
  void didUpdateWidget(OrderQuantityField old) {
    super.didUpdateWidget(old);
    if (int.tryParse(_controller.text) != widget.quantity && !_focus.hasFocus) {
      _controller.text = '${widget.quantity}';
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onFocus() {
    if (_focus.hasFocus) {
      _controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _controller.text.length,
      );
    } else {
      // An empty or zero entry goes back to the saved quantity.
      _controller.text = '${widget.quantity}';
    }
  }

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 72, maxWidth: 120),
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: TextField(
            controller: _controller,
            focusNode: _focus,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            textAlign: TextAlign.center,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w700,
              fontSize: 15,
              color: AppColors.primaryText(context),
            ),
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(vertical: 4, horizontal: 2),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
            ),
            onChanged: (text) {
              final quantity = int.tryParse(text) ?? 0;
              if (quantity > 0) widget.onChanged(quantity);
            },
          ),
        ),
        if (widget.unit.isNotEmpty)
          Flexible(
            child: Text(
              widget.unit,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: AppColors.secondaryText(context),
              ),
            ),
          ),
      ],
    ),
  );
}
