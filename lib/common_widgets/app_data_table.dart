import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/localization/app_localizations.dart';
import '../core/printing/pharmacy_print_columns.dart';
import '../core/services/language_service.dart';
import '../core/theme/app_theme.dart';
import '../core/ui/sync_status_icon.dart';
import '../core/utils/money_format.dart';
import 'app_horizontal_chip_strip.dart';

/// How a cell is drawn right now.
class AppTableLook {
  /// Small rows with one line.
  final bool compact;

  /// The table is narrower than its columns, so cells save room.
  final bool tight;

  /// Even the small widths do not fit: [AppTableColumn.dropsWhenNarrow].
  final bool narrow;

  const AppTableLook({
    required this.compact,
    required this.tight,
    this.narrow = false,
  });
}

class AppTableColumn<T> {
  /// Used for the keys and to remember that the column is hidden.
  final String id;
  final String label;

  /// Fixed width, or the smallest width when [flex] is set.
  final double width;
  final int? flex;

  /// Width in a table that is narrower than its columns.
  final double? tightWidth;
  final double gapBefore;

  /// Right-aligned, and made smaller instead of being cut off.
  final bool isNumber;
  final bool canHide;
  final bool hiddenAtFirst;

  /// Left out when the small widths do not fit either. Another cell then has to
  /// show it, see [AppTableLook.narrow].
  final bool dropsWhenNarrow;

  /// First press on the heading: newest or largest first.
  final bool descendingFirst;

  /// Null: the heading cannot sort, except for the order the rows come in.
  final Comparable<Object>? Function(T row)? sortKey;
  final Widget Function(BuildContext context, T row, AppTableLook look) cell;

  /// Cell of the total row. It describes all rows, not only this page.
  final Widget Function(BuildContext context)? total;

  const AppTableColumn({
    required this.id,
    required this.label,
    required this.width,
    required this.cell,
    this.flex,
    this.tightWidth,
    this.gapBefore = 0,
    this.isNumber = false,
    this.canHide = true,
    this.hiddenAtFirst = false,
    this.dropsWhenNarrow = false,
    bool? descendingFirst,
    this.sortKey,
    this.total,
  }) : descendingFirst = descendingFirst ?? isNumber;
}

/// The list of a page on wide desktop windows: toolbar, table, total and pages
/// in one card. It only shows. The page owns the search and the filters, so its
/// summary, this table and its report always describe the same rows.
class AppDataTable<T> extends StatefulWidget {
  static const int pageSize = 50;

  /// Short name of the list, used for keys and to remember the layout.
  final String id;

  /// Already filtered and searched.
  final List<T> rows;
  final Object Function(T row) rowId;
  final List<AppTableColumn<T>> columns;

  /// Column and direction in which [rows] arrive. Null: an order of its own.
  final String? sortedBy;
  final bool sortedAscending;

  /// Called when the user sorts, for pages that also use the order elsewhere.
  final void Function(String columnId, bool ascending)? onSort;

  /// Gives the rows a tick box. Ticked rows are only added up.
  final double Function(T row)? amountOf;
  final bool isLoading;

  /// Shown instead of the rows when nothing matches.
  final Widget emptyState;

  /// Changes with every filter. A new value starts again at page 1.
  final Object filterKey;

  /// Null: the list has no search.
  final ValueChanged<String>? onSearchChanged;
  final String searchQuery;
  final String searchHint;

  /// Filters of the page, drawn inside the toolbar.
  final Widget? filters;

  /// Many filters get a line of their own.
  final bool filtersBelow;
  final List<Widget> toolbarActions;
  final Future<void> Function() onRefresh;
  final ValueChanged<T>? onRowTap;

  /// Right-click or long press.
  final ValueChanged<T>? onRowMenu;

  /// Opened part below a row, or null while it is closed.
  final Widget? Function(BuildContext context, T row)? details;

  /// Text at the bottom. Null: "Showing 50 of 120".
  final String Function(int shown, int total)? showingLabel;
  final AppLocalizations? localizations;

  const AppDataTable({
    super.key,
    required this.id,
    required this.rows,
    required this.rowId,
    required this.columns,
    required this.emptyState,
    required this.filterKey,
    required this.onRefresh,
    this.sortedBy,
    this.sortedAscending = false,
    this.onSort,
    this.amountOf,
    this.isLoading = false,
    this.onSearchChanged,
    this.searchQuery = '',
    this.searchHint = '',
    this.filters,
    this.filtersBelow = false,
    this.toolbarActions = const [],
    this.onRowTap,
    this.onRowMenu,
    this.details,
    this.showingLabel,
    this.localizations,
  });

