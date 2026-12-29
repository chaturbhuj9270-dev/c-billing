import 'package:flutter/material.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:flutter/services.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/pack_unit_conversion.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/money_format.dart';
import '../../../../core/utils/qty.dart';
import '../../../inventory_management/domain/entities/product.dart';
import '../../../inventory_management/offline/entities/purchase_batch_entity.dart';
import '../../domain/entities/bill_item.dart';
import '../../domain/utils/bill_line_batch_key.dart';
import 'billing_line_item_widgets.dart';

/// The row draws its own box, so the theme's field borders are off.
const _plainInput = InputDecoration(
  isCollapsed: true,
  filled: false,
  border: InputBorder.none,
  enabledBorder: InputBorder.none,
  focusedBorder: InputBorder.none,
);

/// Pieces on the bill as a customer counts them. A weighed or measured line is
/// one piece, and 1 strip of 10 is one piece.
String billItemsPieceCount(List<BillItem> items) {
  const measured = {
    'kg', 'gm', 'g', 'grams', 'mg', 'ltr', 'l', 'ml', //
    'mtr', 'meter', 'm', 'ft', 'feet', 'foot', 'inches', 'inch', 'cm', 'mm',
  };
  final total = items.fold<double>(0, (sum, item) {
    if (measured.contains(item.displayUnit.trim().toLowerCase())) {
      return sum + 1;
    }
    return sum + (double.tryParse(billItemDisplayQtyText(item)) ?? 1);
  });
  return Qty.formatDisplay(total);
}

/// Bill lines on web and desktop. Quantity and price are edited in the row.
class BillItemsDesktopTable extends StatelessWidget {
  final List<BillItem> items;
  final List<Product> products;
  final List<PurchaseBatchEntity> availableBatches;
  final AppLocalizations localizations;
  final bool showGst;
  final bool showEmployeeToken;
  final ValueChanged<List<BillItem>> onItemsChanged;
  final void Function(String productId)? onItemRemoved;
  final VoidCallback onClear;
  final void Function(String message, {bool isError, GlassyToastKind? kind})
  showSnackbar;

  const BillItemsDesktopTable({
    super.key,
    required this.items,
    required this.products,
    required this.availableBatches,
    required this.localizations,
    required this.onItemsChanged,
    required this.onClear,
    required this.showSnackbar,
    this.showGst = false,
    this.showEmployeeToken = false,
    this.onItemRemoved,
  });

  /// Everything else on the line (batch, expiry, units) stays as it was.
  BillItem _rebuild(
    BillItem item, {
    double? quantity,
    double? sellingPrice,
    int? employeeToken,
    bool clearEmployeeToken = false,
  }) {
    final qty = quantity ?? item.quantity;
    final price = sellingPrice ?? item.sellingPrice;
    return item.copyWith(
      quantity: qty,
      sellingPrice: price,
      subtotal: price * qty,
      employeeToken: employeeToken,
      clearEmployeeToken: clearEmployeeToken,
    );
  }

  double _qtyStep(BillItem item) {
    // Step in base units: 1 gm/ml, 1 pack, or 1 base unit.
    if (billItemInSubUnit(item)) return 0.001;
    return billItemUnitFactor(item);
  }

  double _toBaseSellPrice(BillItem item, double enteredDisplayPrice) =>
      baseUnitSellPrice(item, enteredDisplayPrice);

  void _updateAt(int index, BillItem updated) {
    final next = List<BillItem>.from(items);
    next[index] = updated;
    onItemsChanged(next);
  }

