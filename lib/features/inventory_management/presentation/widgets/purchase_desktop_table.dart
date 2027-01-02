import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../common_widgets/app_horizontal_chip_strip.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/sync_status_icon.dart';
import '../../../../core/utils/money_format.dart';
import '../../../../core/utils/qty.dart';
import '../../domain/utils/purchase_batch_return_math.dart';
import '../../domain/utils/purchase_totals_math.dart';
import '../../offline/entities/purchase_batch_entity.dart';
import 'purchase_list_widget.dart';

enum PurchaseColumn {
  date,
  product,
  company,
  supplier,
  quantity,
  rate,
  amount,
  sync;

  /// A row without its product or amount says nothing, so these always stay.
  bool get canHide => this != product && this != amount;

  bool get isNumber => this == quantity || this == rate || this == amount;
}

/// Purchases whose product or company contains [query].
List<PurchaseBatchEntity> searchPurchases(
  List<PurchaseBatchEntity> purchases,
  String query,
) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return purchases;
  return purchases
      .where(
        (p) =>
            p.productName.toLowerCase().contains(q) ||
            p.companyName.toLowerCase().contains(q),
      )
      .toList();
}

/// Purchase list of wide desktop windows: toolbar, table, total and pages in
/// one card. It only shows: every amount comes from [PurchaseTotalsMath], and
/// the screen owns the filters, so the summary, the table and the report
/// always describe the same purchases.
class PurchaseDesktopTable extends StatefulWidget {
  static const int pageSize = 50;

  /// Already filtered and searched, newest first.
  final List<PurchaseBatchEntity> purchases;

  /// Invoice grand totals (incl. GST) keyed by batch local id.
  final Map<int, double> invoiceTotalsByBatchId;
  final AppLocalizations localizations;
  final bool isLoading;

  /// Period and supplier filters, drawn inside the toolbar.
  final Widget filters;

  /// Shown instead of the rows when nothing matches.
  final Widget emptyState;

  /// Changes with every filter. A new value starts again at page 1.
  final Object filterKey;
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final Future<void> Function() onRefresh;
  final ValueChanged<PurchaseBatchEntity> onPurchaseTap;
  final ValueChanged<PurchaseBatchEntity> onPurchaseMenu;

  const PurchaseDesktopTable({
    super.key,
    required this.purchases,
    required this.invoiceTotalsByBatchId,
    required this.localizations,
    required this.isLoading,
    required this.filters,
    required this.emptyState,
    required this.filterKey,
    required this.searchQuery,
    required this.onSearchChanged,
    required this.onRefresh,
    required this.onPurchaseTap,
    required this.onPurchaseMenu,
  });

  @override
  State<PurchaseDesktopTable> createState() => _PurchaseDesktopTableState();
}

class _PurchaseDesktopTableState extends State<PurchaseDesktopTable> {
  static const _compactKey = 'purchase_table_compact';
  static const _hiddenKey = 'purchase_table_hidden_columns';
  static const double _checkWidth = 48;
  static const double _syncIconWidth = 56;
  static const double _gap = 12;
  static final _dateFormat = DateFormat('dd MMM yyyy');
  static final _timeFormat = DateFormat('hh:mm a');

  late final _search = TextEditingController(text: widget.searchQuery);
  final _rows = ScrollController();
  final _sideways = ScrollController();

  PurchaseColumn _sort = PurchaseColumn.date;
  bool _ascending = false;
  int _page = 0;
  bool _compact = false;
  Set<PurchaseColumn> _hidden = {};
  final Set<int> _selected = {};

  AppLocalizations get _l => widget.localizations;

  @override
  void initState() {
    super.initState();
    _loadLayout();
  }

  @override
  void didUpdateWidget(covariant PurchaseDesktopTable old) {
    super.didUpdateWidget(old);
    if (old.filterKey != widget.filterKey) _page = 0;
  }

  @override
  void dispose() {
    _search.dispose();
    _rows.dispose();
    _sideways.dispose();
    super.dispose();
  }

