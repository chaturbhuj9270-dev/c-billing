import 'package:c_billing/core/services/live_refresh_mixin.dart';
import 'package:c_billing/core/utils/money_format.dart';
import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:c_billing/core/utils/app_text_case.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/material.dart';
import 'package:c_billing/common_widgets/app_data_table.dart';
import 'package:intl/intl.dart';
import '../../domain/expense_math.dart';
import '../../offline/controllers/expense_offline_controller.dart';
import '../../offline/entities/expense_entity.dart';
import '../../data/services/expense_sync_service.dart';
import 'package:c_billing/common_widgets/collapsible_overview_card.dart';
import 'package:c_billing/common_widgets/desktop_stat_bar.dart';
import 'package:c_billing/common_widgets/range_calendar_sheet.dart';
import 'package:c_billing/core/services/overview_collapse_prefs.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/core/ui/sync_status_icon.dart';
import 'package:c_billing/common_widgets/app_horizontal_chip_strip.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/common_widgets/app_pill_button.dart';
import 'package:c_billing/common_widgets/pull_to_refresh.dart';
import 'package:c_billing/core/theme/app_depth.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/shell_backdrop.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';
import 'package:c_billing/core/ui/app_scroll_behavior.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/common_widgets/file_preview_page.dart';
import 'package:c_billing/features/reports/data/services/unified_report_export_service.dart';
import 'package:c_billing/features/reports/domain/models/unified_report_kind.dart';
import '../../domain/expense_report.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/ui/app_motion.dart';

// Lets the desktop shell header open the add-expense sheet.
class ExpenseScreenActions {
  static VoidCallback? add;
}

// Date filter options for expenses
enum ExpenseDateFilter { all, thisMonth, thisYear, lastYear, custom }

// Premium Expenses Page Features: Category filtering, date filtering, summary cards, beautiful UI
class ExpensesPage extends StatefulWidget {
  final bool isEmbedded;

  const ExpensesPage({super.key, this.isEmbedded = false});

  @override
  State<ExpensesPage> createState() => _ExpensesPageState();
}

