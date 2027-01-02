import 'dart:async';

import 'package:c_billing/common_widgets/app_data_table.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/printing/models/print_bill_data.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/utils/qty.dart';
import 'package:c_billing/features/billing/domain/entities/bill.dart';
import 'package:c_billing/features/billing/domain/entities/bill_item.dart';
import 'package:c_billing/features/billing/domain/utils/bill_payment_type.dart';
import 'package:c_billing/features/billing/presentation/widgets/billing_line_item_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

/// Bill details of the web and desktop app. It only shows the stored bill; the
/// page that opens it owns every action.
class BillDetailsDesktop extends StatefulWidget {
  final Bill bill;

  /// The same figures as on the printed bill.
  final PrintBillData printData;

  /// Paid money that was handed back for returns.
  final double cashRefund;
  final bool includeReturnsInPrint;
  final ValueChanged<bool> onIncludeReturnsChanged;
  final VoidCallback onClose;
  final VoidCallback onQr;
  final VoidCallback onPreview;

  /// Null: no money was received.
  final VoidCallback? onPaymentType;

  /// Null: nothing is left to return.
  final VoidCallback? onReturn;
  final VoidCallback? onReplace;
  final AppLocalizations localizations;

  const BillDetailsDesktop({
    super.key,
    required this.bill,
    required this.printData,
    required this.cashRefund,
    required this.includeReturnsInPrint,
    required this.onIncludeReturnsChanged,
    required this.onClose,
    required this.onQr,
    required this.onPreview,
    this.onPaymentType,
    required this.onReturn,
    required this.onReplace,
    required this.localizations,
  });

  @override
  State<BillDetailsDesktop> createState() => _BillDetailsDesktopState();
}

class _BillDetailsDesktopState extends State<BillDetailsDesktop> {
  /// A barcode reader sends its letters faster than this; a person does not.
  static const _typingGap = Duration(milliseconds: 120);

  final _focus = FocusNode();
  Timer? _shortcut;
  DateTime _lastKey = DateTime(0);

  Bill get _bill => widget.bill;
  AppLocalizations get _l => widget.localizations;

  @override
  void dispose() {
    _shortcut?.cancel();
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final now = DateTime.now();
    final scanned = now.difference(_lastKey) < _typingGap;
    _lastKey = now;
    _shortcut?.cancel();
    final keys = HardwareKeyboard.instance;
    if (scanned ||
        keys.isMetaPressed ||
        keys.isControlPressed ||
        keys.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final action = switch (event.logicalKey) {
      LogicalKeyboardKey.keyQ => widget.onQr,
      LogicalKeyboardKey.keyP => widget.onPreview,
      LogicalKeyboardKey.keyR => widget.onReturn,
      LogicalKeyboardKey.keyE => widget.onReplace,
      _ => null,
    };
    if (action == null) return KeyEventResult.ignored;
    // Wait: the first letter of a scanned code is no shortcut.
    _shortcut = Timer(_typingGap, () {
      if (mounted && _focus.hasFocus) action();
    });
    return KeyEventResult.handled;
  }

  /// "Sold Items" as "Sold items". Other languages have no capitals.
  static String _sentence(String text) => text.isEmpty
      ? text
      : (text[0] + text.substring(1).toLowerCase()).replaceAll(
          RegExp(r'\bqr\b', caseSensitive: false),
          'QR',
        );

  TextStyle _style({
    double size = 14,
    FontWeight weight = FontWeight.w500,
    Color? color,
  }) => TableCells.style(context, size: size, weight: weight, color: color);

  Color get _muted => AppColors.secondaryText(context);

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _focus,
    autofocus: true,
    onKeyEvent: _onKey,
    child: ColoredBox(
      color: AppColors.scaffold(context),
      child: Column(
        children: [
          _header(),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _items()),
                  const SizedBox(width: 24),
                  SizedBox(
                    width: 336,
                    child: SingleChildScrollView(child: _side()),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );

  // ─────────────── Header ───────────────

  Widget _header() => Container(
    padding: const EdgeInsets.fromLTRB(24, 14, 24, 14),
    decoration: BoxDecoration(
      color: AppColors.card(context),
      border: Border(bottom: BorderSide(color: AppColors.border(context))),
    ),
    child: Row(
      children: [
        OutlinedButton(
          onPressed: widget.onClose,
          style: _buttonStyle(
            padding: EdgeInsets.zero,
          ).copyWith(fixedSize: const WidgetStatePropertyAll(Size(44, 44))),
          child: Icon(
            Icons.arrow_back_rounded,
            size: 20,
            color: AppColors.primaryText(context),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    _bill.billNumber,
                    style: _style(size: 21, weight: FontWeight.w700),
                  ),
                  ..._chips(),
                ],
              ),
              Text(
                DateFormat('dd MMM yyyy, hh:mm a').format(_bill.billDate),
                style: _style(size: 13.5, color: _muted),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        OutlinedButton(
          onPressed: widget.onQr,
          style: _buttonStyle(),
          child: _buttonRow(
            Icons.qr_code_2_rounded,
            _l.viewQr,
            'Q',
            AppColors.primaryText(context),
          ),
        ),
        const SizedBox(width: 10),
        FilledButton(
          onPressed: widget.onPreview,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.headerGradient(context).first,
            foregroundColor: AppTheme.white,
            minimumSize: const Size(0, 44),
            visualDensity: VisualDensity.standard,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: _buttonRow(
            Icons.receipt_long_outlined,
            _l.previewBill,
            'P',
            AppTheme.white,
          ),
        ),
        const SizedBox(width: 18),
        Image.asset(
          'assets/images/app_logo.png',
          height: 36,
          width: 36,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
        ),
      ],
    ),
  );

  ButtonStyle _buttonStyle({
    EdgeInsets padding = const EdgeInsets.symmetric(horizontal: 16),
  }) => OutlinedButton.styleFrom(
    backgroundColor: AppColors.card(context),
    foregroundColor: AppColors.primaryText(context),
    side: BorderSide(color: AppColors.border(context)),
    minimumSize: const Size(0, 44),
    visualDensity: VisualDensity.standard,
    padding: padding,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
  );

  Widget _buttonRow(IconData icon, String label, String key, Color color) =>
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 19, color: color),
          const SizedBox(width: 10),
          Text(
            _sentence(label),
            style: _style(weight: FontWeight.w600, color: color),
          ),
          // A narrow window needs the room for the number of the bill.
          if (MediaQuery.sizeOf(context).width >= 1100) ...[
            const SizedBox(width: 10),
            _keyHint(key, color),
          ],
        ],
      );