  Future<void> _loadLayout() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final hidden = prefs.getStringList(_hiddenKey) ?? const [];
    setState(() {
      _compact = prefs.getBool(_compactKey) ?? false;
      _hidden = {
        for (final c in PurchaseColumn.values)
          if (c.canHide && hidden.contains(c.name)) c,
      };
    });
  }

  Future<void> _saveLayout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_compactKey, _compact);
    await prefs.setStringList(_hiddenKey, [for (final c in _hidden) c.name]);
  }

  // ── Figures ──

  double _amount(PurchaseBatchEntity p) => PurchaseTotalsMath.displayLineTotal(
    quantityPurchased: p.quantityPurchased,
    purchasePrice: p.purchasePrice,
    invoiceTotalAmount: widget.invoiceTotalsByBatchId[p.id],
  );

  double _rate(PurchaseBatchEntity p) => PurchaseTotalsMath.displayUnitPrice(
    quantityPurchased: p.quantityPurchased,
    purchasePrice: p.purchasePrice,
    invoiceTotalAmount: widget.invoiceTotalsByBatchId[p.id],
  );

  double _sum(Iterable<PurchaseBatchEntity> purchases) =>
      PurchaseTotalsMath.sumDisplayLineTotals(purchases.map(_amount));

  String _money(double value) => MoneyFormat.rupee(
    value,
  ).replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+\.)'), (m) => '${m[1]},');

  /// Quantity of all rows, and how much of it is in each unit. Kilograms and
  /// pieces cannot be added, so then only the units are given.
  (String, String) _totalQuantity() {
    final byUnit = <String, double>{};
    final names = <String, String>{};
    for (final p in widget.purchases) {
      final unit = p.unit.trim();
      final key = unit.toLowerCase();
      names.putIfAbsent(key, () => unit);
      byUnit[key] = (byUnit[key] ?? 0) + p.quantityPurchased;
    }
    final details = [
      for (final e in byUnit.entries)
        '${Qty.formatDisplay(e.value)} ${names[e.key]}'.trim(),
    ].join('\n');
    final mixed =
        byUnit.length > 1 && byUnit.keys.any(PurchaseSummaryWidget.isWeightUnit);
    return (
      mixed
          ? '—'
          : Qty.formatDisplay(byUnit.values.fold<double>(0, (a, b) => a + b)),
      details,
    );
  }

  List<PurchaseBatchEntity> _sorted() {
    final list = widget.purchases;
    if (_sort == PurchaseColumn.date) {
      return _ascending ? list.reversed.toList() : list;
    }
    final keyed = [
      for (var i = 0; i < list.length; i++) (i, _sortKey(list[i]), list[i]),
    ];
    keyed.sort((a, b) {
      final c = a.$2.compareTo(b.$2);
      // Equal values keep the newest purchase first.
      if (c == 0) return a.$1.compareTo(b.$1);
      return _ascending ? c : -c;
    });
    return [for (final k in keyed) k.$3];
  }

  Comparable<Object> _sortKey(PurchaseBatchEntity p) {
    final Object key = switch (_sort) {
      PurchaseColumn.company => p.companyName.toLowerCase(),
      PurchaseColumn.supplier => (p.supplierName ?? '').toLowerCase(),
      PurchaseColumn.quantity => p.quantityPurchased,
      PurchaseColumn.rate => _rate(p),
      PurchaseColumn.amount => _amount(p),
      PurchaseColumn.sync => p.syncStatus == BatchSyncStatus.synced ? 1.0 : 0.0,
      _ => p.productName.toLowerCase(),
    };
    return key as Comparable<Object>;
  }

  void _sortBy(PurchaseColumn column) {
    setState(() {
      if (_sort == column) {
        _ascending = !_ascending;
      } else {
        _sort = column;
        // Names read from A, dates and figures from the newest or largest.
        _ascending = !column.isNumber && column != PurchaseColumn.date;
      }
      _page = 0;
    });
    _toTop();
  }

  void _openPage(int page) {
    setState(() => _page = page);
    _toTop();
  }

  void _toTop() {
    if (_rows.hasClients) _rows.jumpTo(0);
  }

  // ── Layout ──

  List<PurchaseColumn> get _columns => [
    for (final c in PurchaseColumn.values)
      if (!_hidden.contains(c)) c,
  ];

  /// Fixed width, or the smallest width of a column that grows.
  double _width(PurchaseColumn column) => switch (column) {
    PurchaseColumn.date => 106,
    PurchaseColumn.product => 170,
    PurchaseColumn.company || PurchaseColumn.supplier => 112,
    PurchaseColumn.quantity => 112,
    PurchaseColumn.rate => 94,
    PurchaseColumn.amount => 118,
    PurchaseColumn.sync => 122,
  };

  int? _flex(PurchaseColumn column) => switch (column) {
    PurchaseColumn.product => 6,
    PurchaseColumn.company || PurchaseColumn.supplier => 4,
    _ => null,
  };

  String _label(PurchaseColumn column) => switch (column) {
    PurchaseColumn.date => _l.date,
    PurchaseColumn.product => _l.product,
    PurchaseColumn.company => _l.company,
    PurchaseColumn.supplier => _l.supplier,
    PurchaseColumn.quantity => _l.quantity,
    PurchaseColumn.rate => _l.rate,
    PurchaseColumn.amount => _l.amount,
    PurchaseColumn.sync => _l.syncColumn,
  };

  AppTextStyle _style(
    BuildContext context, {
    double size = 13,
    FontWeight weight = FontWeight.w500,
    Color? color,
  }) => AppTextStyle(
    fontFamily: 'Poppins',
    fontSize: size,
    fontWeight: weight,
    color: color ?? AppColors.primaryText(context),
    // Digits of equal width, so figures line up below each other.
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  /// One shell for the heading, the rows and the total, so they always line up.
  Widget _line({
    required double height,
    required bool syncIcon,
    required Widget check,
    required Widget Function(PurchaseColumn column) cell,
  }) {
    return SizedBox(
      height: height,
      child: Row(
        children: [
          SizedBox(width: _checkWidth, child: check),
          for (final column in _columns)
            if (_flex(column) case final flex?)
              Expanded(flex: flex, child: _cell(column, cell(column)))
            else
              SizedBox(
                width: syncIcon && column == PurchaseColumn.sync
                    ? _syncIconWidth
                    : _width(column),
                child: _cell(column, cell(column)),
              ),
        ],
      ),
    );
  }

  Widget _cell(PurchaseColumn column, Widget child) => Padding(
    padding: EdgeInsets.only(
      // Keeps the amount and the text after it apart.
      left: column == PurchaseColumn.sync ? 8 : 0,
      right: _gap,
    ),
    child: Align(
      alignment: column.isNumber ? Alignment.centerRight : Alignment.centerLeft,
      // A figure is made smaller, never cut off.
      child: column.isNumber
          ? FittedBox(fit: BoxFit.scaleDown, child: child)
          : child,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card(context),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.border(context)),
      ),
      child: Column(
        children: [
          _toolbar(context),
          Divider(height: 1, thickness: 1, color: AppColors.border(context)),
          if (widget.isLoading)
            Expanded(child: _skeleton(context))
          else if (widget.purchases.isEmpty)
            Expanded(child: widget.emptyState)
          else
            ..._table(context),
        ],
      ),
    );
  }

  List<Widget> _table(BuildContext context) {
    final sorted = _sorted();
    final pages = (sorted.length / PurchaseDesktopTable.pageSize).ceil();
    // Purchases can be deleted while the last page is open.
    final page = math.min(_page, pages - 1);
    final start = page * PurchaseDesktopTable.pageSize;
    final rows = sorted.sublist(
      start,
      math.min(start + PurchaseDesktopTable.pageSize, sorted.length),
    );
    return [
      Expanded(
        child: LayoutBuilder(
          builder: (context, size) {
            final full =
                _checkWidth + _columns.fold<double>(0, (a, c) => a + _width(c));
            final syncIcon =
                size.maxWidth < full && !_hidden.contains(PurchaseColumn.sync);
            final needed = syncIcon
                ? full - _width(PurchaseColumn.sync) + _syncIconWidth
                : full;
            final table = SizedBox(
              width: math.max(size.maxWidth, needed),
              child: Column(
                children: [
                  _head(context, rows, syncIcon),
                  Flexible(
                    child: RefreshIndicator(
                      color: AppColors.accent(context),
                      onRefresh: widget.onRefresh,
                      child: ListView.builder(
                        controller: _rows,
                        shrinkWrap: true,
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: rows.length,
                        itemBuilder: (context, i) =>
                            _row(context, rows[i], syncIcon),
                      ),
                    ),
                  ),
                  _total(context, syncIcon),
                ],
              ),
            );
            if (needed <= size.maxWidth) return table;
            return Scrollbar(
              controller: _sideways,
              thumbVisibility: true,
              notificationPredicate: (n) => n.metrics.axis == Axis.horizontal,
              child: SingleChildScrollView(
                controller: _sideways,
                scrollDirection: Axis.horizontal,
                child: table,
              ),
            );
          },
        ),
      ),
      Divider(height: 1, thickness: 1, color: AppColors.border(context)),
      _footer(context, shown: rows.length, page: page, pages: pages),
    ];
  }

  Widget _head(
    BuildContext context,
    List<PurchaseBatchEntity> rows,
    bool syncIcon,
  ) {
    final chosen = rows.where((p) => _selected.contains(p.id)).length;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.chipFill(context),
        border: Border(bottom: BorderSide(color: AppColors.border(context))),
      ),
      child: _line(
        height: 40,
        syncIcon: syncIcon,
        check: _checkbox(
          context,
          value: chosen == 0
              ? false
              : chosen == rows.length
              ? true
              : null,
          onChanged: () => setState(() {
            final ids = rows.map((p) => p.id);
            chosen == rows.length
                ? _selected.removeAll(ids)
                : _selected.addAll(ids);
          }),
        ),
        cell: (column) => _headCell(context, column),
      ),
    );
  }

  Widget _headCell(BuildContext context, PurchaseColumn column) {
    final active = _sort == column;
    final label = Text(
      _label(column),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: _style(
        context,
        size: 12,
        weight: active ? FontWeight.w700 : FontWeight.w600,
        color: active
            ? AppColors.primaryText(context)
            : AppColors.secondaryText(context),
      ),
    );
    final arrow = Icon(
      _ascending ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
      size: 14,
      color: AppColors.primaryText(context),
    );
    return InkWell(
      key: ValueKey('purchase-sort-${column.name}'),
      onTap: () => _sortBy(column),
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Before a figure's heading, so its right edge stays in line.
            if (active && column.isNumber) ...[arrow, const SizedBox(width: 4)],
            if (column.isNumber) label else Flexible(child: label),
            if (active && !column.isNumber) ...[const SizedBox(width: 4), arrow],
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, PurchaseBatchEntity p, bool syncIcon) {
    final selected = _selected.contains(p.id);
    return DecoratedBox(
      key: ValueKey('purchase-row-${p.id}'),
      decoration: BoxDecoration(
        color: selected ? AppColors.accentSoft(context, 0.08) : null,
        border: Border(bottom: BorderSide(color: AppColors.border(context))),
      ),
      child: InkWell(
        onTap: () => widget.onPurchaseTap(p),
        onLongPress: () => widget.onPurchaseMenu(p),
        onSecondaryTap: () => widget.onPurchaseMenu(p),
        child: _line(
          height: _compact ? 38 : 54,
          syncIcon: syncIcon,
          check: _checkbox(
            context,
            value: selected,
            onChanged: () => setState(() {
              selected ? _selected.remove(p.id) : _selected.add(p.id);
            }),
          ),
          cell: (column) => _rowCell(context, p, column, syncIcon),
        ),
      ),
    );
  }

  Widget _rowCell(
    BuildContext context,
    PurchaseBatchEntity p,
    PurchaseColumn column,
    bool syncIcon,
  ) {
    final muted = AppColors.secondaryText(context);
    switch (column) {
      case PurchaseColumn.date:
        final time = _timeFormat.format(p.purchaseDate);
        final date = _text(context, _dateFormat.format(p.purchaseDate));
        if (_compact) return _hint(time, date);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            date,
            Text(time, style: _style(context, size: 11, color: muted)),
          ],
        );
      case PurchaseColumn.product:
        final name = _text(context, p.productName, weight: FontWeight.w700);
        final chip = _returnChip(context, p);
        if (chip == null) return name;
        if (_compact) {
          return Row(
            children: [Flexible(child: name), const SizedBox(width: 8), chip],
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [name, const SizedBox(height: 2), chip],
        );
      case PurchaseColumn.company:
        return _text(context, p.companyName);
      case PurchaseColumn.supplier:
        return _text(context, p.supplierName ?? '');
      case PurchaseColumn.quantity:
        return Text.rich(
          TextSpan(
            text: Qty.formatDisplay(p.quantityPurchased),
            style: _style(context, weight: FontWeight.w700),
            children: [
              TextSpan(
                text: ' ${p.unit.trim()}',
                style: _style(context, color: muted),
              ),
            ],
          ),
          maxLines: 1,
        );
      case PurchaseColumn.rate:
        return Text(_money(_rate(p)), style: _style(context));
      case PurchaseColumn.amount:
        return Text(
          _money(_amount(p)),
          style: _style(context, weight: FontWeight.w700),
        );
      case PurchaseColumn.sync:
        final synced = p.syncStatus == BatchSyncStatus.synced;
        final label = synced ? _l.synced : _l.unsynced;
        final icon = SyncStatusIcon(isSynced: synced, padded: false);
        if (syncIcon) return _hint(label, icon);
        return Row(
          children: [
            icon,
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _style(context, size: 12, color: muted),
              ),
            ),
          ],
        );
    }
  }

  Widget _text(
    BuildContext context,
    String text, {
    FontWeight weight = FontWeight.w500,
  }) {
    final value = text.trim();
    final label = Text(
      value.isEmpty ? '—' : value,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: _style(
        context,
        weight: weight,
        color: value.isEmpty ? AppColors.mutedText(context) : null,
      ),
    );
    // The whole name, when the column is too narrow for it.
    return value.isEmpty ? label : _hint(value, label);
  }

  /// Shown under the mouse only, so a long press still reaches the row.
  Widget _hint(String message, Widget child) => Tooltip(
    message: message,
    triggerMode: TooltipTriggerMode.manual,
    waitDuration: const Duration(milliseconds: 500),
    child: child,
  );

  /// Goods that went back to the supplier. The quantities are in the tooltip.
  Widget? _returnChip(BuildContext context, PurchaseBatchEntity p) {
    final badge = PurchaseBatchReturnMath.badge(
      quantityReturned: p.quantityReturned,
      quantityPurchased: p.quantityPurchased,
    );
    if (badge == PurchaseBatchReturnBadge.none) return null;
    final full = badge == PurchaseBatchReturnBadge.fullyReturned;
    final color = full ? AppTheme.teal400 : AppTheme.toneAmber;
    return _hint(
      full
            ? '${_l.returnedLabel}: ${Qty.formatDisplay(p.quantityReturned)}'
            : '${_l.returnedQtyOfPurchased(Qty.formatDisplay(p.quantityReturned), Qty.formatDisplay(p.quantityPurchased))}'
                  '\n${_l.availableToReturn}: ${Qty.formatDisplay(p.quantityRemaining)}',
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          full ? _l.fullyReturned : _l.partialReturn,
          maxLines: 1,
          style: _style(context, size: 10, weight: FontWeight.w700),
        ),
      ),
    );
  }

  Widget _total(BuildContext context, bool syncIcon) {
    final (quantity, details) = _totalQuantity();
    final bold = _style(context, weight: FontWeight.w700);
    return ColoredBox(
      key: const ValueKey('purchase-table-total'),
      color: AppColors.chipFill(context),
      child: _line(
        height: 44,
        syncIcon: syncIcon,
        check: const SizedBox.shrink(),
        cell: (column) => switch (column) {
          PurchaseColumn.product => Text(_l.total, style: bold),
          PurchaseColumn.quantity => _hint(
            details,
            Text(quantity, style: bold),
          ),
          PurchaseColumn.amount => Text(
            _money(_sum(widget.purchases)),
            style: bold,
          ),
          _ => const SizedBox.shrink(),
        },
      ),
    );
  }

  Widget _footer(
    BuildContext context, {
    required int shown,
    required int page,
    required int pages,
  }) {
    final muted = _style(
      context,
      size: 12,
      color: AppColors.secondaryText(context),
    );
    // Only rows that are still in the list count.
    final chosen = widget.purchases
        .where((p) => _selected.contains(p.id))
        .toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
      child: Row(
        children: [
          Expanded(
            child: chosen.isEmpty
                ? Text(
                    _l.showingPurchases(shown, widget.purchases.length),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: muted,
                  )
                : Row(
                    children: [
                      Flexible(
                        child: Text(
                          '${_l.purchasesSelected(chosen.length)} · ${_money(_sum(chosen))}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _style(context, weight: FontWeight.w700),
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(_selected.clear),
                        child: Text(_l.clearText),
                      ),
                    ],
                  ),
          ),
          Text(_l.pageOfPages(page + 1, pages), style: muted),
          const SizedBox(width: 4),
          IconButton(
            key: const ValueKey('purchase-page-back'),
            onPressed: page > 0 ? () => _openPage(page - 1) : null,
            icon: const Icon(Icons.chevron_left_rounded, size: 20),
          ),
          IconButton(
            key: const ValueKey('purchase-page-next'),
            onPressed: page < pages - 1 ? () => _openPage(page + 1) : null,
            icon: const Icon(Icons.chevron_right_rounded, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _checkbox(
    BuildContext context, {
    required bool? value,
    required VoidCallback onChanged,
  }) => Checkbox(
    value: value,
    tristate: true,
    onChanged: (_) => onChanged(),
    activeColor: AppColors.action(context),
    checkColor: AppTheme.white,
    side: BorderSide(color: AppColors.mutedText(context), width: 1.2),
    visualDensity: VisualDensity.compact,
    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );

  // ── Toolbar ──

  Widget _toolbar(BuildContext context) {
    final buttons = [
      _toolButton(
        context,
        key: const ValueKey('purchase-table-compact'),
        icon: Icons.density_small_rounded,
        label: _l.compactRows,
        selected: _compact,
        onPressed: () {
          setState(() => _compact = !_compact);
          _saveLayout();
        },
      ),
      const SizedBox(width: 8),
      _columnsMenu(context),
    ];
    final filters = AppHorizontalChipStrip(
      framed: false,
      child: widget.filters,
    );
    return Padding(
      padding: const EdgeInsets.all(12),
      child: LayoutBuilder(
        builder: (context, size) {
          if (size.maxWidth >= 920) {
            return Row(
              children: [
                SizedBox(width: 270, child: _searchField(context)),
                const SizedBox(width: 12),
                Expanded(
                  child: Align(alignment: Alignment.centerLeft, child: filters),
                ),
                const SizedBox(width: 12),
                ...buttons,
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: _searchField(context)),
                  const SizedBox(width: 12),
                  ...buttons,
                ],
              ),
              const SizedBox(height: 10),
              filters,
            ],
          );
        },
      ),
    );
  }

  Widget _searchField(BuildContext context) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: color),
    );
    return SizedBox(
      height: 38,
      child: TextField(
        key: const ValueKey('purchase-table-search'),
        controller: _search,
        onChanged: widget.onSearchChanged,
        style: _style(context, color: AppColors.fieldText(context)),
        decoration: InputDecoration(
          hintText: _l.searchProductOrCompany,
          hintStyle: _style(context, color: AppColors.fieldHint(context)),
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 18,
            color: AppColors.secondaryText(context),
          ),
          suffixIcon: widget.searchQuery.isEmpty
              ? null
              : IconButton(
                  tooltip: _l.clearText,
                  icon: const Icon(Icons.close_rounded, size: 16),
                  onPressed: () {
                    _search.clear();
                    widget.onSearchChanged('');
                  },
                ),
          filled: true,
          fillColor: AppColors.card(context),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          enabledBorder: border(AppColors.border(context)),
          focusedBorder: border(AppColors.action(context)),
        ),
      ),
    );
  }

  Widget _toolButton(
    BuildContext context, {
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    bool selected = false,
  }) {
    final color = selected
        ? AppColors.actionBright(context)
        : AppColors.primaryText(context);
    return OutlinedButton.icon(
      key: key,
      onPressed: onPressed,
      icon: Icon(icon, size: 16, color: color),
      label: Text(
        label,
        style: _style(context, weight: FontWeight.w600, color: color),
      ),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 38),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        backgroundColor: selected ? AppColors.accentSoft(context, 0.1) : null,
        side: BorderSide(
          color: selected
              ? AppColors.action(context)
              : AppColors.border(context),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Widget _columnsMenu(BuildContext context) {
    return MenuAnchor(
      alignmentOffset: const Offset(0, 6),
      menuChildren: [
        for (final column in PurchaseColumn.values)
          CheckboxMenuButton(
            key: ValueKey('purchase-column-${column.name}'),
            value: !_hidden.contains(column),
            closeOnActivate: false,
            onChanged: column.canHide
                ? (show) {
                    setState(() {
                      show == true
                          ? _hidden.remove(column)
                          : _hidden.add(column);
                    });
                    _saveLayout();
                  }
                : null,
            child: Text(_label(column), style: _style(context)),
          ),
      ],
      builder: (context, menu, _) => _toolButton(
        context,
        key: const ValueKey('purchase-table-columns'),
        icon: Icons.view_column_outlined,
        label: _l.tableColumns,
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      ),
    );
  }

  Widget _skeleton(BuildContext context) => ListView.builder(
    physics: const NeverScrollableScrollPhysics(),
    itemCount: 8,
    itemBuilder: (context, _) => Container(
      height: 54,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border(context))),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.chipFill(context),
          borderRadius: BorderRadius.circular(6),
        ),
      ),
    ),
  );
}
