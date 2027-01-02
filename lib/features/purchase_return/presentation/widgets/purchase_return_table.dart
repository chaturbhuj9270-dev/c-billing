import 'package:flutter/material.dart';

import '../../../../common_widgets/app_data_table.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/money_format.dart';
import '../../domain/entities/purchase_return.dart';

/// Return history of wide desktop windows. A press on a row shows its items.
class PurchaseReturnTable extends StatefulWidget {
  final List<PurchaseReturn> returns;
  final bool isLoading;
  final AppLocalizations localizations;
  final Future<void> Function() onRefresh;

  const PurchaseReturnTable({
    super.key,
    required this.returns,
    required this.isLoading,
    required this.localizations,
    required this.onRefresh,
  });

  @override
  State<PurchaseReturnTable> createState() => _PurchaseReturnTableState();
}

class _PurchaseReturnTableState extends State<PurchaseReturnTable> {
  final Set<String> _openReturns = {};

  @override
  Widget build(BuildContext context) {
    final l = widget.localizations;
    return AppDataTable<PurchaseReturn>(
      id: 'purchase_return',
      rows: widget.returns,
      rowId: (r) => r.id,
      localizations: l,
      sortedBy: 'date',
      amountOf: (r) => r.totalAmount,
      isLoading: widget.isLoading,
      emptyState: AppTableEmpty(
        icon: Icons.history,
        title: l.noReturnsYet,
        subtitle: l.processFirstReturn,
      ),
      filterKey: '',
      onRefresh: widget.onRefresh,
      onRowTap: (r) => setState(() {
        if (!_openReturns.remove(r.id)) _openReturns.add(r.id);
      }),
      details: (context, r) =>
          _openReturns.contains(r.id) ? _buildReturnedItems(r) : null,
      columns: [
        AppTableColumn(
          id: 'date',
          label: l.date,
          width: 112,
          descendingFirst: true,
          sortKey: (r) => r.returnDate,
          cell: (context, r, look) =>
              TableCells.date(context, r.returnDate, look: look),
        ),
        AppTableColumn(
          id: 'supplier',
          label: l.supplier,
          width: 170,
          flex: 4,
          canHide: false,
          sortKey: (r) => r.supplierName.toLowerCase(),
          cell: (context, r, look) =>
              TableCells.title(context, r.supplierName, look: look),
          total: (context) =>
              TableCells.text(context, l.total, weight: FontWeight.w700),
        ),
        AppTableColumn(
          id: 'products',
          label: l.products,
          width: 180,
          flex: 5,
          cell: (context, r, _) => TableCells.text(
            context,
            r.items.map((item) => item.productName).join(', '),
          ),
        ),
        AppTableColumn(
          id: 'items',
          label: l.items,
          width: 80,
          isNumber: true,
          sortKey: (r) => r.totalItems,
          cell: (context, r, _) =>
              Text('${r.totalItems}', style: TableCells.style(context)),
        ),
        AppTableColumn(
          id: 'reason',
          label: l.tableReason,
          width: 140,
          flex: 3,
          gapBefore: 8,
          sortKey: (r) => r.reason.toLowerCase(),
          cell: (context, r, _) => TableCells.text(context, r.reason),
        ),
        AppTableColumn(
          id: 'amount',
          label: l.amount,
          width: 126,
          isNumber: true,
          canHide: false,
          sortKey: (r) => r.totalAmount,
          cell: (context, r, _) =>
              TableCells.money(context, r.totalAmount, bold: true),
          total: (context) => TableCells.money(
            context,
            widget.returns.fold(0.0, (sum, r) => sum + r.totalAmount),
            bold: true,
          ),
        ),
        AppTableColumn(
          id: 'open',
          label: '',
          width: 44,
          canHide: false,
          cell: (context, r, _) => Icon(
            _openReturns.contains(r.id)
                ? Icons.keyboard_arrow_up_rounded
                : Icons.keyboard_arrow_down_rounded,
            size: 20,
            color: AppColors.mutedText(context),
          ),
        ),
      ],
    );
  }

  Widget _buildReturnedItems(PurchaseReturn ret) => Container(
    width: double.infinity,
    color: AppColors.chipFill(context),
    padding: const EdgeInsets.fromLTRB(48, 10, 56, 10),
    child: Column(
      children: [
        for (final item in ret.items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                Expanded(child: TableCells.text(context, item.productName)),
                const SizedBox(width: 12),
                Text(
                  '${item.quantity} × ${MoneyFormat.rupee(item.rate)}',
                  style: TableCells.style(
                    context,
                    color: AppColors.secondaryText(context),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