  /// The letter that does the same as the button.
  Widget _keyHint(String letter, Color color) => ExcludeSemantics(
    child: Container(
      constraints: const BoxConstraints(minWidth: 24),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        letter,
        textAlign: TextAlign.center,
        style: _style(size: 11, weight: FontWeight.w600, color: color),
      ),
    ),
  );

  List<Widget> _chips() {
    final paid = _bill.paidAmount > 0.009;
    final pending = _bill.pendingAmount > 0.009;
    return [
      if (pending)
        _chip(
          Icons.schedule_rounded,
          paid ? _l.partialPayment : _l.pending,
          AppTheme.toneAmber,
        )
      else if (!_bill.isFullyReturned)
        _chip(Icons.check_rounded, _l.receiptPaid, AppTheme.green),
      if (_bill.hasAnyReturns)
        _chip(
          Icons.undo_rounded,
          _bill.isFullyReturned ? _l.fullyReturned : _l.partialReturn,
          AppTheme.orange,
        ),
    ];
  }

  Widget _chip(IconData icon, String label, Color color) => Container(
    padding: const EdgeInsets.fromLTRB(8, 3, 10, 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppColors.primaryText(context)),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            _sentence(label),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _style(size: 12.5, weight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  // ─────────────── Sold items ───────────────

  Widget _card({required Widget child}) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: AppColors.card(context),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.border(context)),
    ),
    child: child,
  );

  Widget _items() {
    final line = BorderSide(color: AppColors.border(context));
    final lines = _totalLines();
    return _card(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 18),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _sentence(_l.soldItems),
                    style: _style(size: 17, weight: FontWeight.w700),
                  ),
                ),
                Text(
                  _l.billItemCount(
                    _bill.items.length,
                    Qty.formatDisplay(widget.printData.printedTotalQuantity),
                  ),
                  style: _style(size: 13.5, color: _muted),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 11),
            decoration: BoxDecoration(
              color: AppColors.chipFill(context),
              border: Border(top: line, bottom: line),
            ),
            child: _columns([
              for (final label in [_l.product, _l.quantity, _l.rate, _l.amount])
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _style(
                    size: 12.5,
                    weight: FontWeight.w600,
                    color: _muted,
                  ),
                ),
            ]),
          ),
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: _bill.items.length,
              itemBuilder: (context, i) => Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 18,
                ),
                decoration: BoxDecoration(border: Border(bottom: line)),
                child: _item(_bill.items[i]),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            decoration: BoxDecoration(
              color: AppColors.chipFill(context),
              border: Border(top: line),
            ),
            child: Column(
              children: [
                for (final (i, (label, value)) in lines.indexed) ...[
                  if (i > 0) const SizedBox(height: 8),
                  _row(label, value, strong: i == lines.length - 1),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _columns(List<Widget> cells) => Row(
    children: [
      Expanded(child: cells.first),
      for (final (i, width) in const [130.0, 130.0, 140.0].indexed)
        Container(
          width: width,
          padding: const EdgeInsets.only(left: 10),
          alignment: Alignment.centerRight,
          child: cells[i + 1],
        ),
    ],
  );

  Widget _item(BillItem item) {
    final gone = item.isFullyReturned;
    TextStyle style(FontWeight weight, [Color? color]) =>
        _style(size: 14.5, weight: weight, color: gone ? _muted : color)
            .copyWith(decoration: gone ? TextDecoration.lineThrough : null);
    return _columns([
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(item.productName, style: style(FontWeight.w600)),
          if (item.returnedQuantity > 0)
            Text(
              '${Qty.formatDisplay(item.returnedQuantity)} ${_l.returnedCount}',
              style: _style(size: 12, color: AppTheme.orange),
            ),
        ],
      ),
      Text(
        item.displayQuantity,
        textAlign: TextAlign.right,
        style: style(FontWeight.w500),
      ),
      Text(
        TableCells.rupee(displayUnitSellPrice(item)),
        style: style(FontWeight.w500, _muted),
      ),
      Text(TableCells.rupee(item.subtotal), style: style(FontWeight.w700)),
    ]);
  }

  /// From the lines above to the amount of the bill, as on the printed bill.
  List<(String, String)> _totalLines() {
    final d = widget.printData;
    final items = _bill.items.fold<double>(0, (sum, i) => sum + i.subtotal);
    final lines = [
      (_sentence(_l.subtotal), TableCells.rupee(items)),
      for (final c in d.extraCharges) (c.label, TableCells.rupee(c.amount)),
      if (_bill.discountAmount > 0)
        (
          '${_l.discount} (${_bill.discountPercent.toStringAsFixed(1)}%)',
          '-${TableCells.rupee(_bill.discountAmount)}',
        ),
      if (_bill.isGstApplied && _bill.totalTaxAmount > 0)
        (
          _bill.isTaxInclusive ? '${_l.pdfBillTax} · ${_l.receiptPricesIncludeGst}'
              : _l.pdfBillTax,
          TableCells.rupee(_bill.totalTaxAmount),
        ),
      if (d.hasRoundOff)
        (
          _l.pdfBillRoundOff,
          '${d.roundOff < 0 ? '-' : ''}${TableCells.rupee(d.roundOff.abs())}',
        ),
    ];
    return [
      ...lines,
      if (lines.length > 1)
        (_sentence(_l.billTotalLabel), TableCells.rupee(_bill.finalAmount)),
    ];
  }

  // ─────────────── Right side ───────────────

  Widget _row(
    String label,
    String value, {
    Color? color,
    bool strong = false,
  }) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Text(
          label,
          style: _style(
            size: 14.5,
            weight: strong ? FontWeight.w600 : FontWeight.w500,
            color: _muted,
          ),
        ),
      ),
      const SizedBox(width: 12),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 180),
        child: Text(
          value,
          textAlign: TextAlign.right,
          style: _style(
            size: strong ? 17 : 14.5,
            weight: strong ? FontWeight.w700 : FontWeight.w600,
            color: color,
          ),
        ),
      ),
    ],
  );

  Widget _rows(List<Widget> rows) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, row) in rows.indexed) ...[
        if (i > 0) const SizedBox(height: 14),
        row,
      ],
    ],
  );

  Widget _side() {
    final name = _bill.customerName?.trim() ?? '';
    final mobile = _bill.customerContact?.trim() ?? '';
    final notes = _bill.notes?.trim() ?? '';
    Widget title(String text) =>
        Text(text, style: _style(size: 15, weight: FontWeight.w700));
    const gap = SizedBox(height: 22);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _payment(),
        gap,
        _card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 20),
            child: _rows([
              title(_l.customer),
              _row(_l.name, name.isEmpty ? _l.walkInCustomer : name),
              if (mobile.isNotEmpty) _row(_l.mobile, _phone(mobile)),
            ]),
          ),
        ),
        if (notes.isNotEmpty) ...[
          gap,
          _card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 18, 24, 20),
              child: _rows([
                title(_l.notes),
                Text(notes, style: _style(color: _muted)),
              ]),
            ),
          ),
        ],
        if (_bill.hasAnyReturns) ...[
          gap,
          _card(
            child: Material(
              type: MaterialType.transparency,
              child: SwitchListTile(
                value: widget.includeReturnsInPrint,
                onChanged: widget.onIncludeReturnsChanged,
                title: Text(
                  _sentence(_l.includeReturnedItemsInPrint),
                  style: _style(weight: FontWeight.w600),
                ),
              ),
            ),
          ),
        ],
        if (widget.onReturn case final onReturn?) ...[
          gap,
          title(_l.changeThisBill),
          const SizedBox(height: 12),
          _action(
            Icons.undo_rounded,
            _l.returnThisBill,
            _l.salesReturnHint,
            'R',
            onReturn,
          ),
          if (widget.onReplace case final onReplace?) ...[
            const SizedBox(height: 12),
            _action(
              Icons.swap_horiz_rounded,
              _l.replaceProducts,
              _l.swapItemHint,
              'E',
              onReplace,
            ),
          ],
        ] else if (_bill.returnStatus) ...[
          gap,
          _card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
              child: _row(
                _l.billReturned,
                _bill.returnDate == null
                    ? ''
                    : DateFormat('dd MMM yyyy').format(_bill.returnDate!),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _payment() {
    final returned = _bill.totalReturnedAmount;
    final amount = _bill.hasAnyReturns
        ? (_bill.finalAmount - returned).clamp(0.0, double.infinity)
        : _bill.finalAmount;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: AppColors.headerGradient(context).last,
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _sentence(
                    _bill.hasAnyReturns ? _l.finalPayable : _l.finalAmount,
                  ),
                  style: _style(
                    size: 14.5,
                    weight: FontWeight.w600,
                    color: AppTheme.white.withValues(alpha: 0.85),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    TableCells.rupee(amount),
                    style: _style(
                      size: 42,
                      weight: FontWeight.w700,
                      color: AppTheme.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
            child: _rows([
              if (BillPaymentType.of(
                    paidAmount: _bill.paidAmount,
                    mode: _bill.paymentMode,
                  )
                  case final mode?)
                Row(
                  children: [
                    Expanded(
                      child: _row(
                        _l.paymentType,
                        BillPaymentType.label(_l, mode),
                      ),
                    ),
                    if (widget.onPaymentType case final change?) ...[
                      const SizedBox(width: 4),
                      IconButton(
                        key: const ValueKey('bill-payment-type'),
                        tooltip: _l.changePaymentType,
                        visualDensity: VisualDensity.compact,
                        onPressed: change,
                        icon: Icon(
                          Icons.edit_outlined,
                          size: 18,
                          color: AppColors.actionBright(context),
                        ),
                      ),
                    ],
                  ],
                ),
              if (_bill.hasAnyReturns) ...[
                _row(
                  _sentence(_l.billTotalLabel),
                  TableCells.rupee(_bill.finalAmount),
                ),
                _row(
                  _sentence(_l.returnDeduction),
                  '-${TableCells.rupee(returned)}',
                  color: AppTheme.orange,
                ),
              ],
              // After a return the stored paid amount excludes the money
              // handed back, so show what was paid and the refund.
              _row(
                _sentence(_l.paidAmount),
                TableCells.rupee(_bill.paidAmount + widget.cashRefund),
                color: AppTheme.green,
              ),
              if (widget.cashRefund > 0.009)
                _row(
                  _sentence(_l.returnRefundedToCustomer),
                  '-${TableCells.rupee(widget.cashRefund)}',
                  color: AppTheme.orange,
                ),
              _row(
                _sentence(_l.pendingAmount),
                TableCells.rupee(_bill.pendingAmount),
                color: _bill.pendingAmount > 0.009 ? AppTheme.orange : null,
              ),
            ]),
          ),
        ],
      ),
    );
  }

  /// "9850345256" as "98503 45256".
  static String _phone(String text) => RegExp(r'^\d{10}$').hasMatch(text)
      ? '${text.substring(0, 5)} ${text.substring(5)}'
      : text;

  Widget _action(
    IconData icon,
    String label,
    String hint,
    String key,
    VoidCallback onTap,
  ) => OutlinedButton(
    onPressed: onTap,
    style: _buttonStyle(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
    ),
    child: Row(
      children: [
        Icon(icon, size: 22, color: AppColors.primaryText(context)),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _sentence(label),
                style: _style(size: 14.5, weight: FontWeight.w600),
              ),
              Text(hint, style: _style(size: 13, color: _muted)),
            ],
          ),
        ),
        const SizedBox(width: 10),
        _keyHint(key, AppColors.primaryText(context)),
      ],
    ),
  );
}