  void _removeAt(int index) {
    onItemRemoved?.call(items[index].productId);
    final next = List<BillItem>.from(items)..removeAt(index);
    onItemsChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final line = Divider(
      height: 1,
      thickness: 1,
      color: AppColors.border(context),
    );
    return Column(
      children: [
        _columns(
          height: 40,
          item: _head(context, localizations.receiptItem),
          qty: _head(context, localizations.quantity),
          price: Padding(
            // Lines up with the figures, which sit inside an edit box.
            padding: const EdgeInsets.only(right: 8),
            child: _head(context, localizations.price, end: true),
          ),
          gst: _head(context, 'GST', center: true),
          token: _head(context, 'Token', center: true),
          amount: _head(context, localizations.amount, end: true),
          action: _iconButton(
            context,
            Icons.delete_sweep_outlined,
            localizations.clearItemsAction,
            onClear,
          ),
        ),
        line,
        for (var i = 0; i < items.length; i++) ...[_dataRow(context, i), line],
      ],
    );
  }

  /// One row shell for the heading and the lines, so columns always line up.
  Widget _columns({
    required double height,
    required Widget item,
    required Widget qty,
    required Widget price,
    required Widget gst,
    required Widget token,
    required Widget amount,
    required Widget action,
  }) {
    return LayoutBuilder(
      builder: (context, size) {
        final narrow = size.maxWidth < 780;
        return SizedBox(
          height: height,
          child: Padding(
            padding: const EdgeInsets.only(left: 20, right: 12),
            child: Row(
              children: [
                Expanded(flex: 38, child: item),
                const SizedBox(width: 10),
                // Never narrower than its two buttons and the number need.
                if (narrow)
                  SizedBox(width: 108, child: qty)
                else
                  Expanded(
                    flex: 16,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 124),
                        child: qty,
                      ),
                    ),
                  ),
                const SizedBox(width: 6),
                Expanded(flex: 13, child: price),
                if (showGst) Expanded(flex: 13, child: gst),
                if (showEmployeeToken) ...[
                  const SizedBox(width: 6),
                  Expanded(flex: 9, child: token),
                ],
                Expanded(flex: 17, child: amount),
                const SizedBox(width: 8),
                SizedBox(width: 36, child: action),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _head(
    BuildContext context,
    String text, {
    bool end = false,
    bool center = false,
  }) {
    return Align(
      alignment: end
          ? Alignment.centerRight
          : center
          ? Alignment.center
          : Alignment.centerLeft,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyle(
          fontFamily: 'Poppins',
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: AppColors.secondaryText(context),
        ),
      ),
    );
  }

  Widget _iconButton(
    BuildContext context,
    IconData icon,
    String tooltip,
    VoidCallback onPressed,
  ) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 34, height: 34),
      icon: Icon(icon, size: 18, color: AppColors.secondaryText(context)),
    );
  }

