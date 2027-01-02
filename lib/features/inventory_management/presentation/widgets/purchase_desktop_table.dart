import 'package:flutter/material.dart';

import '../../../../common_widgets/app_data_table.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/qty.dart';
import '../../domain/utils/purchase_batch_return_math.dart';
import '../../domain/utils/purchase_totals_math.dart';
import '../../offline/entities/purchase_batch_entity.dart';
import 'purchase_list_widget.dart';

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

/// Purchase list of wide desktop windows. Every amount comes from
/// [PurchaseTotalsMath], as on the cards and in the summary.
class PurchaseDesktopTable extends StatelessWidget {
  /// Already filtered and searched, newest first.
  final List<PurchaseBatchEntity> purchases;

  /// Invoice grand totals (incl. GST) keyed by batch local id.
  final Map<int, double> invoiceTotalsByBatchId;
  final AppLocalizations localizations;
  final bool isLoading;

  /// Period and supplier filters, drawn inside the toolbar.
  final Widget filters;
  final Widget emptyState;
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

  AppLocalizations get _l => localizations;

  double _amount(PurchaseBatchEntity p) => PurchaseTotalsMath.displayLineTotal(
    quantityPurchased: p.quantityPurchased,
    purchasePrice: p.purchasePrice,
    invoiceTotalAmount: invoiceTotalsByBatchId[p.id],
  );

  double _rate(PurchaseBatchEntity p) => PurchaseTotalsMath.displayUnitPrice(
    quantityPurchased: p.quantityPurchased,
    purchasePrice: p.purchasePrice,
    invoiceTotalAmount: invoiceTotalsByBatchId[p.id],
  );

  /// Quantity of all rows, and how much of it is in each unit. Kilograms and
  /// pieces cannot be added, so then only the units are given.
  (String, String) _totalQuantity() {
    final byUnit = <String, double>{};
    final names = <String, String>{};
    for (final p in purchases) {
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

  /// Goods that went back to the supplier. The quantities are in the tooltip.
  Widget? _returnChip(BuildContext context, PurchaseBatchEntity p) {
    final badge = PurchaseBatchReturnMath.badge(
      quantityReturned: p.quantityReturned,
      quantityPurchased: p.quantityPurchased,
    );
    if (badge == PurchaseBatchReturnBadge.none) return null;
    final full = badge == PurchaseBatchReturnBadge.fullyReturned;
    final returned = Qty.formatDisplay(p.quantityReturned);
    return TableCells.chip(
      context,
      full ? _l.fullyReturned : _l.partialReturn,
      full ? AppTheme.teal400 : AppTheme.toneAmber,
      message: full
          ? '${_l.returnedLabel}: $returned'
          : '${_l.returnedQtyOfPurchased(returned, Qty.formatDisplay(p.quantityPurchased))}'
                '\n${_l.availableToReturn}: ${Qty.formatDisplay(p.quantityRemaining)}',
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppDataTable<PurchaseBatchEntity>(
      id: 'purchase',
      rows: purchases,
      rowId: (p) => p.id,
      localizations: _l,
      sortedBy: 'date',
      amountOf: _amount,
      isLoading: isLoading,
      filters: filters,
      emptyState: emptyState,
      filterKey: filterKey,
      searchQuery: searchQuery,
      searchHint: _l.searchProductOrCompany,
      onSearchChanged: onSearchChanged,
      onRefresh: onRefresh,
      onRowTap: onPurchaseTap,
      onRowMenu: onPurchaseMenu,
      showingLabel: _l.showingPurchases,
      columns: [
        AppTableColumn(
          id: 'date',
          label: _l.date,
          width: 106,
          descendingFirst: true,
          cell: (context, p, look) => TableCells.date(
            context,
            p.purchaseDate,
            withTime: true,
            look: look,
          ),
        ),
        AppTableColumn(
          id: 'product',
          label: _l.product,
          width: 170,
          tightWidth: 150,
          flex: 6,
          canHide: false,
          sortKey: (p) => p.productName.toLowerCase(),
          cell: (context, p, look) => TableCells.title(
            context,
            p.productName,
            chip: _returnChip(context, p),
            look: look,
          ),
          total: (context) => TableCells.text(
            context,
            _l.total,
            weight: FontWeight.w700,
          ),
        ),
        AppTableColumn(
          id: 'batch',
          label: _l.batch,
          width: 112,
          tightWidth: 88,
          sortKey: (p) => TableCells.codeKey(p.batchNumber?.trim()),
          cell: (context, p, look) => TableCells.batch(
            context,
            _l,
            name: p.batchNumber,
            expiry: p.expiryDate,
            details: TableCells.batchLine(_l, p.batchNumber, p.expiryDate),
            look: look,
          ),
        ),
        AppTableColumn(
          id: 'company',
          label: _l.company,
          width: 112,
          tightWidth: 94,
          flex: 4,
          sortKey: (p) => p.companyName.toLowerCase(),
          cell: (context, p, _) => TableCells.text(context, p.companyName),
        ),
        AppTableColumn(
          id: 'supplier',
          label: _l.supplier,
          width: 112,
          tightWidth: 94,
          flex: 4,
          sortKey: (p) => (p.supplierName ?? '').toLowerCase(),
          cell: (context, p, _) => TableCells.text(context, p.supplierName),
        ),
        AppTableColumn(
          id: 'quantity',
          label: _l.quantity,
          width: 112,
          tightWidth: 98,
          isNumber: true,
          sortKey: (p) => p.quantityPurchased,
          cell: (context, p, _) => Text.rich(
            TextSpan(
              text: Qty.formatDisplay(p.quantityPurchased),
              style: TableCells.style(context, weight: FontWeight.w700),
              children: [
                TextSpan(
                  text: ' ${p.unit.trim()}',
                  style: TableCells.style(
                    context,
                    color: AppColors.secondaryText(context),
                  ),
                ),
              ],
            ),
            maxLines: 1,
          ),
          total: (context) {
            final (quantity, details) = _totalQuantity();
            return TableCells.hint(
              details,
              Text(
                quantity,
                style: TableCells.style(context, weight: FontWeight.w700),
              ),
            );
          },
        ),
        AppTableColumn(
          id: 'rate',
          label: _l.rate,
          width: 94,
          tightWidth: 84,
          isNumber: true,
          sortKey: _rate,
          cell: (context, p, _) => TableCells.money(context, _rate(p)),
        ),
        AppTableColumn(
          id: 'amount',
          label: _l.amount,
          width: 118,
          tightWidth: 104,
          isNumber: true,
          canHide: false,
          sortKey: _amount,
          cell: (context, p, _) =>
              TableCells.money(context, _amount(p), bold: true),
          total: (context) => TableCells.money(
            context,
            PurchaseTotalsMath.sumDisplayLineTotals(purchases.map(_amount)),
            bold: true,
          ),
        ),
        TableCells.syncColumn(
          _l,
          (p) => p.syncStatus == BatchSyncStatus.synced,
        ),
      ],
    );
  }
}