  @override
  State<AppDataTable<T>> createState() => _AppDataTableState<T>();
}

class _AppDataTableState<T> extends State<AppDataTable<T>> {
  static const double _checkWidth = 48;
  static const double _gap = 12;

  late final _search = TextEditingController(text: widget.searchQuery);
  final _rows = ScrollController();
  final _sideways = ScrollController();

  late String? _sort = widget.sortedBy;
  late bool _ascending = widget.sortedAscending;
  int _page = 0;
  bool _compact = false;

  /// Set by the table's layout, before its heading and rows are built.
  bool _narrow = false;
  late Set<String> _hidden = {
    for (final c in widget.columns)
      if (c.canHide && c.hiddenAtFirst) c.id,
  };
  final Set<Object> _selected = {};

  String get _compactKey => '${widget.id}_table_compact';
  String get _hiddenKey => '${widget.id}_table_hidden_columns';
  bool get _ticks => widget.amountOf != null;
  double get _leading => _ticks ? _checkWidth : 16;

  AppLocalizations get _l =>
      widget.localizations ??
      AppLocalizations.of(LanguageService.instance.currentLanguage);

  @override
  void initState() {
    super.initState();
    _loadLayout();
  }

  @override
  void didUpdateWidget(covariant AppDataTable<T> old) {
    super.didUpdateWidget(old);
    if (old.filterKey != widget.filterKey) _page = 0;
    // The page cleared the search itself, for example with "Clear filters".
    if (old.searchQuery != widget.searchQuery &&
        _search.text != widget.searchQuery) {
      _search.text = widget.searchQuery;
    }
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
    final hidden = prefs.getStringList(_hiddenKey);
    setState(() {
      _compact = prefs.getBool(_compactKey) ?? false;
      if (hidden != null) {
        _hidden = {
          for (final c in widget.columns)
            if (c.canHide && hidden.contains(c.id)) c.id,
        };
      }
    });
  }