  /// Batch and expiry when the line has them, else the company.
  Widget? _subtitle(BuildContext context, BillItem item) {
    // A line added by code only carries the id of its batch.
    PurchaseBatchEntity? lot;
    final lotId =
        item.batchLocalId ?? BillLineBatchKey.batchLocalIdOf(item.productId);
    if (lotId != null) {
      for (final b in availableBatches) {
        if (b.id == lotId) lot = b;
      }
    }
    final batch = (item.batchNumber ?? lot?.batchNumber ?? '').trim();
    final expiry = item.expiryDateTime ?? lot?.expiryDate;
    final style = AppTextStyle(
      fontFamily: 'Poppins',
      fontSize: 13,
      color: AppColors.secondaryText(context),
    );
    if (batch.isEmpty && expiry == null) {
      final company = item.companyName?.trim() ?? '';
      if (company.isEmpty) return null;
      return Text(
        company,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }
    final soon =
        expiry != null &&
        expiry.isBefore(DateTime.now().add(const Duration(days: 90)));
    return Text.rich(
      TextSpan(
        children: [
          if (batch.isNotEmpty) TextSpan(text: '${localizations.batch} $batch'),
          if (batch.isNotEmpty && expiry != null) const TextSpan(text: ' · '),
          if (expiry != null)
            TextSpan(
              text:
                  '${localizations.pdfBillExp} '
                  '${expiry.month.toString().padLeft(2, '0')}/${expiry.year}',
              style: soon
                  ? TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.isDark(context)
                          ? AppTheme.toneRose
                          : AppTheme.expiryWarning,
                    )
                  : null,
            ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }

  Widget _dataRow(BuildContext context, int index) {
    final item = items[index];
    final maxStock = resolveBillItemMaxStock(
      item: item,
      products: products,
      availableBatches: availableBatches,
    );
    final gst = item.cgstPercent + item.sgstPercent;
    void setQty(double qty) {
      final linked = item.linkedUnitFactor;
      if (qty <= 0) {
        _removeAt(index);
      } else if (qty > maxStock + (linked == null ? 0 : Qty.epsilon)) {
        showSnackbar(
          linked == null
              ? '${localizations.maxStock}: $maxStock'
              : billStockLimitMessage(
                  localizations: localizations,
                  productName: item.productName,
                  available: maxStock,
                  line: item,
                ),
          kind: GlassyToastKind.warning,
        );
      } else {
        _updateAt(index, _rebuild(item, quantity: qty));
      }
    }

    return _columns(
      height: 62,
      item: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Tooltip(
            message: item.productName,
            waitDuration: const Duration(milliseconds: 600),
            child: Text(
              item.productName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 15.5,
                fontWeight: FontWeight.w600,
                color: AppColors.primaryText(context),
              ),
            ),
          ),
          ?_subtitle(context, item),
        ],
      ),
      qty: _QtyEditor(
        item: item,
        maxStock: maxStock,
        onChanged: setQty,
        onStep: (delta) => setQty(item.quantity + delta * _qtyStep(item)),
      ),
      price: _PriceEditor(
        item: item,
        onChanged: (displayPrice) {
          if (displayPrice <= 0) {
            showSnackbar(
              localizations.pleaseEnterValidPrice,
              kind: GlassyToastKind.warning,
            );
            return;
          }
          _updateAt(
            index,
            _rebuild(item, sellingPrice: _toBaseSellPrice(item, displayPrice)),
          );
        },
      ),
      gst: Center(
        child: gst <= 0
            ? _head(context, '—', center: true)
            : FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  children: [
                    Text(
                      item.gstApplied ? '${Qty.formatDisplay(gst)}%' : 'Off',
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.secondaryText(context),
                      ),
                    ),
                    Transform.scale(
                      scale: 0.7,
                      child: Switch(
                        value: item.gstApplied,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        onChanged: (v) =>
                            _updateAt(index, item.copyWith(gstApplied: v)),
                      ),
                    ),
                  ],
                ),
              ),
      ),
      token: _TokenEditor(
        token: item.employeeToken,
        onChanged: (token) => _updateAt(
          index,
          _rebuild(
            item,
            employeeToken: token,
            clearEmployeeToken: token == null,
          ),
        ),
      ),
      amount: Align(
        alignment: Alignment.centerRight,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            MoneyFormat.rupee(item.subtotal),
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 15.5,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryText(context),
            ),
          ),
        ),
      ),
      action: _iconButton(
        context,
        Icons.close_rounded,
        localizations.remove,
        () => _removeAt(index),
      ),
    );
  }
}

class _QtyEditor extends StatefulWidget {
  final BillItem item;
  final double maxStock;
  final ValueChanged<double> onChanged;
  final ValueChanged<int> onStep;

  const _QtyEditor({
    required this.item,
    required this.maxStock,
    required this.onChanged,
    required this.onStep,
  });

  @override
  State<_QtyEditor> createState() => _QtyEditorState();
}

