import 'dart:async';

import 'package:flutter/material.dart';
import 'package:c_billing/common_widgets/app_data_table.dart';
import 'package:intl/intl.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/language_service.dart';
import '../../../../core/ui/glassy_toast.dart';
import '../../data/services/quotation_print_service.dart';
import '../../offline/controllers/quotation_offline_controller.dart';
import '../../domain/entities/quotation.dart';
import '../../offline/entities/quotation_entity.dart';
import 'quotation_screen.dart';
import 'quotation_settings_page.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/core/utils/money_format.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/common_widgets/pull_to_refresh.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/shell_backdrop.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';
import 'package:c_billing/core/ui/app_scroll_behavior.dart';

// Lets the desktop shell header open a new quotation.
class QuotationScreenActions {
  static VoidCallback? add;
}

class QuotationListPage extends StatefulWidget {
  final bool isEmbedded;

  const QuotationListPage({super.key, this.isEmbedded = false});

  @override
  State<QuotationListPage> createState() => _QuotationListPageState();
}

/// A quotation as it is stored and as it is shown.
typedef _QuotationRow = ({QuotationEntity entity, Quotation quotation});

class _QuotationListPageState extends State<QuotationListPage> {
  Color get _primary => AppColors.action(context);
  late AppLocalizations _l10n;
  StreamSubscription<List<QuotationEntity>>? _subscription;
  List<QuotationEntity> _quotations = [];
  bool _isLoading = true;
  String? _printingQuotationKey;
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _l10n = AppLocalizations.of(LanguageService.instance.currentLanguage);
    QuotationScreenActions.add = () => _openQuotation();
    _subscription = QuotationOfflineController.instance
        .watchAllQuotations()
        .listen((items) {
          if (!mounted) return;
          setState(() {
            _quotations = items;
            _isLoading = false;
          });
        });
  }

  @override
  void dispose() {
    QuotationScreenActions.add = null;
    _subscription?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  List<QuotationEntity> get _visibleQuotations {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return _quotations;
    return _quotations.where((item) {
      final domain = item.toDomain();
      return domain.title.toLowerCase().contains(query) ||
          domain.customerName.toLowerCase().contains(query) ||
          domain.quotationNumber.toLowerCase().contains(query) ||
          domain.customerContact.toLowerCase().contains(query);
    }).toList();
  }

  Future<void> _reload() async {
    final items = await QuotationOfflineController.instance.getAllQuotations();
    if (!mounted) return;
    setState(() {
      _quotations = items;
      _isLoading = false;
    });
  }

  /// Quotation list of wide desktop windows.
  Widget _buildTable() {
    final l = _l10n;
    final rows = [
      for (final entity in _visibleQuotations)
        (entity: entity, quotation: entity.toDomain()),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l.quotationOfflineOnlyHint,
            style: TableCells.style(
              context,
              size: 12,
              color: AppColors.secondaryText(context),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: AppDataTable<_QuotationRow>(
              id: 'quotation',
              rows: rows,
              rowId: (r) => '${r.entity.id}_${r.entity.quotationNumber}',
              localizations: l,
              amountOf: (r) => r.quotation.totalAmount,
              isLoading: _isLoading,
              emptyState: _quotations.isEmpty
                  ? AppTableEmpty(
                      icon: Icons.request_quote_outlined,
                      title: l.noQuotationsFound,
                    )
                  : AppTableEmpty(
                      icon: Icons.search_off_rounded,
                      title: l.noResultsFound,
                      subtitle: l.tryDifferentSearch,
                    ),
              filterKey: _query,
              searchQuery: _query,
              searchHint: l.searchQuotations,
              onSearchChanged: (value) {
                _searchController.text = value;
                setState(() => _query = value);
              },
              onRefresh: _reload,
              onRowTap: (r) => _openQuotation(entity: r.entity),
              columns: [
                AppTableColumn(
                  id: 'date',
                  label: l.eventOrderDate,
                  width: 128,
                  descendingFirst: true,
                  sortKey: (r) => r.quotation.referenceDate,
                  cell: (context, r, look) => TableCells.date(
                    context,
                    r.quotation.referenceDate,
                    look: look,
                  ),
                ),
                AppTableColumn(
                  id: 'number',
                  label: l.tableNumber,
                  width: 130,
                  sortKey: (r) => r.quotation.quotationNumber.toLowerCase(),
                  cell: (context, r, _) =>
                      TableCells.text(context, r.quotation.quotationNumber),
                ),
                AppTableColumn(
                  id: 'title',
                  label: l.tableTitle,
                  width: 180,
                  flex: 5,
                  canHide: false,
                  sortKey: (r) => r.quotation.title.toLowerCase(),
                  cell: (context, r, look) =>
                      TableCells.title(context, r.quotation.title, look: look),
                  total: (context) => TableCells.text(
                    context,
                    l.total,
                    weight: FontWeight.w700,
                  ),
                ),
                AppTableColumn(
                  id: 'customer',
                  label: l.customer,
                  width: 150,
                  flex: 4,
                  sortKey: (r) => r.quotation.customerName.toLowerCase(),
                  cell: (context, r, look) => TableCells.title(
                    context,
                    r.quotation.customerName,
                    sub: r.quotation.customerContact,
                    look: look,
                  ),
                ),
                AppTableColumn(
                  id: 'type',
                  label: l.tableType,
                  width: 160,
                  sortKey: (r) => r.entity.quotationType,
                  cell: (context, r, _) => TableCells.chip(
                    context,
                    _typeLabel(r.entity.quotationType),
                    _typeColor(r.entity.quotationType),
                  ),
                ),
                AppTableColumn(
                  id: 'amount',
                  label: l.amount,
                  width: 130,
                  isNumber: true,
                  canHide: false,
                  sortKey: (r) => r.quotation.totalAmount,
                  cell: (context, r, _) => TableCells.money(
                    context,
                    r.quotation.totalAmount,
                    bold: true,
                  ),
                  total: (context) => TableCells.money(
                    context,
                    rows.fold(0.0, (sum, r) => sum + r.quotation.totalAmount),
                    bold: true,
                  ),
                ),
                TableCells.actionsColumn(
                  l,
                  width: 84,
                  buttons: (context, r) => [
                    TableCells.action(
                      context,
                      icon: Icons.print_rounded,
                      tooltip: l.print,
                      busy:
                          _printingQuotationKey ==
                          '${r.entity.id}_${r.entity.quotationNumber}',
                      onTap: () => _printQuotation(r.entity),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _printQuotation(QuotationEntity entity) async {
    final key = '${entity.id}_${entity.quotationNumber}';
    if (_printingQuotationKey != null) return;

    setState(() => _printingQuotationKey = key);
    try {
      await QuotationPrintService.instance.showQuotationPdfPreview(
        context: context,
        quotation: entity.toDomain(),
        localizations: _l10n,
      );
    } finally {
      if (mounted) setState(() => _printingQuotationKey = null);
    }
  }

  Future<void> _openQuotation({QuotationEntity? entity}) async {
    final result = await showAppPage<bool>(
      context,
      QuotationScreen(existing: entity?.toDomain()),
    );
    if (result == true && mounted) {
      GlassyToast.show(
        context,
        entity == null ? _l10n.quotationSaved : _l10n.quotationUpdated,
      );
    }
  }

  Color _typeColor(int type) {
    switch (type) {
      case 0:
        return AppTheme.blue;
      case 1:
        return AppTheme.purple;
      default:
        return AppTheme.teal600;
    }
  }

  String _typeLabel(int type) {
    switch (type) {
      case 0:
        return _l10n.productsOnly;
      case 1:
        return _l10n.eventOnly;
      default:
        return _l10n.eventAndProducts;
    }
  }

  @override
  Widget build(BuildContext context) {
    _l10n = AppLocalizations.of(LanguageService.instance.currentLanguage);
    final dateFormat = DateFormat('dd MMM yyyy');

    return Scaffold(
      backgroundColor: ShellBackdrop.page(context),
      floatingActionButton:
          widget.isEmbedded && DesktopCanvas.isDesktopPlatform
          ? null
          : FloatingActionButton.extended(
        onPressed: () => _openQuotation(),
        backgroundColor: _primary,
        icon: const Icon(Icons.add_rounded, color: AppTheme.white),
        label: Text(
          _l10n.newQuotation,
          style: const AppTextStyle(
            fontFamily: 'Poppins',
            color: AppTheme.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: Column(
        children: [
          if (!widget.isEmbedded)
          AppTopBar(
            title: _l10n.quotations,
            actions: [
              AppTopBar.action(
                icon: Icons.settings_rounded,
                onTap: () {
                  showAppPage(context, const QuotationSettingsPage());
                },
              ),
            ],
          )
          else
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 20),
                child: AppTopBar.action(
                  icon: Icons.settings_rounded,
                  onTap: () {
                    showAppPage(context, const QuotationSettingsPage());
                  },
                ),
              ),
            ),
          if (DesktopCanvas.wide(context))
            Expanded(child: _buildTable())
          else ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    hintText: _l10n.searchQuotations,
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: AppColors.card(context),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: AppColors.border(context)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: AppColors.border(context)),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _l10n.quotationOfflineOnlyHint,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: _isLoading
          ? Center(
              child: CircularProgressIndicator(color: _primary),
            )
          : PullToRefresh(
              onRefresh: _reload,
              child: _quotations.isEmpty
          ? PullToRefresh.scrollableEmpty(
              child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.request_quote_rounded,
                    size: 72,
                    color: AppColors.actionBright(context).withValues(alpha: 0.25),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _l10n.noQuotationsFound,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                ],
              ),
            ),
            )
          : ListView.builder(
              physics: AppScrollPhysics.alwaysScrollable(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              itemCount: _visibleQuotations.length,
              itemBuilder: (context, index) {
                final item = _visibleQuotations[index];
                final domain = item.toDomain();
                return Card(
                  margin: EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                  color: AppColors.card(context),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => _openQuotation(entity: item),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  domain.title,
                                  style: AppTextStyle(
                                    fontFamily: 'Poppins',
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16,
                                    color: AppColors.actionBright(context),
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: _typeColor(
                                    item.quotationType,
                                  ).withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  _typeLabel(item.quotationType),
                                  style: AppTextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: _typeColor(item.quotationType),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            domain.customerName,
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 13,
                              color: AppColors.mutedText(context),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Text(
                                domain.quotationNumber,
                                style: AppTextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 12,
                                  color: AppColors.mutedText(context),
                                ),
                              ),
                              const Spacer(),
                              Text(
                                MoneyFormat.rupee(domain.totalAmount),
                                style: AppTextStyle(
                                  fontFamily: 'Poppins',
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                  color: AppColors.actionBright(context),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${_l10n.eventOrderDate}: ${dateFormat.format(domain.referenceDate)}',
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 11,
                              color: AppColors.mutedText(context),
                            ),
                          ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _printingQuotationKey ==
                                '${item.id}_${item.quotationNumber}'
                            ? Padding(
                                padding: EdgeInsets.only(top: 4),
                                child: SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      _primary,
                                    ),
                                  ),
                                ),
                              )
                            : GestureDetector(
                                onTap: () => _printQuotation(item),
                                child: Container(
                                  padding: EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: AppColors.chipFill(context),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(
                                    Icons.print_rounded,
                                    size: 16,
                                    color: AppColors.mutedText(context),
                                  ),
                                ),
                              ),
                      ],
                    ),
                  ),
                );
              },
            ),
            ),
          ),
          ],
        ],
      ),
    );
  }
}