  Future<void> _saveLayout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_compactKey, _compact);
    await prefs.setStringList(_hiddenKey, _hidden.toList());
  }

  double _sum(Iterable<T> rows) =>
      rows.fold(0.0, (total, row) => total + widget.amountOf!(row));

  List<T> _sorted() {
    final list = widget.rows;
    final column = widget.columns.where((c) => c.id == _sort).firstOrNull;
    if (column == null) return list;
    final keyOf = column.sortKey;
    if (keyOf == null) {
      return _ascending == widget.sortedAscending
          ? list
          : list.reversed.toList();
    }
    final keyed = [
      for (var i = 0; i < list.length; i++) (i, keyOf(list[i]), list[i]),
    ];
    keyed.sort((a, b) {
      final x = a.$2, y = b.$2;
      // Rows without a value stand at the end either way.
      if (x == null || y == null) {
        if (x == null && y == null) return a.$1.compareTo(b.$1);
        return x == null ? 1 : -1;
      }
      final c = x.compareTo(y);
      // Equal values keep the order in which they came.
      if (c == 0) return a.$1.compareTo(b.$1);
      return _ascending ? c : -c;
    });
    return [for (final k in keyed) k.$3];
  }

  void _sortBy(AppTableColumn<T> column) {
    setState(() {
      if (_sort == column.id) {
        _ascending = !_ascending;
      } else {
        _sort = column.id;
        _ascending = !column.descendingFirst;
      }
      _page = 0;
    });
    widget.onSort?.call(column.id, _ascending);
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

  List<AppTableColumn<T>> get _columns => [
    for (final c in widget.columns)
      if (!_hidden.contains(c.id)) c,
  ];

  /// One shell for the heading, the rows and the total, so they always line up.
  Widget _line({
    required double height,
    required bool tight,
    required Widget? check,
    required Widget Function(AppTableColumn<T> column) cell,
  }) {
    return SizedBox(
      height: height,
      child: Row(
        children: [
          SizedBox(width: _leading, child: check),
          for (final column in _columns)
            if (_narrow && column.dropsWhenNarrow)
              const SizedBox.shrink()
            else if (column.flex case final flex?)
              Expanded(flex: flex, child: _cell(column, cell(column)))
            else
              SizedBox(
                width: tight ? column.tightWidth ?? column.width : column.width,
                child: _cell(column, cell(column)),
              ),
        ],
      ),
    );
  }

  Widget _cell(AppTableColumn<T> column, Widget child) => Padding(
    padding: EdgeInsets.only(left: column.gapBefore, right: _gap),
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
          else if (widget.rows.isEmpty)
            Expanded(child: widget.emptyState)
          else
            ..._table(context),
        ],
      ),
    );
  }

  List<Widget> _table(BuildContext context) {
    final sorted = _sorted();
    final pages = (sorted.length / AppDataTable.pageSize).ceil();
    // Rows can be deleted while the last page is open.
    final page = math.min(_page, pages - 1);
    final start = page * AppDataTable.pageSize;
    final rows = sorted.sublist(
      start,
      math.min(start + AppDataTable.pageSize, sorted.length),
    );
    return [
      Expanded(
        child: LayoutBuilder(
          builder: (context, size) {
            double sumOf(double Function(AppTableColumn<T> c) width) =>
                _columns.fold(_leading, (total, c) => total + width(c));
            final full = sumOf((c) => c.width);
            final tight = size.maxWidth < full;
            double small(AppTableColumn<T> c) => c.tightWidth ?? c.width;
            _narrow = tight && size.maxWidth < sumOf(small);
            final needed = !tight
                ? full
                : sumOf((c) => _narrow && c.dropsWhenNarrow ? 0 : small(c));
            final table = SizedBox(
              width: math.max(size.maxWidth, needed),
              child: Column(
                children: [
                  _head(context, rows, tight),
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
                            _row(context, rows[i], tight),
                      ),
                    ),
                  ),
                  if (widget.columns.any((c) => c.total != null))
                    _total(context, tight),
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

  Widget _head(BuildContext context, List<T> rows, bool tight) {
    final ids = rows.map(widget.rowId).toList();
    final chosen = ids.where(_selected.contains).length;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.chipFill(context),
        border: Border(bottom: BorderSide(color: AppColors.border(context))),
      ),
      child: _line(
        height: 40,
        tight: tight,
        check: !_ticks
            ? null
            : _checkbox(
                context,
                value: chosen == 0
                    ? false
                    : chosen == rows.length
                    ? true
                    : null,
                onChanged: () => setState(() {
                  chosen == rows.length
                      ? _selected.removeAll(ids)
                      : _selected.addAll(ids);
                }),
              ),
        cell: (column) => _headCell(context, column),
      ),
    );
  }

  Widget _headCell(BuildContext context, AppTableColumn<T> column) {
    final active = _sort == column.id;
    final sortable = column.sortKey != null || column.id == widget.sortedBy;
    final label = Text(
      column.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TableCells.style(
        context,
        size: 12,
        weight: active ? FontWeight.w700 : FontWeight.w600,
        color: active
            ? AppColors.primaryText(context)
            : AppColors.secondaryText(context),
      ),
    );
    if (!sortable) return label;
    final arrow = Icon(
      _ascending ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
      size: 14,
      color: AppColors.primaryText(context),
    );
    return InkWell(
      key: ValueKey('${widget.id}-sort-${column.id}'),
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
            if (active && !column.isNumber) ...[
              const SizedBox(width: 4),
              arrow,
            ],
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, T row, bool tight) {
    final id = widget.rowId(row);
    final selected = _selected.contains(id);
    final look = AppTableLook(
      compact: _compact,
      tight: tight,
      narrow: _narrow,
    );
    final menu = widget.onRowMenu == null ? null : () => widget.onRowMenu!(row);
    final line = InkWell(
      onTap: widget.onRowTap == null ? null : () => widget.onRowTap!(row),
      onLongPress: menu,
      onSecondaryTap: menu,
      child: _line(
        height: _compact ? 38 : 54,
        tight: tight,
        check: !_ticks
            ? null
            : _checkbox(
                context,
                value: selected,
                onChanged: () => setState(() {
                  selected ? _selected.remove(id) : _selected.add(id);
                }),
              ),
        cell: (column) => column.cell(context, row, look),
      ),
    );
    final details = widget.details?.call(context, row);
    return DecoratedBox(
      key: ValueKey('${widget.id}-row-$id'),
      decoration: BoxDecoration(
        color: selected ? AppColors.accentSoft(context, 0.08) : null,
        border: Border(bottom: BorderSide(color: AppColors.border(context))),
      ),
      child: details == null
          ? line
          : Column(mainAxisSize: MainAxisSize.min, children: [line, details]),
    );
  }

  Widget _total(BuildContext context, bool tight) => ColoredBox(
    key: ValueKey('${widget.id}-table-total'),
    color: AppColors.chipFill(context),
    child: _line(
      height: 44,
      tight: tight,
      check: null,
      cell: (column) => column.total?.call(context) ?? const SizedBox.shrink(),
    ),
  );

  Widget _footer(
    BuildContext context, {
    required int shown,
    required int page,
    required int pages,
  }) {
    final muted = TableCells.style(
      context,
      size: 12,
      color: AppColors.secondaryText(context),
    );
    // Only rows that are still in the list count.
    final chosen = _selected.isEmpty
        ? <T>[]
        : widget.rows
              .where((r) => _selected.contains(widget.rowId(r)))
              .toList();
    final showing = widget.showingLabel ?? _l.showingRows;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
      child: Row(
        children: [
          Expanded(
            child: chosen.isEmpty
                ? Text(
                    showing(shown, widget.rows.length),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: muted,
                  )
                : Row(
                    children: [
                      Flexible(
                        child: Text(
                          '${_l.purchasesSelected(chosen.length)} · ${TableCells.rupee(_sum(chosen))}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TableCells.style(
                            context,
                            weight: FontWeight.w700,
                          ),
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
            key: ValueKey('${widget.id}-page-back'),
            onPressed: page > 0 ? () => _openPage(page - 1) : null,
            icon: const Icon(Icons.chevron_left_rounded, size: 20),
          ),
          IconButton(
            key: ValueKey('${widget.id}-page-next'),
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
      for (final action in widget.toolbarActions) ...[
        action,
        const SizedBox(width: 8),
      ],
      AppTableButton(
        key: ValueKey('${widget.id}-table-compact'),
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
    final filters = widget.filters == null
        ? null
        : AppHorizontalChipStrip(framed: false, child: widget.filters!);
    final search = widget.onSearchChanged == null
        ? null
        : _searchField(context);
    return Padding(
      padding: const EdgeInsets.all(12),
      child: LayoutBuilder(
        builder: (context, size) {
          if (filters == null ||
              (size.maxWidth >= 920 && !widget.filtersBelow)) {
            return Row(
              children: [
                if (search != null) ...[
                  SizedBox(width: filters == null ? 340 : 270, child: search),
                  const SizedBox(width: 12),
                ],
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
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: search,
                      ),
                    ),
                  ),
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
        key: ValueKey('${widget.id}-table-search'),
        controller: _search,
        onChanged: widget.onSearchChanged,
        style: TableCells.style(context, color: AppColors.fieldText(context)),
        decoration: InputDecoration(
          hintText: widget.searchHint,
          hintStyle: TableCells.style(
            context,
            color: AppColors.fieldHint(context),
          ),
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
                    widget.onSearchChanged!('');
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

  Widget _columnsMenu(BuildContext context) {
    return MenuAnchor(
      alignmentOffset: const Offset(0, 6),
      menuChildren: [
        for (final column in widget.columns.where((c) => c.label.isNotEmpty))
          CheckboxMenuButton(
            key: ValueKey('${widget.id}-column-${column.id}'),
            value: !_hidden.contains(column.id),
            closeOnActivate: false,
            onChanged: column.canHide
                ? (show) {
                    setState(() {
                      show == true
                          ? _hidden.remove(column.id)
                          : _hidden.add(column.id);
                    });
                    _saveLayout();
                  }
                : null,
            child: Text(column.label, style: TableCells.style(context)),
          ),
      ],
      builder: (context, menu, _) => AppTableButton(
        key: ValueKey('${widget.id}-table-columns'),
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

/// Button or switch of the table toolbar.
class AppTableButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onPressed;

  const AppTableButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? AppColors.actionBright(context)
        : AppColors.primaryText(context);
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 16, color: color),
      label: Text(
        label,
        style: TableCells.style(context, weight: FontWeight.w600, color: color),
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
}

/// Joined choices of the table toolbar, one of them selected.
class AppTableSegments<V> extends StatelessWidget {
  final List<(V value, String label)> options;
  final V selected;
  final ValueChanged<V> onSelected;

  const AppTableSegments({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 38,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.chipFill(context),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (value, label) in options)
            Material(
              color: value == selected
                  ? AppColors.action(context)
                  : AppTheme.transparent,
              borderRadius: BorderRadius.circular(8),
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => onSelected(value),
                child: Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  alignment: Alignment.center,
                  child: Text(
                    label,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: value == selected
                          ? AppTheme.white
                          : AppColors.secondaryText(context),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Choice from a longer list, such as a category.
class AppTablePicker<V> extends StatelessWidget {
  final IconData icon;
  final List<(V value, String label)> options;
  final V selected;
  final ValueChanged<V> onSelected;

  const AppTablePicker({
    super.key,
    required this.icon,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final current = options.where((o) => o.$1 == selected).firstOrNull;
    return MenuAnchor(
      alignmentOffset: const Offset(0, 6),
      style: const MenuStyle(
        maximumSize: WidgetStatePropertyAll(Size(320, 380)),
      ),
      menuChildren: [
        for (final (value, label) in options)
          MenuItemButton(
            onPressed: () => onSelected(value),
            trailingIcon: value == selected
                ? const Icon(Icons.check_rounded, size: 16)
                : null,
            child: Text(label, style: TableCells.style(context)),
          ),
      ],
      builder: (context, menu, _) => AppTableButton(
        icon: icon,
        label: (current ?? options.first).$2,
        // The first choice is "all".
        selected: current != null && current != options.first,
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      ),
    );
  }
}

/// Shown in the table when there is nothing to list.
class AppTableEmpty extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const AppTableEmpty({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle = '',
  });

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 44, color: AppColors.mutedText(context)),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TableCells.style(context, size: 16, weight: FontWeight.w700),
          ),
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TableCells.style(
                context,
                color: AppColors.secondaryText(context),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

/// The cells that all tables share.
abstract final class TableCells {
  static final _dateFormat = DateFormat('dd MMM yyyy');
  static final _timeFormat = DateFormat('hh:mm a');

  static AppTextStyle style(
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

  static String rupee(num value) => MoneyFormat.rupee(
    value,
  ).replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+\.)'), (m) => '${m[1]},');

  /// Shown under the mouse only, so a long press still reaches the row.
  static Widget hint(String message, Widget child) => Tooltip(
    message: message,
    triggerMode: TooltipTriggerMode.manual,
    waitDuration: const Duration(milliseconds: 500),
    child: child,
  );

  static Widget text(
    BuildContext context,
    String? text, {
    FontWeight weight = FontWeight.w500,
    Color? color,
  }) {
    final value = (text ?? '').trim();
    final label = Text(
      value.isEmpty ? '—' : value,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style(
        context,
        weight: weight,
        color: value.isEmpty ? AppColors.mutedText(context) : color,
      ),
    );
    // The whole text, when the column is too narrow for it.
    return value.isEmpty ? label : hint(value, label);
  }

  static Widget money(
    BuildContext context,
    num value, {
    bool bold = false,
    Color? color,
  }) => Text(
    rupee(value),
    style: style(
      context,
      weight: bold ? FontWeight.w700 : FontWeight.w500,
      color: color,
    ),
  );

  /// "B-102 +1" with "Exp 03/27" below it. [more] counts the batches that are
  /// not named, [details] is the text under the mouse.
  static Widget batch(
    BuildContext context,
    AppLocalizations l, {
    required String? name,
    DateTime? expiry,
    int more = 0,
    required String details,
    required AppTableLook look,
  }) {
    final label = (name ?? '').trim();
    final empty = label.isEmpty;
    final first = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            empty ? '—' : label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style(
              context,
              color: empty ? AppColors.mutedText(context) : null,
            ),
          ),
        ),
        if (more > 0)
          Text(
            ' +$more',
            style: style(context, color: AppColors.secondaryText(context)),
          ),
      ],
    );
    final cell = look.compact || expiry == null
        ? first
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              first,
              Text(
                '${l.pdfBillExp} ${PharmacyPrintColumns.formatExpiry(expiry)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style(
                  context,
                  size: 11,
                  color: AppColors.secondaryText(context),
                ),
              ),
            ],
          );
    return details.isEmpty ? cell : hint(details, cell);
  }

  /// Number and expiry of one batch in one line, without what is missing.
  static String batchLine(
    AppLocalizations l,
    String? name,
    DateTime? expiry,
  ) => [
    if ((name ?? '').trim().isNotEmpty) name!.trim(),
    if (expiry != null)
      '${l.pdfBillExp} ${PharmacyPrintColumns.formatExpiry(expiry)}',
  ].join(' · ');

  /// Main text with a smaller line or [chip] below it. In small rows the line
  /// moves into the tooltip and the chip beside the text.
  static Widget title(
    BuildContext context,
    String? main, {
    String? sub,
    Widget? chip,
    required AppTableLook look,
  }) {
    final below = (sub ?? '').trim();
    Widget name = text(context, main, weight: FontWeight.w700);
    if (look.compact) {
      if (below.isNotEmpty) name = hint(below, name);
      if (chip == null) return name;
      return Row(
        children: [
          Flexible(child: name),
          const SizedBox(width: 8),
          chip,
        ],
      );
    }
    if (below.isEmpty && chip == null) return name;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        name,
        if (chip != null) ...[
          const SizedBox(height: 2),
          chip,
        ] else
          Text(
            below,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style(
              context,
              size: 11,
              color: AppColors.secondaryText(context),
            ),
          ),
      ],
    );
  }

  static Widget date(
    BuildContext context,
    DateTime? value, {
    bool withTime = false,
    required AppTableLook look,
  }) {
    if (value == null) return text(context, null);
    final day = Text(
      _dateFormat.format(value),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style(context),
    );
    if (!withTime) return day;
    final time = _timeFormat.format(value);
    if (look.compact) return hint(time, day);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        day,
        Text(
          time,
          style: style(
            context,
            size: 11,
            color: AppColors.secondaryText(context),
          ),
        ),
      ],
    );
  }

  static Widget chip(
    BuildContext context,
    String label,
    Color color, {
    String? message,
  }) {
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style(context, size: 10, weight: FontWeight.w700),
      ),
    );
    return message == null ? chip : hint(message, chip);
  }

  static Widget sync(
    BuildContext context,
    bool synced,
    AppLocalizations l, {
    required AppTableLook look,
  }) {
    final label = synced ? l.synced : l.unsynced;
    final icon = SyncStatusIcon(isSynced: synced, padded: false);
    if (look.tight) return hint(label, icon);
    return Row(
      children: [
        icon,
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style(
              context,
              size: 12,
              color: AppColors.secondaryText(context),
            ),
          ),
        ),
      ],
    );
  }

  /// "Synced" column, the same in every table.
  static AppTableColumn<T> syncColumn<T>(
    AppLocalizations l,
    bool Function(T row) isSynced,
  ) => AppTableColumn<T>(
    id: 'sync',
    label: l.syncColumn,
    width: 122,
    tightWidth: 64,
    gapBefore: 8,
    sortKey: (row) => isSynced(row) ? 1 : 0,
    cell: (context, row, look) => sync(context, isSynced(row), l, look: look),
  );

  /// Last column, with the buttons of a row. They stand on the right, so the
  /// same buttons of all rows are below each other.
  static AppTableColumn<T> actionsColumn<T>(
    AppLocalizations l, {
    required double width,
    required List<Widget> Function(BuildContext context, T row) buttons,
  }) => AppTableColumn<T>(
    id: 'actions',
    label: l.tableActions,
    width: width,
    isNumber: true,
    canHide: false,
    cell: (context, row, _) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, button) in buttons(context, row).indexed) ...[
          if (i > 0) const SizedBox(width: 4),
          button,
        ],
      ],
    ),
  );

  /// The most important button of a row, with its name.
  static Widget mainAction(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) => Material(
    color: AppColors.action(context),
    borderRadius: BorderRadius.circular(8),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: AppTheme.white),
            const SizedBox(width: 4),
            Text(
              label,
              style: style(
                context,
                size: 12,
                weight: FontWeight.w700,
                color: AppTheme.white,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  /// Codes such as 9 and 10 in the order of their numbers.
  static String codeKey(Object? code) =>
      (code ?? '').toString().trim().toLowerCase().padLeft(16, '0');

  /// Small button at the end of a row. Null [onTap]: busy.
  static Widget action(
    BuildContext context, {
    required IconData icon,
    required String tooltip,
    required VoidCallback? onTap,
    Color? color,
    bool busy = false,
  }) {
    final tint = color ?? AppColors.secondaryText(context);
    return Tooltip(
      message: tooltip,
      child: InkResponse(
        onTap: busy ? null : onTap,
        radius: 18,
        child: SizedBox.square(
          dimension: 30,
          child: Center(
            child: busy
                ? SizedBox.square(
                    dimension: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: tint,
                    ),
                  )
                : Icon(icon, size: 17, color: tint),
          ),
        ),
      ),
    );
  }
}