class _QtyEditorState extends State<_QtyEditor> {
  late TextEditingController _controller;
  late FocusNode _focus;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: _display());
    _focus = FocusNode()..addListener(_onFocus);
  }

  @override
  void didUpdateWidget(_QtyEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_editing &&
        billItemQtyDisplayBasisChanged(oldWidget.item, widget.item)) {
      _controller.text = _display();
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  String _display() => billItemDisplayQtyText(widget.item);

  double _toBase(double display) {
    final item = widget.item;
    final packUnit = billItemSellingAsPack(item) ? item.sellUnit : null;
    return PackUnitConversion.displayToBaseQty(
      displayQty: display,
      sellUnit: item.sellUnit,
      baseUnit: item.unit,
      packUnit: packUnit,
      unitsPerPack: item.unitsPerPack,
      innerUnit: item.innerUnit,
      baseQtyPerInner: item.baseQtyPerInner,
    );
  }

  double _maxDisplay() {
    final item = widget.item;
    final packUnit = billItemSellingAsPack(item) ? item.sellUnit : null;
    return PackUnitConversion.maxStockInDisplayUnit(
      baseStock: widget.maxStock,
      sellUnit: item.sellUnit,
      baseUnit: item.unit,
      packUnit: packUnit,
      unitsPerPack: item.unitsPerPack,
      innerUnit: item.innerUnit,
      baseQtyPerInner: item.baseQtyPerInner,
    );
  }

  void _onFocus() {
    if (_focus.hasFocus) {
      setState(() => _editing = true);
      _controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _controller.text.length,
      );
    } else {
      _commit();
      setState(() => _editing = false);
    }
  }

  void _applyTypedQty(String text, {bool finalize = false}) {
    final parsed = Qty.tryParse(text);
    if (parsed == null || parsed <= 0) {
      if (finalize) _controller.text = _display();
      return;
    }
    final maxDisplay = _maxDisplay();
    final effective = parsed > maxDisplay ? maxDisplay : parsed;
    widget.onChanged(_toBase(effective));
    if (finalize) {
      _controller.text = Qty.formatDisplay(effective);
    }
  }

  void _commit() => _applyTypedQty(_controller.text, finalize: true);

  @override
  Widget build(BuildContext context) {
    final canAdd = widget.item.quantity < widget.maxStock;
    final unit = widget.item.displayUnit.trim();
    // Plain pieces need no unit; strips, kg and the like do.
    final plain = const {
      '',
      'pcs',
      'pc',
      'piece',
      'pieces',
      'unit',
      'nos',
    }.contains(unit.toLowerCase());
    return Container(
      height: 38,
      decoration: BoxDecoration(
        color: _editing
            ? AppColors.accentSoft(context, 0.08)
            : AppColors.inputFill(context),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: _editing
              ? AppColors.actionBright(context)
              : AppColors.border(context),
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          _iconBtn(Icons.remove_rounded, () => widget.onStep(-1)),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextField(
                  controller: _controller,
                  focusNode: _focus,
                  textAlign: TextAlign.center,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'^\d*\.?\d{0,3}'),
                    ),
                  ],
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: plain ? 15.5 : 14,
                    height: 1.15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryText(context),
                  ),
                  decoration: _plainInput,
                  onChanged: (text) => _applyTypedQty(text),
                  onSubmitted: (_) => _commit(),
                ),
                if (!plain)
                  Text(
                    unit,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 10,
                      height: 1.1,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
              ],
            ),
          ),
          _iconBtn(Icons.add_rounded, () => widget.onStep(1), enabled: canAdd),
        ],
      ),
    );
  }

  Widget _iconBtn(IconData icon, VoidCallback onTap, {bool enabled = true}) {
    return IconButton(
      onPressed: enabled ? onTap : null,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 34, height: 36),
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: Icon(
        icon,
        size: 16,
        color: enabled
            ? AppColors.actionBright(context)
            : AppColors.mutedText(context),
      ),
    );
  }
}

class _PriceEditor extends StatefulWidget {
  final BillItem item;
  final ValueChanged<double> onChanged;

  const _PriceEditor({required this.item, required this.onChanged});

  @override
  State<_PriceEditor> createState() => _PriceEditorState();
}