class _ExpensesPageState extends State<ExpensesPage>
    with SingleTickerProviderStateMixin, LiveRefreshMixin<ExpensesPage> {
  @override
  Set<String> get liveRefreshEntities => const {'expenses'};

  late AnimationController _animController;
  late Animation<Offset> _offsetAnimation;
  late Animation<double> _opacityAnimation;

  List<ExpenseEntity> _expenses = [];
  bool _isLoading = true;
  ExpenseDateFilter _selectedDateFilter = ExpenseDateFilter.thisMonth;
  ExpenseCategory? _selectedCategory;
  DateTime? _customStartDate;
  DateTime? _customEndDate;
  String _searchQuery = '';
  bool _reporting = false;

  // Stats
  double _totalExpenses = 0;
  Map<ExpenseCategory, double> _categoryTotals = {};
  Map<String, double> _paymentTotals = {};

  AppLocalizations get _t =>
      AppLocalizations.of(LanguageService.instance.currentLanguage);

  final _searchController = TextEditingController();
  StreamSubscription? _expenseSubscription;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );

    _offsetAnimation =
        Tween<Offset>(begin: const Offset(0, 0.1), end: Offset.zero).animate(
          CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
        );

    _opacityAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));

    ExpenseScreenActions.add = _showAddExpenseSheet;
    _initSyncService();
    _loadExpenses();
    _animController.forward();
  }

  void _initSyncService() {
    // Initialize sync service
    ExpenseSyncService.instance.initialize();
  }

  @override
  void dispose() {
    ExpenseScreenActions.add = null;
    _animController.dispose();
    _searchController.dispose();
    _expenseSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadExpenses() async {
    setState(() => _isLoading = true);

    try {
      final controller = ExpenseOfflineController.instance;
      List<ExpenseEntity> expenses;

      // Apply date filter
      switch (_selectedDateFilter) {
        case ExpenseDateFilter.thisMonth:
          expenses = await controller.getThisMonthExpenses();
          break;
        case ExpenseDateFilter.thisYear:
          expenses = await controller.getThisYearExpenses();
          break;
        case ExpenseDateFilter.lastYear:
          expenses = await controller.getLastYearExpenses();
          break;
        case ExpenseDateFilter.custom:
          if (_customStartDate != null && _customEndDate != null) {
            expenses = await controller.getExpensesByDateRange(
              startDate: _customStartDate!,
              endDate: _customEndDate!,
            );
          } else {
            expenses = await controller.getAllExpenses();
          }
          break;
        case ExpenseDateFilter.all:
          expenses = await controller.getAllExpenses();
      }

      // Apply category filter
      if (_selectedCategory != null) {
        expenses = expenses
            .where((e) => e.category == _selectedCategory)
            .toList();
      }

      // Apply search filter
      if (_searchQuery.isNotEmpty) {
        final query = _searchQuery.toLowerCase();
        expenses = expenses.where((e) {
          return e.title.toLowerCase().contains(query) ||
              (e.description?.toLowerCase().contains(query) ?? false) ||
              (e.vendorName?.toLowerCase().contains(query) ?? false);
        }).toList();
      }

      // Calculate stats (same math the dashboard uses)
      final figures = ExpenseMath.summarize(expenses);
      final Map<ExpenseCategory, double> categoryTotals = {
        for (final category in ExpenseCategory.values)
          category: figures.byCategory[category] ?? 0,
      };

      setState(() {
        _expenses = expenses;
        _totalExpenses = figures.total;
        _categoryTotals = categoryTotals;
        _paymentTotals = figures.byPayment;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('[Expenses] Error loading expenses: $e');
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = DesktopCanvas.wide(context);
    return Scaffold(
      backgroundColor: ShellBackdrop.page(context),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            // The table stays while it loads, so its search keeps the cursor.
            child: _isLoading && !wide
                ? Center(
                    child: CircularProgressIndicator(
                      color: AppColors.accent(context),
                    ),
                  )
                : SlideTransition(
                    position: _offsetAnimation,
                    child: FadeTransition(
                      opacity: _opacityAnimation,
                      child: Column(
                        children: [
                          _buildSummarySection(),
                          if (wide)
                            Expanded(child: _buildExpensesTable())
                          else ...[
                            _buildFilterSection(),
                            Expanded(child: _buildExpensesList()),
                          ],
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
      floatingActionButton: widget.isEmbedded && DesktopCanvas.isDesktopPlatform
          ? null
          : _buildAddExpenseFAB(),
    );
  }

  Widget _buildHeader() {
    return Column(
      children: [
        if (!widget.isEmbedded)
          AppTopBar(
            title: 'Expenses',
            showBack: !widget.isEmbedded,
            actions: [
              AppTopBar.action(
                icon: Icons.sync_rounded,
                onTap: () {
                  ExpenseSyncService.instance.syncNow();
                  _loadExpenses();
                },
              ),
            ],
          ),
        if (!DesktopCanvas.wide(context))
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              Expanded(child: _buildSearchField()),
              const SizedBox(width: 8),
              _buildReportButton(),
            ],
          ),
        ),
      ],
    );
  }

  // Search box (unchanged behaviour: filters the list as you type).
  Widget _buildSearchField() {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: AppColors.inputFill(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (value) {
          setState(() => _searchQuery = value);
          _loadExpenses();
        },
        style: AppTextStyle(
          color: AppColors.primaryText(context),
          fontSize: 14,
          fontFamily: 'Poppins',
        ),
        decoration: InputDecoration(
          hintText: 'Search expenses...',
          hintStyle: AppTextStyle(
            color: AppColors.mutedText(context),
            fontSize: 14,
            fontFamily: 'Poppins',
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            color: AppColors.mutedText(context),
            size: 20,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
        ),
      ),
    );
  }

  // Report button: PDF or Excel of exactly what the screen is showing.
  Widget _buildReportButton({double size = 44}) {
    final accent = AppColors.action(context);
    return PopupMenuButton<UnifiedExportFormat>(
      tooltip: _t.generateReport,
      enabled: !_reporting,
      onSelected: _generateReport,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      itemBuilder: (context) => [
        for (final format in UnifiedExportFormat.values)
          PopupMenuItem<UnifiedExportFormat>(
            value: format,
            child: Row(
              children: [
                Icon(format.icon, size: 20, color: AppColors.actionBright(context)),
                const SizedBox(width: 10),
                Text(
                  format.label,
                  style: const AppTextStyle(fontFamily: 'Poppins'),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(size < 44 ? 10 : 14),
          border: Border.all(color: accent.withValues(alpha: 0.45)),
        ),
        child: _reporting
            ? SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: accent),
              )
            : Icon(Icons.summarize_rounded, color: AppColors.actionBright(context), size: 22),
      ),
    );
  }

  // Builds the report from the filtered list on screen (date + category +
  // search) with the existing PDF / Excel export and preview. Read-only.
  Future<void> _generateReport(UnifiedExportFormat format) async {
    if (_reporting) return;
    final active = _expenses.where(ExpenseMath.isActive).toList();
    if (active.isEmpty) {
      GlassyToast.show(context, _t.noExpensesToReport, kind: GlassyToastKind.warning);
      return;
    }
    setState(() => _reporting = true);
    GlassyToast.show(context, _t.generatingExpenseReport, kind: GlassyToastKind.primary);
    try {
      final table = ExpenseReport.build(
        active,
        filterLabel: _getDateFilterLabel(),
        category: _selectedCategory,
        search: _searchQuery,
      );
      final result = await UnifiedReportExportService.instance.export(
        table: table,
        format: format,
      );

      File? file;
      if (!kIsWeb) {
        final dir = await getTemporaryDirectory();
        file = File('${dir.path}/${result.fileName}');
        await file.writeAsBytes(result.bytes, flush: true);
      }
      if (!mounted) return;
      GlassyToast.dismiss();

      await FilePreviewPage.open(
        context,
        isReport: true,
        file: file,
        bytes: result.bytes,
        fileName: result.fileName,
        fileType: format == UnifiedExportFormat.pdf
            ? FilePreviewType.pdf
            : FilePreviewType.csv,
        subtitle: table.filterDescription,
        details: FilePreviewDetails(
          title: _t.reportPreview,
          documentNo: table.title,
          dateLabel: table.filterDescription,
          itemsQty: '${active.length}',
          amount: table.summaryLine,
        ),
      );
    } catch (e, st) {
      debugPrint('[Expenses] Report failed: $e\n$st');
      if (mounted) {
        GlassyToast.dismiss();
        GlassyToast.show(
          context,
          '${_t.failedToGenerateReport}: $e',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _reporting = false);
    }
  }

  Widget _buildSummarySection() {
    if (DesktopCanvas.isDesktopPlatform) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Column(
          children: [
            DesktopStatBar(
              stats: [
                DesktopStat(
                  value: '₹${_formatAmount(_totalExpenses)}',
                  label: 'Total Expenses',
                ),
                DesktopStat(
                  value: '${_expenses.length}',
                  label: 'Transactions',
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Side by side in a wide window, so the table has more room.
            if (DesktopCanvas.wide(context))
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(flex: 3, child: _buildCategoryBreakdown()),
                  const SizedBox(width: 16),
                  Expanded(flex: 2, child: _buildPaymentBreakdown()),
                ],
              )
            else ...[
              _buildCategoryBreakdown(),
              _buildPaymentBreakdown(),
            ],
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Total expense card (collapsible — keeps list room on phones)
          CollapsibleOverviewCard(
            preferenceKey: OverviewCollapsePrefs.pageExpenses,
            collapsedTitle: 'Total Expenses',
            collapsedValue: '₹${_formatAmount(_totalExpenses)}',
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.action(context),
                    AppColors.action(context).withValues(alpha: 0.85),
                  ],
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.accentSoft(context, 0.3),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppTheme.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.account_balance_wallet_rounded,
                          color: AppTheme.white,
                          size: 22,
                        ),
                      ),
                      SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Total Expenses',
                            style: AppTextStyle(
                              fontSize: 13,
                              color: AppColors.card(context),
                              fontFamily: 'Poppins',
                            ),
                          ),
                          Text(
                            _getDateFilterLabel(),
                            style: AppTextStyle(
                              fontSize: 11,
                              color: AppTheme.white.withValues(alpha: 0.6),
                              fontFamily: 'Poppins',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '₹${_formatAmount(_totalExpenses)}',
                    style: const AppTextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.white,
                      fontFamily: 'Poppins',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${_expenses.length} transactions',
                    style: AppTextStyle(
                      fontSize: 12,
                      color: AppTheme.white.withValues(alpha: 0.7),
                      fontFamily: 'Poppins',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Category breakdown cards
          _buildCategoryBreakdown(),
          _buildPaymentBreakdown(),
        ],
      ),
    );
  }

  // Where the money went: total per payment method (cash book style).
  Widget _buildPaymentBreakdown() {
    final entries = _paymentTotals.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (entries.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _t.expPaidVia,
            style: AppTextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.secondaryText(context),
              fontFamily: 'Poppins',
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in entries)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.card(context),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border(context)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _paymentIcon(entry.key),
                        size: 16,
                        color: AppColors.accent(context),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        entry.key,
                        style: AppTextStyle(
                          fontSize: 12,
                          color: AppColors.secondaryText(context),
                          fontFamily: 'Poppins',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '₹${_formatAmount(entry.value)}',
                        style: AppTextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.accent(context),
                          fontFamily: 'Poppins',
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryBreakdown() {
    // Get top categories with amounts
    final sortedCategories =
        _categoryTotals.entries.where((e) => e.value > 0).toList()
          ..sort((a, b) => b.value.compareTo(a.value));

    if (sortedCategories.isEmpty) {
      return const SizedBox.shrink();
    }

    // Responsive sizing based on screen width
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 360;
    final cardHeight = isSmallScreen ? 82.0 : 88.0;
    final cardWidth = isSmallScreen ? 110.0 : 120.0;
    final cardPadding = isSmallScreen ? 10.0 : 12.0;
    final iconSize = isSmallScreen ? 16.0 : 18.0;
    final percentFontSize = isSmallScreen ? 9.0 : 10.0;
    final labelFontSize = isSmallScreen ? 10.0 : 11.0;
    final amountFontSize = isSmallScreen ? 12.0 : 13.0;

    final visibleCategories = sortedCategories.take(5).toList();

    return SizedBox(
      height: cardHeight,
      child: AppHorizontalChipStrip(
        framed: false,
        child: Row(
          children: [
            for (var index = 0; index < visibleCategories.length; index++) ...[
              if (index > 0) const SizedBox(width: 10),
              Builder(
                builder: (context) {
          final entry = visibleCategories[index];
          final category = entry.key;
          final amount = entry.value;
          final percentage = _totalExpenses > 0
              ? (amount / _totalExpenses * 100).toStringAsFixed(0)
              : '0';

          return GestureDetector(
            onTap: () {
              setState(() {
                _selectedCategory = _selectedCategory == category
                    ? null
                    : category;
              });
              _loadExpenses();
            },
            child: Container(
              width: cardWidth,
              // The border of the selected card is 1 px wider.
              padding: EdgeInsets.all(
                _selectedCategory == category ? cardPadding - 1 : cardPadding,
              ),
              decoration: BoxDecoration(
                color: _selectedCategory == category
                    ? AppColors.action(context).withValues(alpha: 0.1)
                    : AppColors.card(context),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _selectedCategory == category
                      ? AppColors.action(context)
                      : AppColors.border(context),
                  width: _selectedCategory == category ? 2 : 1,
                ),
                boxShadow: AppDepth.card(context),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text(category.icon, style: TextStyle(fontSize: iconSize)),
                      Spacer(),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.accentSoft(context, 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '$percentage%',
                          style: AppTextStyle(
                            fontSize: percentFontSize,
                            fontWeight: FontWeight.w600,
                            color: AppColors.accent(context),
                            fontFamily: 'Poppins',
                          ),
                        ),
                      ),
                    ],
                  ),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          category.displayName,
                          style: AppTextStyle(
                            fontSize: labelFontSize,
                            fontWeight: FontWeight.w600,
                            color: AppColors.secondaryText(context),
                            fontFamily: 'Poppins',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '₹${_formatAmount(amount)}',
                          style: AppTextStyle(
                            fontSize: amountFontSize,
                            fontWeight: FontWeight.w700,
                            color: AppColors.accent(context),
                            fontFamily: 'Poppins',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFilterSection() {
    return Column(
      children: [
        // Date filter chips
        AppHorizontalChipStrip(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              _DateFilterChip(
                label: 'All',
                isSelected: _selectedDateFilter == ExpenseDateFilter.all,
                onTap: () {
                  setState(() => _selectedDateFilter = ExpenseDateFilter.all);
                  _loadExpenses();
                },
              ),
              const SizedBox(width: 8),
              _DateFilterChip(
                label: 'This Month',
                isSelected: _selectedDateFilter == ExpenseDateFilter.thisMonth,
                onTap: () {
                  setState(
                    () => _selectedDateFilter = ExpenseDateFilter.thisMonth,
                  );
                  _loadExpenses();
                },
              ),
              const SizedBox(width: 8),
              _DateFilterChip(
                label: 'This Year',
                isSelected: _selectedDateFilter == ExpenseDateFilter.thisYear,
                onTap: () {
                  setState(
                    () => _selectedDateFilter = ExpenseDateFilter.thisYear,
                  );
                  _loadExpenses();
                },
              ),
              const SizedBox(width: 8),
              _DateFilterChip(
                label: 'Last Year',
                isSelected: _selectedDateFilter == ExpenseDateFilter.lastYear,
                onTap: () {
                  setState(
                    () => _selectedDateFilter = ExpenseDateFilter.lastYear,
                  );
                  _loadExpenses();
                },
              ),
              const SizedBox(width: 8),
              _DateFilterChip(
                label: 'Custom',
                isSelected: _selectedDateFilter == ExpenseDateFilter.custom,
                onTap: _showCustomDatePicker,
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        // Category filter chips
        AppHorizontalChipStrip(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              _CategoryFilterChip(
                label: 'All Categories',
                icon: '📋',
                isSelected: _selectedCategory == null,
                onTap: () {
                  setState(() => _selectedCategory = null);
                  _loadExpenses();
                },
              ),
              const SizedBox(width: 8),
              ...ExpenseCategory.values.map((category) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _CategoryFilterChip(
                    label: category.displayName,
                    icon: category.icon,
                    isSelected: _selectedCategory == category,
                    onTap: () {
                      setState(() => _selectedCategory = category);
                      _loadExpenses();
                    },
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Future<void> _showCustomDatePicker() async {
    final picked = await showAppRangeCalendar(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: _customStartDate != null && _customEndDate != null
          ? DateTimeRange(start: _customStartDate!, end: _customEndDate!)
          : null,
    );

    if (picked != null) {
      setState(() {
        _customStartDate = DateTime(
          picked.start.year,
          picked.start.month,
          picked.start.day,
        );
        // Include the full end day (calendar returns midnight).
        _customEndDate = DateTime(
          picked.end.year,
          picked.end.month,
          picked.end.day,
          23,
          59,
          59,
        );
        _selectedDateFilter = ExpenseDateFilter.custom;
      });
      _loadExpenses();
    }
  }

  Future<void> _onPullRefresh() async {
    await PullToRefresh.syncAndReload(
      entities: liveRefreshEntities,
      reload: _loadExpenses,
    );
  }

  /// Expense list of wide desktop windows.
  Widget _buildExpensesTable() {
    final l = _t;
    void filter(VoidCallback change) {
      setState(change);
      _loadExpenses();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: AppDataTable<ExpenseEntity>(
        id: 'expense',
        rows: _expenses,
        rowId: (e) => e.id,
        localizations: l,
        sortedBy: 'date',
        amountOf: (e) => ExpenseMath.isActive(e) ? e.amount : 0,
        // Only the first time. A new search or filter keeps the rows until
        // the new ones are there.
        isLoading: _isLoading && _expenses.isEmpty,
        // The page opens on this month, so that alone is not a search.
        emptyState:
            _searchQuery.isNotEmpty ||
                _selectedCategory != null ||
                (_selectedDateFilter != ExpenseDateFilter.all &&
                    _selectedDateFilter != ExpenseDateFilter.thisMonth)
            ? AppTableEmpty(
                icon: Icons.search_off_rounded,
                title: l.noResultsFound,
                subtitle: l.tryDifferentSearch,
              )
            : const AppTableEmpty(
          icon: Icons.receipt_long_rounded,
          title: 'No Expenses Yet',
          subtitle: 'Start tracking your business expenses\nby adding your first expense',
        ),
        filterKey: (
          _searchQuery,
          _selectedDateFilter,
          _selectedCategory,
          _customStartDate,
          _customEndDate,
        ),
        searchQuery: _searchQuery,
        searchHint: 'Search expenses...',
        onSearchChanged: (value) {
          _searchController.text = value;
          filter(() => _searchQuery = value);
        },
        filters: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTableSegments(
              options: const [
                (ExpenseDateFilter.all, 'All'),
                (ExpenseDateFilter.thisMonth, 'This Month'),
                (ExpenseDateFilter.thisYear, 'This Year'),
                (ExpenseDateFilter.lastYear, 'Last Year'),
                (ExpenseDateFilter.custom, 'Custom'),
              ],
              selected: _selectedDateFilter,
              onSelected: (value) => value == ExpenseDateFilter.custom
                  ? _showCustomDatePicker()
                  : filter(() => _selectedDateFilter = value),
            ),
            const SizedBox(width: 8),
            AppTablePicker<ExpenseCategory?>(
              icon: Icons.category_outlined,
              options: [
                (null, 'All Categories'),
                for (final category in ExpenseCategory.values)
                  (category, category.displayName),
              ],
              selected: _selectedCategory,
              onSelected: (category) =>
                  filter(() => _selectedCategory = category),
            ),
          ],
        ),
        toolbarActions: [_buildReportButton(size: 38)],
        onRefresh: _onPullRefresh,
        onRowTap: _showExpenseDetails,
        onRowMenu: _showEditExpenseSheet,
        columns: [
          AppTableColumn(
            id: 'date',
            label: l.date,
            width: 112,
            tightWidth: 100,
            descendingFirst: true,
            sortKey: (e) => e.expenseDate,
            cell: (context, e, look) =>
                TableCells.date(context, e.expenseDate, look: look),
          ),
          AppTableColumn(
            id: 'title',
            label: l.tableTitle,
            width: 170,
            tightWidth: 120,
            flex: 5,
            canHide: false,
            sortKey: (e) => e.title.toLowerCase(),
            cell: (context, e, look) =>
                TableCells.title(context, e.title, look: look),
            total: (context) =>
                TableCells.text(context, l.total, weight: FontWeight.w700),
          ),
          AppTableColumn(
            id: 'category',
            label: l.category,
            width: 140,
            tightWidth: 110,
            flex: 3,
            sortKey: (e) => e.category.displayName.toLowerCase(),
            cell: (context, e, _) => TableCells.text(
              context,
              '${e.category.icon}  ${e.category.displayName}',
            ),
          ),
          AppTableColumn(
            id: 'vendor',
            label: l.tablePaidTo,
            width: 120,
            tightWidth: 90,
            flex: 3,
            sortKey: (e) => (e.vendorName ?? '').toLowerCase(),
            cell: (context, e, _) => TableCells.text(context, e.vendorName),
          ),
          AppTableColumn(
            id: 'payment',
            label: l.expPaidVia,
            width: 116,
            tightWidth: 90,
            sortKey: (e) => (e.paymentMethod ?? '').toLowerCase(),
            cell: (context, e, _) => TableCells.text(context, e.paymentMethod),
          ),
          AppTableColumn(
            id: 'amount',
            label: l.amount,
            width: 120,
            tightWidth: 100,
            isNumber: true,
            canHide: false,
            sortKey: (e) => e.amount,
            cell: (context, e, _) =>
                TableCells.money(context, e.amount, bold: true),
            total: (context) =>
                TableCells.money(context, _totalExpenses, bold: true),
          ),
          TableCells.syncColumn(
            l,
            (e) => e.syncStatus == ExpenseSyncStatus.synced,
          ),
          TableCells.actionsColumn(
            l,
            width: 84,
            buttons: (context, e) => [
              TableCells.action(
                context,
                icon: Icons.edit_outlined,
                tooltip: l.edit,
                onTap: () => _showEditExpenseSheet(e),
              ),
              TableCells.action(
                context,
                icon: Icons.delete_outline_rounded,
                tooltip: l.delete,
                color: AppTheme.red,
                onTap: () => _deleteExpense(e),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildExpensesList() {
    if (_expenses.isEmpty) {
      return PullToRefresh(
        onRefresh: _onPullRefresh,
        child: PullToRefresh.scrollableEmpty(child: _buildEmptyState()),
      );
    }

    // Group expenses by date (keep newest-first within each day)
    final Map<String, List<ExpenseEntity>> groupedExpenses = {};
    final Map<String, DateTime> dateKeyOrder = {};
    final dateFormat = DateFormat('dd MMM yyyy');

    for (final expense in _expenses) {
      final dateKey = dateFormat.format(expense.expenseDate);
      groupedExpenses.putIfAbsent(dateKey, () => []);
      groupedExpenses[dateKey]!.add(expense);
      final day = DateTime(
        expense.expenseDate.year,
        expense.expenseDate.month,
        expense.expenseDate.day,
      );
      final existing = dateKeyOrder[dateKey];
      if (existing == null || day.isAfter(existing)) {
        dateKeyOrder[dateKey] = day;
      }
    }

    final sortedDates = groupedExpenses.keys.toList()
      ..sort((a, b) {
        final da = dateKeyOrder[a] ?? DateTime(2000);
        final db = dateKeyOrder[b] ?? DateTime(2000);
        return db.compareTo(da);
      });

    // One list row per card. A whole day in one row built every card of that
    // day in a single frame and froze the scroll.
    final rows = <Object>[
      for (final dateKey in sortedDates) ...[
        dateKey,
        ...groupedExpenses[dateKey]!,
      ],
    ];

    return PullToRefresh(
      onRefresh: _onPullRefresh,
      child: ListView.builder(
        physics: AppScrollPhysics.alwaysScrollable(),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
        itemCount: rows.length,
        itemBuilder: (context, index) {
          final row = rows[index];
          if (row is ExpenseEntity) {
            return _ExpenseCard(
              expense: row,
              onTap: () => _showExpenseDetails(row),
              onEdit: () => _showEditExpenseSheet(row),
              onDelete: () => _deleteExpense(row),
            );
          }
          final dateKey = row as String;
          final dayTotal = groupedExpenses[dateKey]!.fold(
            0.0,
            (total, e) => total + e.amount,
          );
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  dateKey,
                  style: AppTextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.mutedText(context),
                    fontFamily: 'Poppins',
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft(context, 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '₹${_formatAmount(dayTotal)}',
                    style: AppTextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.accent(context),
                      fontFamily: 'Poppins',
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: AppColors.accentSoft(context, 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.receipt_long_rounded,
                size: 48,
                color: AppColors.accentSoft(context, 0.5),
              ),
            ),
            SizedBox(height: 24),
            Text(
              'No Expenses Yet',
              style: AppTextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.accent(context),
                fontFamily: 'Poppins',
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Start tracking your business expenses\nby adding your first expense',
              style: AppTextStyle(
                fontSize: 14,
                color: AppColors.mutedText(context),
                fontFamily: 'Poppins',
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _showAddExpenseSheet,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.action(context),
                foregroundColor: AppTheme.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text(
                'Add Expense',
                style: AppTextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Poppins',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddExpenseFAB() {
    return FloatingActionButton.extended(
      onPressed: _showAddExpenseSheet,
      backgroundColor: AppColors.action(context),
      elevation: 4,
      icon: const Icon(Icons.add_rounded, color: AppTheme.white),
      label: const Text(
        'Add Expense',
        style: AppTextStyle(
          color: AppTheme.white,
          fontWeight: FontWeight.w600,
          fontFamily: 'Poppins',
        ),
      ),
    );
  }

  String _getDateFilterLabel() {
    switch (_selectedDateFilter) {
      case ExpenseDateFilter.thisMonth:
        return DateFormat('MMMM yyyy').format(DateTime.now());
      case ExpenseDateFilter.thisYear:
        return 'Year ${DateTime.now().year}';
      case ExpenseDateFilter.lastYear:
        return 'Year ${DateTime.now().year - 1}';
      case ExpenseDateFilter.custom:
        if (_customStartDate != null && _customEndDate != null) {
          return '${DateFormat('dd MMM').format(_customStartDate!)} - ${DateFormat('dd MMM yyyy').format(_customEndDate!)}';
        }
        return 'Custom Range';
      case ExpenseDateFilter.all:
        return 'All Time';
    }
  }

  String _formatAmount(double amount) {
    if (amount >= 100000) {
      return '${(amount / 100000).toStringAsFixed(1)}L';
    } else if (amount >= 1000) {
      return '${(amount / 1000).toStringAsFixed(1)}K';
    }
    return MoneyFormat.amount(amount);
  }

  Future<void> _showAddExpenseSheet() async {
    final history = await ExpenseOfflineController.instance.getAllExpenses();
    if (!mounted) return;
    final result = await showAppBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.transparent,
      builder: (context) => GlassDraggableSheet(
        initialChildSize: 0.85,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        builder: (_, controller) =>
            _AddExpenseSheet(scrollController: controller, history: history),
      ),
    );

    if (result != null && mounted) {
      await ExpenseOfflineController.instance.addExpense(
        title: result['title'] as String,
        description: result['description'] as String?,
        category: result['category'] as ExpenseCategory,
        amount: result['amount'] as double,
        paymentMethod: result['paymentMethod'] as String?,
        vendorName: result['vendorName'] as String?,
        receiptNumber: result['receiptNumber'] as String?,
        isRecurring: result['isRecurring'] as bool? ?? false,
        expenseDate: result['expenseDate'] as DateTime?,
        notes: result['notes'] as String?,
        isGstApplied: result['isGstApplied'] as bool? ?? false,
        isInterstate: result['isInterstate'] as bool? ?? false,
        taxableValue: (result['taxableValue'] as num?)?.toDouble() ?? 0,
        gstRate: (result['gstRate'] as num?)?.toDouble() ?? 0,
        cgstAmount: (result['cgstAmount'] as num?)?.toDouble() ?? 0,
        sgstAmount: (result['sgstAmount'] as num?)?.toDouble() ?? 0,
        igstAmount: (result['igstAmount'] as num?)?.toDouble() ?? 0,
        supplierGstin: result['supplierGstin'] as String?,
        claimItc: result['claimItc'] as bool? ?? false,
      );

      // Trigger sync
      ExpenseSyncService.instance.syncNow();

      _loadExpenses();

      if (mounted) {
        GlassyToast.show(context, 'Expense added successfully');
      }
    }
  }

  Future<void> _showEditExpenseSheet(ExpenseEntity expense) async {
    final history = await ExpenseOfflineController.instance.getAllExpenses();
    if (!mounted) return;
    final result = await showAppBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.transparent,
      builder: (context) => GlassDraggableSheet(
        initialChildSize: 0.85,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        builder: (_, controller) => _AddExpenseSheet(
          expense: expense,
          scrollController: controller,
          history: history,
        ),
      ),
    );

    if (result != null && mounted) {
      await ExpenseOfflineController.instance.updateExpense(
        id: expense.id,
        title: result['title'] as String?,
        description: result['description'] as String?,
        category: result['category'] as ExpenseCategory?,
        amount: result['amount'] as double?,
        paymentMethod: result['paymentMethod'] as String?,
        vendorName: result['vendorName'] as String?,
        receiptNumber: result['receiptNumber'] as String?,
        isRecurring: result['isRecurring'] as bool?,
        expenseDate: result['expenseDate'] as DateTime?,
        notes: result['notes'] as String?,
        isGstApplied: result['isGstApplied'] as bool?,
        isInterstate: result['isInterstate'] as bool?,
        taxableValue: (result['taxableValue'] as num?)?.toDouble(),
        gstRate: (result['gstRate'] as num?)?.toDouble(),
        cgstAmount: (result['cgstAmount'] as num?)?.toDouble(),
        sgstAmount: (result['sgstAmount'] as num?)?.toDouble(),
        igstAmount: (result['igstAmount'] as num?)?.toDouble(),
        supplierGstin: result['supplierGstin'] as String?,
        claimItc: result['claimItc'] as bool?,
      );

      // Trigger sync
      ExpenseSyncService.instance.syncNow();

      _loadExpenses();
    }
  }

  void _showExpenseDetails(ExpenseEntity expense) {
    showAppBottomSheet(
      context: context,
      backgroundColor: AppTheme.transparent,
      builder: (sheetContext) => _ExpenseDetailsSheet(
        expense: expense,
        onEdit: () {
          Navigator.pop(sheetContext);
          _showEditExpenseSheet(expense);
        },
        onDelete: () {
          Navigator.pop(sheetContext);
          _deleteExpense(expense);
        },
      ),
    );
  }

  Future<void> _deleteExpense(ExpenseEntity expense) async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Expense?'),
        content: Text('Are you sure you want to delete "${expense.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: AppTheme.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ExpenseOfflineController.instance.deleteExpense(expense.id);
      ExpenseSyncService.instance.syncNow();
      _loadExpenses();

      if (mounted) {
        GlassyToast.show(context, 'Expense deleted', kind: GlassyToastKind.success);
      }
    }
  }
}

// Date Filter Chip Widget
class _DateFilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _DateFilterChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.selectedFill(context)
              : AppColors.card(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? AppColors.selectedFill(context)
                : AppColors.border(context),
            width: 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppTheme.black.withValues(
                      alpha: AppColors.isDark(context) ? 0.35 : 0.15,
                    ),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: AppTextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isSelected
                ? AppColors.selectedOnFill(context)
                : AppColors.secondaryText(context),
            fontFamily: 'Poppins',
          ),
        ),
      ),
    );
  }
}

// Category Filter Chip Widget
class _CategoryFilterChip extends StatelessWidget {
  final String label;
  final String icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _CategoryFilterChip({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.action(context).withValues(alpha: 0.1)
              : AppColors.chipFill(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.action(context) : AppColors.border(context),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(icon, style: const TextStyle(fontSize: 14)),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isSelected
                    ? AppColors.actionBright(context)
                    : AppColors.mutedText(context),
                fontFamily: 'Poppins',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Expense Card Widget
class _ExpenseCard extends StatelessWidget {
  final ExpenseEntity expense;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ExpenseCard({
    required this.expense,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: Key(expense.id.toString()),
      direction: DismissDirection.endToStart,
      confirmDismiss: (direction) async {
        onDelete();
        return false;
      },
      background: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: AppTheme.error,
          borderRadius: BorderRadius.circular(16),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: Icon(Icons.delete_rounded, color: AppTheme.white),
      ),
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onEdit,
        child: Container(
          margin: EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: AppColors.card(context),
            borderRadius: BorderRadius.circular(16),
            boxShadow: AppDepth.card(context),
          ),
          child: Padding(
            padding: EdgeInsets.all(14),
            child: Row(
              children: [
                // Category icon
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft(context, 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Text(
                      expense.category.icon,
                      style: TextStyle(fontSize: 22),
                    ),
                  ),
                ),
                SizedBox(width: 12),
                // Details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              expense.title,
                              style: AppTextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.accent(context),
                                fontFamily: 'Poppins',
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          SyncStatusIcon(
                            isSynced:
                                expense.syncStatus == ExpenseSyncStatus.synced,
                            size: 16,
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.chipFill(context),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              expense.category.displayName,
                              style: AppTextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                                color: AppColors.mutedText(context),
                                fontFamily: 'Poppins',
                              ),
                            ),
                          ),
                          if (expense.vendorName != null &&
                              expense.vendorName!.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                expense.vendorName!,
                                style: AppTextStyle(
                                  fontSize: 11,
                                  color: AppColors.mutedText(context),
                                  fontFamily: 'Poppins',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                // Amount
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      MoneyFormat.rupee(expense.amount),
                      style: const AppTextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.red,
                        fontFamily: 'Poppins',
                      ),
                    ),
                    if (expense.paymentMethod != null &&
                        expense.paymentMethod!.isNotEmpty)
                      Text(
                        expense.paymentMethod!,
                        style: AppTextStyle(
                          fontSize: 10,
                          color: AppColors.mutedText(context),
                          fontFamily: 'Poppins',
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Icon for a payment method label (see ExpenseMath.paymentLabel).
IconData _paymentIcon(String label) {
  switch (label) {
    case 'Cash':
      return Icons.payments_rounded;
    case 'UPI':
      return Icons.qr_code_2_rounded;
    case 'Bank Transfer':
      return Icons.account_balance_rounded;
    case 'Card':
      return Icons.credit_card_rounded;
    case 'Cheque':
      return Icons.receipt_rounded;
    default:
      return Icons.more_horiz_rounded;
  }
}

// Add/Edit Expense Bottom Sheet
//
// Sections: amount + date, category tiles, what/who (with quick-pick chips from
// earlier expenses), how it was paid, and a collapsible "more details".
class _AddExpenseSheet extends StatefulWidget {
  final ExpenseEntity? expense;
  final ScrollController scrollController;

  /// Earlier expenses, used for the quick-pick title / payee chips.
  final List<ExpenseEntity> history;

  const _AddExpenseSheet({
    this.expense,
    required this.scrollController,
    this.history = const [],
  });

  @override
  State<_AddExpenseSheet> createState() => _AddExpenseSheetState();
}

class _AddExpenseSheetState extends State<_AddExpenseSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _amountController = TextEditingController();
  final _vendorController = TextEditingController();
  final _receiptController = TextEditingController();
  final _notesController = TextEditingController();

  ExpenseCategory _selectedCategory = ExpenseCategory.other;
  String _selectedPaymentMethod = 'Cash';
  DateTime _selectedDate = DateTime.now();
  bool _isRecurring = false;
  bool _showMore = false;
  bool _applyGst = false;
  bool _isInterstate = false;
  bool _claimItc = false;
  double _gstRate = 18;
  final _supplierGstinController = TextEditingController();
  late final List<String> _recentVendors;

  final _paymentMethods = [
    'Cash',
    'UPI',
    'Bank Transfer',
    'Card',
    'Cheque',
    'Other',
  ];

  AppLocalizations get _t =>
      AppLocalizations.of(LanguageService.instance.currentLanguage);

  @override
  void initState() {
    super.initState();
    _recentVendors = ExpenseMath.recentVendors(widget.history);
    final expense = widget.expense;
    if (expense != null) {
      _titleController.text = expense.title;
      _descriptionController.text = expense.description ?? '';
      _amountController.text = MoneyFormat.amount(expense.amount);
      _vendorController.text = expense.vendorName ?? '';
      _receiptController.text = expense.receiptNumber ?? '';
      _notesController.text = expense.notes ?? '';
      _selectedCategory = expense.category;
      _selectedPaymentMethod = ExpenseMath.paymentLabel(expense.paymentMethod);
      _selectedDate = expense.expenseDate;
      _isRecurring = expense.isRecurring;
      _applyGst = expense.isGstApplied;
      _isInterstate = expense.isInterstate;
      _claimItc = expense.claimItc;
      _gstRate = expense.gstRate > 0 ? expense.gstRate : 18;
      _supplierGstinController.text = expense.supplierGstin ?? '';
      _showMore =
          _isRecurring ||
          _applyGst ||
          _descriptionController.text.isNotEmpty ||
          _receiptController.text.isNotEmpty ||
          _notesController.text.isNotEmpty;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _amountController.dispose();
    _vendorController.dispose();
    _receiptController.dispose();
    _notesController.dispose();
    _supplierGstinController.dispose();
    super.dispose();
  }

  Map<String, double> _expenseGstSplit(double amount) {
    if (!_applyGst || amount <= 0 || _gstRate <= 0) {
      return {
        'taxable': amount,
        'cgst': 0,
        'sgst': 0,
        'igst': 0,
      };
    }
    final gst = (amount * _gstRate / 100);
    if (_isInterstate) {
      return {
        'taxable': amount,
        'cgst': 0,
        'sgst': 0,
        'igst': gst,
      };
    }
    final half = gst / 2;
    return {
      'taxable': amount,
      'cgst': half,
      'sgst': half,
      'igst': 0,
    };
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.expense != null;

    return AppFormSheetScaffold(
      scrollController: widget.scrollController,
      icon: Icons.receipt_long_rounded,
      title: isEditing ? 'Edit Expense' : 'Add Expense',
      onClose: () => Navigator.pop(context),
      footer: AppFormSheetFooter(
        cancelLabel: _t.cancel,
        onCancel: () => Navigator.pop(context),
        primaryLabel: isEditing ? 'Update Expense' : 'Add Expense',
        primaryIcon: Icons.check_rounded,
        onPrimary: _saveExpense,
      ),
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildAmountCard(),
            const SizedBox(height: 20),
            _buildLabel(_t.category),
            _buildCategoryTiles(),
            const SizedBox(height: 20),
            _buildTitleSection(),
            const SizedBox(height: 20),
            _buildLabel(_t.expPaidHow),
            _buildPaymentChips(),
            const SizedBox(height: 12),
            _buildMoreDetails(),
          ],
        ),
      ),
    );
  }

  // Big amount field with quick date chips under it.
  Widget _buildAmountCard() {
    final today = DateTime.now();
    final yesterday = today.subtract(const Duration(days: 1));
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: AppColors.accentSoft(context, 0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${_t.expAmountLabel} *',
            style: AppTextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.secondaryText(context),
              fontFamily: 'Poppins',
            ),
          ),
          TextFormField(
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: AppTextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w800,
              color: AppColors.accent(context),
              fontFamily: 'Poppins',
            ),
            decoration: InputDecoration(
              hintText: '0',
              hintStyle: AppTextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w800,
                color: AppColors.mutedText(context),
                fontFamily: 'Poppins',
              ),
              prefixText: '₹ ',
              prefixStyle: AppTextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w800,
                color: AppColors.accent(context),
                fontFamily: 'Poppins',
              ),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              errorBorder: InputBorder.none,
              focusedErrorBorder: InputBorder.none,
              filled: false,
              contentPadding: const EdgeInsets.symmetric(vertical: 4),
            ),
            validator: (v) {
              final value = double.tryParse(v?.trim() ?? '');
              if (v == null || v.trim().isEmpty) return 'Amount is required';
              if (value == null || value <= 0) return 'Invalid amount';
              return null;
            },
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _pickChip(
                label: _t.today,
                selected: _sameDay(_selectedDate, today),
                onTap: () => setState(() => _selectedDate = DateTime.now()),
              ),
              _pickChip(
                label: _t.expYesterday,
                selected: _sameDay(_selectedDate, yesterday),
                onTap: () => setState(() => _selectedDate = yesterday),
              ),
              _pickChip(
                icon: Icons.calendar_today_rounded,
                label: DateFormat('dd MMM yyyy').format(_selectedDate),
                selected:
                    !_sameDay(_selectedDate, today) &&
                    !_sameDay(_selectedDate, yesterday),
                onTap: _selectDate,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Four-per-row category tiles (icon over label).
  Widget _buildCategoryTiles() {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 8.0;
        const perRow = 4;
        final tileWidth = (constraints.maxWidth - gap * (perRow - 1)) / perRow;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: ExpenseCategory.values.map((category) {
            final selected = _selectedCategory == category;
            return GestureDetector(
              onTap: () => setState(() => _selectedCategory = category),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: tileWidth,
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 4,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.action(context).withValues(alpha: 0.12)
                      : AppColors.chipFill(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected
                        ? AppColors.action(context)
                        : AppColors.border(context),
                    width: selected ? 2 : 1,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(category.icon, style: const TextStyle(fontSize: 22)),
                    const SizedBox(height: 4),
                    Text(
                      category.displayName,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: selected
                            ? AppColors.actionBright(context)
                            : AppColors.secondaryText(context),
                        fontFamily: 'Poppins',
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  // Title and payee, each with quick-pick chips from earlier expenses.
  Widget _buildTitleSection() {
    final titles = ExpenseMath.recentTitles(widget.history, _selectedCategory);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel('Expense Title *'),
        TextFormField(
          controller: _titleController,
          textCapitalization: TextCapitalization.words,
          inputFormatters: AppTextCase.formatters(
            TextCapitalization.words,
          ),
          decoration: _inputDecoration(_t.expTitleHint),
          validator: (v) =>
              v?.trim().isEmpty ?? true ? 'Title is required' : null,
        ),
        if (titles.isNotEmpty) ...[
          const SizedBox(height: 8),
          _chipRow(
            label: _t.expQuickPick,
            values: titles,
            onTap: (value) => setState(() => _titleController.text = value),
          ),
        ],
        const SizedBox(height: 16),
        _buildLabel(_t.expPaidToOptional),
        TextFormField(
          controller: _vendorController,
          textCapitalization: TextCapitalization.words,
          inputFormatters: AppTextCase.formatters(
            TextCapitalization.words,
          ),
          decoration: _inputDecoration('e.g., State Electricity Board'),
        ),
        if (_recentVendors.isNotEmpty) ...[
          const SizedBox(height: 8),
          _chipRow(
            label: _t.expRecentPayees,
            values: _recentVendors,
            onTap: (value) => setState(() => _vendorController.text = value),
          ),
        ],
      ],
    );
  }

  Widget _chipRow({
    required String label,
    required List<String> values,
    required ValueChanged<String> onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyle(
            fontSize: 11,
            color: AppColors.mutedText(context),
            fontFamily: 'Poppins',
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final value in values)
              _pickChip(
                label: value,
                selected: false,
                onTap: () => onTap(value),
              ),
          ],
        ),
      ],
    );
  }

  Widget _pickChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    IconData? icon,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.action(context)
              : AppColors.chipFill(context),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected
                ? AppColors.action(context)
                : AppColors.border(context),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 14,
                color: selected
                    ? AppTheme.white
                    : AppColors.secondaryText(context),
              ),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? AppTheme.white
                      : AppColors.secondaryText(context),
                  fontFamily: 'Poppins',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentChips() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _paymentMethods.map((method) {
        return _pickChip(
          icon: _paymentIcon(method),
          label: method,
          selected: _selectedPaymentMethod == method,
          onTap: () => setState(() => _selectedPaymentMethod = method),
        );
      }).toList(),
    );
  }

  // Receipt number, description, notes and recurring, collapsed by default.
  Widget _buildMoreDetails() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _showMore = !_showMore),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Icon(
                  _showMore
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  color: AppColors.accent(context),
                ),
                const SizedBox(width: 6),
                Text(
                  _t.expMoreDetails,
                  style: AppTextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.accent(context),
                    fontFamily: 'Poppins',
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_showMore) ...[
          const SizedBox(height: 8),
          _buildLabel(_t.expReceiptNumber),
          TextFormField(
            controller: _receiptController,
            decoration: _inputDecoration('e.g., INV-1024'),
          ),
          const SizedBox(height: 16),
          _buildLabel(_t.description),
          TextFormField(
            controller: _descriptionController,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: AppTextCase.formatters(
              TextCapitalization.sentences,
            ),
            maxLines: 2,
            decoration: _inputDecoration(''),
          ),
          const SizedBox(height: 16),
          _buildLabel(_t.expNotesLabel),
          TextFormField(
            controller: _notesController,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: AppTextCase.formatters(
              TextCapitalization.sentences,
            ),
            maxLines: 2,
            decoration: _inputDecoration(_t.expNotesLabel),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Recurring Expense',
                      style: AppTextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.accent(context),
                        fontFamily: 'Poppins',
                      ),
                    ),
                    Text(
                      'Mark if this expense repeats monthly',
                      style: AppTextStyle(
                        fontSize: 11,
                        color: AppColors.secondaryText(context),
                        fontFamily: 'Poppins',
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _isRecurring,
                onChanged: (v) => setState(() => _isRecurring = v),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text(_t.expenseApplyGst),
            value: _applyGst,
            onChanged: (v) => setState(() {
              _applyGst = v;
              if (!v) {
                _claimItc = false;
                _isInterstate = false;
              }
            }),
          ),
          if (_applyGst) ...[
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(_t.expenseInterstateGst),
              value: _isInterstate,
              onChanged: (v) => setState(() => _isInterstate = v),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(_t.claimItc),
              subtitle: Text(_t.claimItcHint),
              value: _claimItc,
              onChanged: (v) => setState(() => _claimItc = v),
            ),
            _buildLabel(_t.expenseGstRate),
            Wrap(
              spacing: 8,
              children: [0.0, 5.0, 18.0, 40.0].map((rate) {
                return ChoiceChip(
                  label: Text('${rate.toStringAsFixed(0)}%'),
                  selected: _gstRate == rate,
                  onSelected: (_) => setState(() => _gstRate = rate),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            _buildLabel(_t.expenseSupplierGstin),
            TextFormField(
              controller: _supplierGstinController,
              decoration: _inputDecoration('22AAAAA0000A1Z5'),
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: AppTextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.secondaryText(context),
          fontFamily: 'Poppins',
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: AppTextStyle(
        color: AppColors.mutedText(context),
        fontFamily: 'Poppins',
      ),
      filled: true,
      fillColor: AppColors.inputFill(context),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppColors.border(context)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppColors.border(context)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppColors.accent(context), width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    );
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 30)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: AppColors.action(context),
              onPrimary: AppTheme.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  // Empty text means "no value". While editing, a field that had a value and
  // was cleared returns '' so the old value is actually removed (null would
  // mean "keep as is").
  String? _textOrNull(TextEditingController controller, String? original) {
    final text = controller.text.trim();
    if (text.isNotEmpty) return text;
    return (original != null && original.isNotEmpty) ? '' : null;
  }

  void _saveExpense() {
    if (_formKey.currentState!.validate()) {
      final original = widget.expense;
      final amount = double.parse(_amountController.text.trim());
      final split = _expenseGstSplit(amount);
      Navigator.pop(context, {
        'title': _titleController.text.trim(),
        'description': _textOrNull(
          _descriptionController,
          original?.description,
        ),
        'category': _selectedCategory,
        'amount': amount,
        'paymentMethod': _selectedPaymentMethod,
        'vendorName': _textOrNull(_vendorController, original?.vendorName),
        'receiptNumber': _textOrNull(
          _receiptController,
          original?.receiptNumber,
        ),
        'isRecurring': _isRecurring,
        'expenseDate': _selectedDate,
        'notes': _textOrNull(_notesController, original?.notes),
        'isGstApplied': _applyGst,
        'isInterstate': _isInterstate,
        'taxableValue': split['taxable'] ?? amount,
        'gstRate': _applyGst ? _gstRate : 0.0,
        'cgstAmount': split['cgst'] ?? 0.0,
        'sgstAmount': split['sgst'] ?? 0.0,
        'igstAmount': split['igst'] ?? 0.0,
        'supplierGstin': _supplierGstinController.text.trim().isEmpty
            ? null
            : _supplierGstinController.text.trim(),
        'claimItc': _applyGst && _claimItc,
      });
    }
  }
}

// Expense Details Bottom Sheet
class _ExpenseDetailsSheet extends StatelessWidget {
  final ExpenseEntity expense;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const _ExpenseDetailsSheet({
    required this.expense,
    this.onEdit,
    this.onDelete,
  });

  bool _has(String? value) => value != null && value.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd MMM yyyy, hh:mm a');
    final t = AppLocalizations.of(LanguageService.instance.currentLanguage);

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const GlassSheetHandle(),
          const SizedBox(height: 12),
          // Header
          Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.accentSoft(context, 0.1),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Center(
                  child: Text(
                    expense.category.icon,
                    style: const TextStyle(fontSize: 28),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      expense.title,
                      style: AppTextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.accent(context),
                        fontFamily: 'Poppins',
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      expense.category.displayName,
                      style: AppTextStyle(
                        fontSize: 13,
                        color: AppColors.secondaryText(context),
                        fontFamily: 'Poppins',
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                MoneyFormat.rupee(expense.amount),
                style: const AppTextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.red,
                  fontFamily: 'Poppins',
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Divider(),
          const SizedBox(height: 12),
          // Details
          _buildDetailRow(
            context,
            'Date',
            dateFormat.format(expense.expenseDate),
          ),
          if (_has(expense.paymentMethod))
            _buildDetailRow(context, 'Payment Method', expense.paymentMethod!),
          if (_has(expense.vendorName))
            _buildDetailRow(context, 'Vendor', expense.vendorName!),
          if (_has(expense.receiptNumber))
            _buildDetailRow(
              context,
              t.expReceiptNumber,
              expense.receiptNumber!,
            ),
          if (_has(expense.description))
            _buildDetailRow(context, 'Description', expense.description!),
          if (_has(expense.notes))
            _buildDetailRow(context, t.expNotesLabel, expense.notes!),
          if (expense.isRecurring) _buildDetailRow(context, 'Recurring', 'Yes'),
          if (onEdit != null || onDelete != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                if (onDelete != null)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onDelete,
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: Text(t.expDeleteAction),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.red,
                        side: const BorderSide(color: AppTheme.red),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                if (onDelete != null && onEdit != null)
                  const SizedBox(width: 12),
                if (onEdit != null)
                  Expanded(
                    child: AppPillButton(
                      label: t.expEditAction,
                      icon: Icons.edit_rounded,
                      expanded: true,
                      onPressed: onEdit,
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildDetailRow(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: AppTextStyle(
                fontSize: 13,
                color: AppColors.secondaryText(context),
                fontFamily: 'Poppins',
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.accent(context),
                fontFamily: 'Poppins',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