class _PriceEditorState extends State<_PriceEditor> {
  late TextEditingController _controller;
  late FocusNode _focus;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: _format(displayUnitSellPrice(widget.item)),
    );
    _focus = FocusNode()..addListener(_onFocus);
  }

  @override
  void didUpdateWidget(_PriceEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_editing &&
        (oldWidget.item.sellingPrice != widget.item.sellingPrice ||
            oldWidget.item.sellUnit != widget.item.sellUnit ||
            oldWidget.item.unitsPerPack != widget.item.unitsPerPack)) {
      _controller.text = _format(displayUnitSellPrice(widget.item));
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  String _format(double v) => v.toStringAsFixed(2);

  void _onFocus() {
    if (_focus.hasFocus) {
      setState(() => _editing = true);
      _controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _controller.text.length,
      );
    } else {
      _commit();
      setState(() => _editing = false);
    }
  }

  void _commit() {
    final parsed = double.tryParse(_controller.text.trim());
    final currentDisplay = displayUnitSellPrice(widget.item);
    // Untouched: keep the exact price, not the two decimals shown.
    if (parsed == null || _controller.text == _format(currentDisplay)) {
      _controller.text = _format(currentDisplay);
      return;
    }
    if ((parsed - currentDisplay).abs() > 0.0001) {
      // Parent converts pack display price → per-base for ledger storage.
      widget.onChanged(parsed);
    }
    // A refused price goes back to the one on the line.
    _controller.text = _format(parsed > 0 ? parsed : currentDisplay);
  }

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyle(
      fontFamily: 'Poppins',
      fontSize: 15.5,
      color: _editing
          ? AppColors.primaryText(context)
          : AppColors.secondaryText(context),
    );
    return MouseRegion(
      cursor: SystemMouseCursors.text,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _focus.requestFocus,
        child: Container(
          height: 36,
          padding: const EdgeInsets.only(left: 4, right: 4),
          // Looks like text until it is edited.
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: _editing
                  ? AppColors.actionBright(context)
                  : AppTheme.transparent,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text('₹', style: style),
              Flexible(
                child: IntrinsicWidth(
                  child: TextField(
                    controller: _controller,
                    focusNode: _focus,
                    textAlign: TextAlign.right,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                    ],
                    style: style,
                    decoration: _plainInput,
                    onSubmitted: (_) => _commit(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TokenEditor extends StatefulWidget {
  final int? token;
  final ValueChanged<int?> onChanged;

  const _TokenEditor({required this.token, required this.onChanged});

  @override
  State<_TokenEditor> createState() => _TokenEditorState();
}

class _TokenEditorState extends State<_TokenEditor> {
  late TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.token != null && widget.token! > 0 ? '${widget.token}' : '',
    );
  }

  @override
  void didUpdateWidget(_TokenEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.token != widget.token) {
      final next = widget.token != null && widget.token! > 0
          ? '${widget.token}'
          : '';
      if (_controller.text != next) _controller.text = next;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _commit() {
    final raw = _controller.text.trim();
    if (raw.isEmpty) {
      widget.onChanged(null);
      return;
    }
    final parsed = int.tryParse(raw);
    widget.onChanged(parsed != null && parsed > 0 ? parsed : null);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 34,
      width: double.infinity,
      child: TextField(
        controller: _controller,
        textAlign: TextAlign.center,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: AppTextStyle(
          fontFamily: 'Poppins',
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppColors.primaryText(context),
        ),
        decoration: InputDecoration(
          isDense: true,
          hintText: '—',
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 6,
            vertical: 8,
          ),
          filled: true,
          fillColor: AppColors.inputFill(context),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: AppColors.border(context)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: AppColors.border(context)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: AppColors.action(context)),
          ),
        ),
        onSubmitted: (_) => _commit(),
        onEditingComplete: _commit,
      ),
    );
  }
}
