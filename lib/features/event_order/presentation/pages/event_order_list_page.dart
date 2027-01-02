import 'package:c_billing/core/services/live_refresh_mixin.dart';
import 'package:c_billing/core/utils/money_format.dart';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:c_billing/core/utils/app_text_case.dart';

import 'package:flutter/material.dart';
import 'package:c_billing/common_widgets/app_data_table.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart' show PdfPageFormat;

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/language_service.dart';
import '../../domain/entities/event_order.dart';
import '../../domain/utils/event_order_cancel_math.dart';
import '../cubit/event_order_cubit.dart';
import '../cubit/event_order_state.dart';
import '../../data/services/event_order_pdf_service.dart';
import '../../data/services/event_order_report_pdf_generator.dart';
import '../../data/services/event_order_sync_service.dart';
import '../../offline/controllers/event_order_offline_controller.dart';
import '../widgets/event_order_payment_qr_sheet.dart';
import '../../../shop/data/repositories/shop_repository.dart';
import '../../../shop/domain/entities/shop.dart';
import '../../../../common_widgets/file_preview_page.dart';
import 'event_order_screen.dart';
import 'event_order_settings_page.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/common_widgets/range_calendar_sheet.dart';
import 'package:c_billing/core/theme/app_depth.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/shell_backdrop.dart';
import 'package:c_billing/common_widgets/app_horizontal_chip_strip.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/common_widgets/desktop_stat_bar.dart';
import 'package:c_billing/common_widgets/pull_to_refresh.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';
import 'package:c_billing/core/ui/app_scroll_behavior.dart';
import 'package:c_billing/core/ui/app_motion.dart';

final _cardDateFormat = DateFormat('dd MMM yyyy');

// Lets the desktop shell header open a new event order.
class EventOrderScreenActions {
  static VoidCallback? add;
}

// Date filter options for event/order list
enum DateFilter {
  all,
  thisWeek,
  nextWeek,
  today,
  thisMonth,
  nextMonth,
  thisYear,
  passed,
  custom,
}

// Event Orders List Page - Premium UI Design
class EventOrderListPage extends StatefulWidget {
  final bool isEmbedded;

  const EventOrderListPage({
    super.key,
    this.isEmbedded = false,
  });

  @override
  State<EventOrderListPage> createState() => _EventOrderListPageState();
}

class _EventOrderListPageState extends State<EventOrderListPage>
    with SingleTickerProviderStateMixin, LiveRefreshMixin<EventOrderListPage> {
  @override
  Set<String> get liveRefreshEntities => const {'eventOrders'};

  final _searchController = TextEditingController();
  final _pdfService = EventOrderPdfService();
  String _searchQuery = '';
  OrderStatus? _selectedStatus;
  String? _processingOrderId;

  // Opens on all dates, so no upcoming or older order is hidden.
  DateFilter _selectedDateFilter = DateFilter.all;
  DateTime? _customStartDate;
  DateTime? _customEndDate;

  // Sync state
  int _unsyncedCount = 0;
  VoidCallback? _offlineControllerListener;

  /// The order list lives below the page's own context, so the desktop header
  /// button has to start from here.
  BuildContext? _belowCubit;

  // Primary colors - aligned with selected light accent
  Color get _primaryColor => AppColors.action(context);
  Color get _primaryDark => AppColors.primaryDark(context);
  static const _orderColor = AppTheme.blue;

  @override
  void initState() {
    super.initState();
    EventOrderScreenActions.add = () {
      final page = _belowCubit;
      if (page != null && page.mounted) _navigateToCreate(page);
    };
    _initSyncService();
  }

  void _initSyncService() {
    // Initialize sync service
    EventOrderSyncService.instance.initialize();

    // Load initial unsynced count
    _loadUnsyncedCount();

    // Listen for offline controller changes
    _offlineControllerListener = () => _loadUnsyncedCount();
    EventOrderOfflineController.instance.addListener(
      _offlineControllerListener!,
    );

    // Also listen for sync service changes
    EventOrderSyncService.instance.addListener(_loadUnsyncedCount);
  }

  Future<void> _loadUnsyncedCount() async {
    final count = await EventOrderOfflineController.instance.getUnsyncedCount();
    if (mounted) {
      setState(() => _unsyncedCount = count);
    }
  }

  @override
  void dispose() {
    EventOrderScreenActions.add = null;
    _searchController.dispose();
    if (_offlineControllerListener != null) {
      EventOrderOfflineController.instance.removeListener(
        _offlineControllerListener!,
      );
    }
    EventOrderSyncService.instance.removeListener(_loadUnsyncedCount);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          EventOrderCubit()..loadEventOrders(),
      child: Builder(
        builder: (context) {
          _belowCubit = context;
          return Scaffold(
          backgroundColor: ShellBackdrop.page(context),
          body: Column(
            children: [
              if (!widget.isEmbedded)
                _buildPremiumAppBar(context)
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 16, 4),
                  child: _eventActionRow(context),
                ),
              Expanded(
                child: Builder(
                  builder: (context) => DesktopCanvas.wide(context)
                      ? Column(
                          children: [
                            _buildStatsSection(),
                            Expanded(child: _buildOrdersTable()),
                          ],
                        )
                      : PullToRefresh(
                    onRefresh: () => _refresh(context),
                    child: CustomScrollView(
                      physics: AppScrollPhysics.alwaysScrollable(),
                      slivers: [
                        SliverToBoxAdapter(child: RepaintBoundary(child: _buildStatsSection())),
                        SliverToBoxAdapter(child: RepaintBoundary(child: _buildSearchAndFilters())),
                        _buildOrdersSliver(),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          floatingActionButton:
              widget.isEmbedded && DesktopCanvas.isDesktopPlatform
              ? null
              : _buildFAB(),
          );
        },
      ),
    );
  }

  Future<void> _refresh(BuildContext context) => PullToRefresh.syncAndReload(
    entities: liveRefreshEntities,
    reload: () async {
      if (!context.mounted) return;
      await context.read<EventOrderCubit>().loadEventOrders(
        searchQuery: _searchQuery,
      );
    },
  );

  Widget _buildPremiumAppBar(BuildContext context) {
    final l10n = AppLocalizations.of(LanguageService.instance.currentLanguage);
    return AppTopBar(
      title: l10n.orders,
      subtitle: l10n.manageYourEventsAndOrders,
      actions: _eventBarActions(context),
    );
  }

  Widget _eventActionRow(BuildContext context) {
    final actions = _eventBarActions(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        for (var i = 0; i < actions.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          actions[i],
        ],
      ],
    );
  }

  List<Widget> _eventBarActions(BuildContext context) {
    final l10n = AppLocalizations.of(LanguageService.instance.currentLanguage);
    return [
      if (_unsyncedCount > 0)
        GestureDetector(
          onTap: () {
            EventOrderSyncService.instance.syncNow();
            GlassyToast.show(context, l10n.syncing, kind: GlassyToastKind.primary);
          },
          child: Chip(
            backgroundColor: AppTheme.toneAmber.withValues(alpha: 0.16),
            avatar: Icon(
              Icons.cloud_upload_rounded,
              size: 16,
              color: AppTheme.toneAmber,
            ),
            label: Text(
              '$_unsyncedCount',
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: AppTheme.toneAmber,
              ),
            ),
          ),
        ),
      BlocBuilder<EventOrderCubit, EventOrderState>(
        builder: (context, state) {
          final orders = state is EventOrderLoaded ? state.orders : null;
          return AppTopBar.action(
            icon: Icons.summarize_rounded,
            onTap: orders != null && orders.isNotEmpty
                ? () => _showReportBottomSheet(context, orders)
                : null,
          );
        },
      ),
      BlocBuilder<EventOrderCubit, EventOrderState>(
        builder: (context, state) {
          return AppTopBar.action(
            icon: Icons.refresh_rounded,
            onTap: () => context.read<EventOrderCubit>().loadEventOrders(
              searchQuery: _searchQuery,
            ),
          );
        },
      ),
      AppTopBar.action(
        icon: Icons.settings_rounded,
        onTap: () => _openSettings(context),
      ),
    ];
  }

  Widget _buildStatsSection() {
    return BlocBuilder<EventOrderCubit, EventOrderState>(
      builder: (context, state) {
        int totalOrders = 0;
        int pendingCount = 0;
        int confirmedCount = 0;
        int cancelledCount = 0;

        if (state is EventOrderLoaded) {
          final orders = state.orders;
          totalOrders = orders.length;
          pendingCount = orders
              .where((o) => o.status == OrderStatus.pending)
              .length;
          confirmedCount = orders
              .where((o) => o.status == OrderStatus.confirmed)
              .length;
          cancelledCount = orders
              .where((o) => o.status == OrderStatus.cancelled)
              .length;
        }

        final l10n = AppLocalizations.of(
          LanguageService.instance.currentLanguage,
        );
        final expand = widget.isEmbedded;
        final cards = [
          _buildStatCard(
            expand: expand,
            title: l10n.all,
            value: totalOrders,
            icon: Icons.all_inbox_rounded,
            gradient: [_primaryColor, _primaryDark],
            isActive: _selectedStatus == null,
            onTap: () => _onStatusFilterChanged(null),
          ),
          _buildStatCard(
            expand: expand,
            title: l10n.pending,
            value: pendingCount,
            icon: Icons.schedule_rounded,
            gradient: [AppTheme.orange, AppTheme.orangeAccent],
            isActive: _selectedStatus == OrderStatus.pending,
            onTap: () => _onStatusFilterChanged(OrderStatus.pending),
          ),
          _buildStatCard(
            expand: expand,
            title: l10n.confirmed,
            value: confirmedCount,
            icon: Icons.check_circle_rounded,
            gradient: [AppTheme.green, AppTheme.lightGreen],
            isActive: _selectedStatus == OrderStatus.confirmed,
            onTap: () => _onStatusFilterChanged(OrderStatus.confirmed),
          ),
          _buildStatCard(
            expand: expand,
            title: l10n.cancelled,
            value: cancelledCount,
            icon: Icons.cancel_rounded,
            gradient: [AppTheme.toneRose, AppTheme.red],
            isActive: _selectedStatus == OrderStatus.cancelled,
            onTap: () =>
                _onStatusFilterChanged(OrderStatus.cancelled),
          ),
        ];

        if (widget.isEmbedded && DesktopCanvas.isDesktopPlatform) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 4),
            child: DesktopStatBar(
              stats: [
                DesktopStat(
                  value: '$totalOrders',
                  label: l10n.all,
                  selected: _selectedStatus == null,
                  onTap: () => _onStatusFilterChanged(null),
                ),
                DesktopStat(
                  value: '$pendingCount',
                  label: l10n.pending,
                  selected: _selectedStatus == OrderStatus.pending,
                  onTap: () =>
                      _onStatusFilterChanged(OrderStatus.pending),
                ),
                DesktopStat(
                  value: '$confirmedCount',
                  label: l10n.confirmed,
                  selected: _selectedStatus == OrderStatus.confirmed,
                  onTap: () =>
                      _onStatusFilterChanged(OrderStatus.confirmed),
                ),
                DesktopStat(
                  value: '$cancelledCount',
                  label: l10n.cancelled,
                  selected: _selectedStatus == OrderStatus.cancelled,
                  onTap: () =>
                      _onStatusFilterChanged(OrderStatus.cancelled),
                ),
              ],
            ),
          );
        }

        if (widget.isEmbedded) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 4),
            child: Row(
              children: [
                for (var i = 0; i < cards.length; i++) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(child: cards[i]),
                ],
              ],
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: AppHorizontalChipStrip(
            framed: false,
            child: Row(
              children: [
                for (var i = 0; i < cards.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  cards[i],
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatCard({
    required String title,
    required int value,
    required IconData icon,
    required List<Color> gradient,
    required bool isActive,
    required VoidCallback onTap,
    bool expand = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: expand ? double.infinity : 76,
        padding: EdgeInsets.symmetric(
          vertical: expand ? 16 : 14,
          horizontal: 8,
        ),
        decoration: BoxDecoration(
          gradient: isActive
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: gradient,
                )
              : null,
          color: isActive ? null : AppColors.chipFill(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isActive ? AppTheme.transparent : AppColors.border(context),
            width: 1,
          ),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: gradient[0].withValues(alpha: 0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: isActive ? AppTheme.white : gradient[0],
              size: 20,
            ),
            const SizedBox(height: 8),
            Text(
              value.toString(),
              style: AppTextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                fontFamily: 'Poppins',
                color: isActive
                    ? AppTheme.white
                    : AppColors.primaryText(context),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: AppTextStyle(
                fontSize: 9,
                color: isActive
                    ? AppTheme.white.withValues(alpha: 0.85)
                    : AppColors.secondaryText(context),
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchAndFilters() {
    final hPad = widget.isEmbedded ? 24.0 : 16.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BlocBuilder<EventOrderCubit, EventOrderState>(
            builder: (context, state) {
              final allOrders = state is EventOrderLoaded
                  ? state.orders
                  : <EventOrder>[];
              final itemCount = _visibleOrders(allOrders).length;
              return Row(
                children: [
                  Expanded(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: AppDepth.card(context),
                      ),
                      child: TextField(
                      controller: _searchController,
                      onChanged: (value) {
                        setState(() => _searchQuery = value);
                        context.read<EventOrderCubit>().loadEventOrders(
                          searchQuery: value,
                        );
                      },
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 14,
                        color: AppColors.primaryText(context),
                      ),
                      decoration: InputDecoration(
                        hintText: AppLocalizations.of(
                          LanguageService.instance.currentLanguage,
                        ).searchEventsOrOrders,
                        hintStyle: AppTextStyle(
                          color: AppColors.mutedText(context),
                          fontFamily: 'Poppins',
                        ),
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          color: _searchQuery.isNotEmpty
                              ? AppColors.actionBright(context)
                              : AppColors.mutedText(context),
                        ),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                tooltip: 'Clear',
                                icon: Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: AppColors.mutedText(context),
                                ),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                  context
                                      .read<EventOrderCubit>()
                                      .loadEventOrders(
                                      );
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: AppColors.inputFill(context),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: AppColors.border(context),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: _primaryColor,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: _primaryColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _primaryColor.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Text(
                      '$itemCount',
                      style: AppTextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        fontFamily: 'Poppins',
                        color: AppColors.actionBright(context),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          _buildDateFilterChips(),
          if (_selectedStatus != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _onStatusFilterChanged(null),
                icon: const Icon(Icons.filter_alt_off_rounded, size: 16),
                label: const Text(
                  'Clear status',
                  style: AppTextStyle(fontFamily: 'Poppins', fontSize: 12),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.secondaryText(context),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOrdersSliver() {
    return BlocBuilder<EventOrderCubit, EventOrderState>(
      builder: (context, state) {
        if (state is EventOrderLoading) {
          return SliverFillRemaining(
            child: Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(_primaryColor),
              ),
            ),
          );
        }

        if (state is EventOrderError) {
          return SliverFillRemaining(child: _buildErrorState(context));
        }

        if (state is EventOrderLoaded) {
          final allOrders = state.orders;
          final orders = _visibleOrders(allOrders);

          if (orders.isEmpty) {
            return SliverFillRemaining(child: _buildEmptyState());
          }

          return SliverPadding(
            padding: EdgeInsets.fromLTRB(
              widget.isEmbedded ? 24 : 16,
              0,
              widget.isEmbedded ? 24 : 16,
              100,
            ),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) => _buildOrderCard(context, orders[index]),
                childCount: orders.length,
              ),
            ),
          );
        }

        return const SliverToBoxAdapter(child: SizedBox());
      },
    );
  }

  /// Order list of wide desktop windows. The totals are the sums of the orders
  /// shown, as in the order report.
  Widget _buildOrdersTable() {
    final l = AppLocalizations.of(LanguageService.instance.currentLanguage);
    return BlocBuilder<EventOrderCubit, EventOrderState>(
      builder: (context, state) {
        if (state is EventOrderError) return _buildErrorState(context);
        final orders = state is EventOrderLoaded
            ? _visibleOrders(state.orders)
            : const <EventOrder>[];
        double sum(double Function(EventOrder o) of) =>
            orders.fold(0.0, (total, o) => total + of(o));
        AppTableColumn<EventOrder> money(
          String id,
          String label,
          double Function(EventOrder o) of, {
          Color? Function(EventOrder o)? color,
          bool canHide = true,
        }) => AppTableColumn(
          id: id,
          label: label,
          width: 108,
          tightWidth: 94,
          isNumber: true,
          canHide: canHide,
          sortKey: of,
          cell: (context, o, _) => TableCells.money(
            context,
            of(o),
            bold: true,
            color: color?.call(o),
          ),
          total: (context) => TableCells.money(context, sum(of), bold: true),
        );

        final side = widget.isEmbedded ? 24.0 : 16.0;
        return Padding(
          padding: EdgeInsets.fromLTRB(side, 10, side, 16),
          child: AppDataTable<EventOrder>(
            id: 'order',
            rows: orders,
            rowId: (o) => o.id,
            localizations: l,
            amountOf: (o) => o.totalAmount,
            // The search reads the orders again. The table stays, so the
            // search field keeps the cursor.
            isLoading: state is! EventOrderLoaded,
            emptyState: AppTableEmpty(
              icon: Icons.shopping_bag_outlined,
              title: l.noOrdersFound,
              subtitle: l.tapToCreateFirstOrder,
            ),
            filterKey: (
              _searchQuery,
              _selectedStatus,
              _selectedDateFilter,
              _customStartDate,
              _customEndDate,
            ),
            searchQuery: _searchQuery,
            searchHint: l.searchEventsOrOrders,
            onSearchChanged: (value) {
              _searchController.text = value;
              setState(() => _searchQuery = value);
              context.read<EventOrderCubit>().loadEventOrders(
                searchQuery: value,
              );
            },
            filtersBelow: true,
            filters: AppTableSegments(
              options: [
                (DateFilter.all, l.all),
                (DateFilter.thisWeek, 'This Week'),
                (DateFilter.nextWeek, 'Next Week'),
                (DateFilter.today, 'Today'),
                (DateFilter.thisMonth, 'This Month'),
                (DateFilter.nextMonth, 'Next Month'),
                (DateFilter.thisYear, 'This Year'),
                (DateFilter.passed, 'Passed'),
                (DateFilter.custom, _customDateLabel),
              ],
              selected: _selectedDateFilter,
              onSelected: _onDateFilterChanged,
            ),
            onRefresh: () => _refresh(context),
            onRowTap: (o) => _navigateToEdit(context, o),
            columns: [
              AppTableColumn(
                id: 'date',
                label: l.eventOrderDate,
                width: 120,
                tightWidth: 104,
                descendingFirst: true,
                sortKey: (o) => o.eventDate,
                cell: (context, o, look) =>
                    TableCells.date(context, o.eventDate, look: look),
              ),
              AppTableColumn(
                id: 'name',
                label: l.order,
                width: 150,
                tightWidth: 120,
                flex: 5,
                canHide: false,
                sortKey: (o) => o.orderName.toLowerCase(),
                cell: (context, o, look) => TableCells.title(
                  context,
                  o.orderName,
                  sub: [
                    if (o.subEvents.isNotEmpty)
                      '${o.subEvents.length} scheduled',
                    if (o.items.isNotEmpty) '${o.items.length} ${l.items}',
                  ].join(' · '),
                  look: look,
                ),
                total: (context) =>
                    TableCells.text(context, l.total, weight: FontWeight.w700),
              ),
              AppTableColumn(
                id: 'customer',
                label: l.customer,
                width: 130,
                tightWidth: 110,
                flex: 4,
                sortKey: (o) => o.customerName.toLowerCase(),
                cell: (context, o, look) => TableCells.title(
                  context,
                  o.customerName,
                  sub: o.customerContact,
                  look: look,
                ),
              ),
              AppTableColumn(
                id: 'status',
                label: l.tableStatus,
                width: 124,
                tightWidth: 104,
                sortKey: (o) => o.status.index,
                cell: (context, o, _) {
                  final reason = o.cancellationReason?.trim() ?? '';
                  return TableCells.chip(
                    context,
                    o.status.displayName,
                    _getStatusInfo(o.status)['color'] as Color,
                    message: o.isCancelled && reason.isNotEmpty
                        ? '${l.cancellationReasonLabel}: $reason'
                        : null,
                  );
                },
              ),
              money('total', l.total, (o) => o.totalAmount, canHide: false),
              money('advance', l.tableAdvance, (o) => o.advanceAmount),
              money(
                'due',
                l.tableDue,
                (o) => o.remainingAmount,
                canHide: false,
                // Nothing is collected for a cancelled order.
                color: (o) => o.remainingAmount > 0 && !o.isCancelled
                    ? AppTheme.toneRose
                    : AppColors.mutedText(context),
              ),
              TableCells.syncColumn(l, (o) => o.isSynced),
              TableCells.actionsColumn(
                l,
                width: 118,
                buttons: (_, o) => _orderButtons(context, l, o),
              ),
            ],
          ),
        );
      },
    );
  }

  /// The buttons used most. The others, also cancel and delete, are in the
  /// menu, so they are not pressed by mistake.
  List<Widget> _orderButtons(
    BuildContext context,
    AppLocalizations l,
    EventOrder order,
  ) {
    final busy = _processingOrderId == order.id;
    return [
      TableCells.action(
        context,
        icon: Icons.receipt_long_rounded,
        tooltip: l.tableInvoice,
        busy: busy,
        onTap: () => _showInvoicePreview(context, order),
      ),
      TableCells.action(
        context,
        icon: Icons.print_rounded,
        tooltip: l.printOrder,
        busy: busy,
        onTap: () => _printOrder(context, order),
      ),
      MenuAnchor(
        menuChildren: [
          for (final (icon, label, color, onTap) in [
            (
              Icons.qr_code_2_rounded,
              l.viewQr,
              null,
              () => showEventOrderPaymentQrSheet(
                context: context,
                order: order,
              ),
            ),
            (
              Icons.share_rounded,
              l.share,
              null,
              () => _shareOrder(context, order),
            ),
            if (EventOrderCancelMath.canCancel(order.status))
              (
                Icons.cancel_outlined,
                l.cancelOrder,
                null,
                () => _confirmCancel(context, order),
              ),
            (
              Icons.delete_outline_rounded,
              l.delete,
              AppTheme.red,
              () => _confirmDelete(context, order),
            ),
          ])
            MenuItemButton(
              leadingIcon: Icon(icon, size: 17, color: color),
              onPressed: busy ? null : () => onTap(),
              child: Text(label, style: TableCells.style(context, color: color)),
            ),
        ],
        builder: (context, menu, _) => TableCells.action(
          context,
          icon: Icons.more_vert_rounded,
          tooltip: l.tableMore,
          onTap: () => menu.isOpen ? menu.close() : menu.open(),
        ),
      ),
    ];
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: _primaryColor.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.shopping_bag_rounded,
              size: 64,
              color: AppColors.actionBright(context).withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            AppLocalizations.of(
              LanguageService.instance.currentLanguage,
            ).noOrdersFound,
            style: AppTextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              fontFamily: 'Poppins',
              color: AppColors.primaryText(context),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            AppLocalizations.of(
              LanguageService.instance.currentLanguage,
            ).tapToCreateFirstOrder,
            style: AppTextStyle(
              fontSize: 13,
              fontFamily: 'Poppins',
              color: AppColors.mutedText(context),
            ),
          ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  Widget _buildErrorState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppTheme.red.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.error_outline_rounded,
              size: 56,
              color: AppTheme.red,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            AppLocalizations.of(
              LanguageService.instance.currentLanguage,
            ).errorLoadingOrders,
            style: AppTextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              fontFamily: 'Poppins',
              color: AppColors.primaryText(context),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            AppLocalizations.of(
              LanguageService.instance.currentLanguage,
            ).pleaseTryAgain,
            style: AppTextStyle(
              fontSize: 13,
              fontFamily: 'Poppins',
              color: AppColors.mutedText(context),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: () => context.read<EventOrderCubit>().loadEventOrders(
            ),
            icon: const Icon(Icons.refresh_rounded),
            label: Text(
              AppLocalizations.of(
                LanguageService.instance.currentLanguage,
              ).retry,
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: _primaryColor,
              foregroundColor: AppTheme.white,
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderCard(BuildContext context, EventOrder order) {
    final statusInfo = _getStatusInfo(order.status);
    final dueColor = order.remainingAmount > 0
        ? AppTheme.orange
        : AppTheme.green;
    final isBusy = _processingOrderId == order.id;
    final metaParts = <String>[
      _cardDateFormat.format(order.eventDate),
      if (order.subEvents.isNotEmpty) '${order.subEvents.length} scheduled',
      if (order.items.isNotEmpty) '${order.items.length} items',
      if (order.customerContact.isNotEmpty) order.customerContact,
    ];

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: order.status == OrderStatus.pending
              ? AppTheme.orange.withValues(alpha: 0.35)
              : AppColors.border(context),
        ),
        boxShadow: AppDepth.card(context),
      ),
      child: Material(
        color: AppTheme.transparent,
        child: InkWell(
          onTap: () => _navigateToEdit(context, order),
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 10, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: _orderColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.shopping_bag_rounded,
                        color: _orderColor,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            order.orderName,
                            style: AppTextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              fontFamily: 'Poppins',
                              color: AppColors.primaryText(context),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            order.customerName,
                            style: AppTextStyle(
                              fontSize: 13,
                              fontFamily: 'Poppins',
                              color: AppColors.secondaryText(context),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: (statusInfo['color'] as Color).withValues(
                              alpha: 0.12,
                            ),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            order.status.displayName,
                            style: AppTextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              fontFamily: 'Poppins',
                              color: statusInfo['color'] as Color,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Icon(
                          order.isSynced
                              ? Icons.cloud_done_rounded
                              : Icons.cloud_upload_rounded,
                          size: 16,
                          color: order.isSynced
                              ? AppTheme.green700
                              : AppTheme.orange700,
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  metaParts.join('  ·  '),
                  style: AppTextStyle(
                    fontSize: 12,
                    fontFamily: 'Poppins',
                    color: AppColors.mutedText(context),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    gradient: AppDepth.well(context),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildAmountColumn(
                          'Total',
                          order.totalAmount,
                          AppColors.primaryText(context),
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 32,
                        color: AppColors.border(context),
                      ),
                      Expanded(
                        child: _buildAmountColumn(
                          'Advance',
                          order.advanceAmount,
                          AppTheme.green,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 32,
                        color: AppColors.border(context),
                      ),
                      Expanded(
                        child: _buildAmountColumn(
                          'Due',
                          order.remainingAmount,
                          dueColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _buildIconAction(
                      icon: Icons.receipt_long_rounded,
                      tooltip: 'Invoice',
                      color: AppTheme.teal,
                      isLoading: isBusy,
                      onTap: () => _showInvoicePreview(context, order),
                    ),
                    _buildIconAction(
                      icon: Icons.qr_code_2_rounded,
                      tooltip: AppLocalizations.of(
                        LanguageService.instance.currentLanguage,
                      ).viewQr,
                      color: AppTheme.blue,
                      isLoading: isBusy,
                      onTap: () => showEventOrderPaymentQrSheet(
                        context: context,
                        order: order,
                      ),
                    ),
                    _buildIconAction(
                      icon: Icons.share_rounded,
                      tooltip: 'Share',
                      color: _primaryColor,
                      isLoading: isBusy,
                      onTap: () => _shareOrder(context, order),
                    ),
                    _buildIconAction(
                      icon: Icons.print_rounded,
                      tooltip: AppLocalizations.of(
                        LanguageService.instance.currentLanguage,
                      ).printOrder,
                      color: AppTheme.orange,
                      isLoading: isBusy,
                      onTap: () => _printOrder(context, order),
                    ),
                    const Spacer(),
                    if (EventOrderCancelMath.canCancel(order.status))
                      _buildIconAction(
                        icon: Icons.cancel_outlined,
                        tooltip: AppLocalizations.of(
                          LanguageService.instance.currentLanguage,
                        ).cancelOrder,
                        color: AppTheme.orange,
                        onTap: () => _confirmCancel(context, order),
                      ),
                    _buildIconAction(
                      icon: Icons.delete_outline_rounded,
                      tooltip: 'Delete',
                      color: AppTheme.red,
                      onTap: () => _confirmDelete(context, order),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.mutedText(context),
                    ),
                  ],
                ),
                if (order.isCancelled &&
                    (order.cancellationReason?.trim().isNotEmpty ?? false)) ...[
                  const SizedBox(height: 6),
                  Text(
                    '${AppLocalizations.of(LanguageService.instance.currentLanguage).cancellationReasonLabel}: ${order.cancellationReason}',
                    style: AppTextStyle(
                      fontSize: 12,
                      fontFamily: 'Poppins',
                      color: AppColors.mutedText(context),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildIconAction({
    required IconData icon,
    required String tooltip,
    required Color color,
    required VoidCallback onTap,
    bool isLoading = false,
  }) {
    // Same 40 px round button as a compact IconButton, but much cheaper to
    // build: each order card has up to six of these.
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: !isLoading,
        child: InkResponse(
          onTap: isLoading ? null : onTap,
          radius: 20,
          child: SizedBox.square(
            dimension: 40,
            child: Center(
              child: isLoading
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: color,
                      ),
                    )
                  : Icon(icon, size: 20, color: color),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAmountColumn(String label, double amount, Color color) {
    return Column(
      children: [
        Text(
          label,
          style: AppTextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w500,
            fontFamily: 'Poppins',
            color: AppColors.mutedText(context),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '₹${_formatAmount(amount)}',
          style: AppTextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            fontFamily: 'Poppins',
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildFAB() {
    return Builder(
      builder: (context) {
        return FloatingActionButton.extended(
          onPressed: () => _navigateToCreate(context),
          backgroundColor: _primaryColor,
          elevation: 4,
          highlightElevation: 8,
          icon: const Icon(Icons.add_rounded, color: AppTheme.white),
          label: const Text(
            'New Order',
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w600,
              color: AppTheme.white,
            ),
          ),
        );
      },
    );
  }

  Map<String, dynamic> _getStatusInfo(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return {'color': AppTheme.orange, 'icon': Icons.schedule_rounded};
      case OrderStatus.confirmed:
        return {'color': AppTheme.blue, 'icon': Icons.check_circle_rounded};
      case OrderStatus.inProgress:
        return {'color': _primaryColor, 'icon': Icons.sync_rounded};
      case OrderStatus.delivered:
        return {'color': AppTheme.green, 'icon': Icons.task_alt_rounded};
      case OrderStatus.cancelled:
        return {'color': AppTheme.red, 'icon': Icons.cancel_rounded};
      case OrderStatus.convertedToBill:
        return {'color': AppTheme.teal, 'icon': Icons.receipt_long_rounded};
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

  String get _customDateLabel =>
      _selectedDateFilter == DateFilter.custom && _customStartDate != null
      ? '${DateFormat('dd/MM').format(_customStartDate!)} - ${DateFormat('dd/MM').format(_customEndDate ?? _customStartDate!)}'
      : 'Custom';

  // Build date filter chips row
  Widget _buildDateFilterChips() {
    return AppHorizontalChipStrip(
      child: Row(
        children: [
          _buildDateFilterChip(
            label: 'All',
            filter: DateFilter.all,
            icon: Icons.all_inclusive_rounded,
          ),
          const SizedBox(width: 8),
          _buildDateFilterChip(
            label: 'This Week',
            filter: DateFilter.thisWeek,
            icon: Icons.view_week_rounded,
          ),
          const SizedBox(width: 8),
          _buildDateFilterChip(
            label: 'Next Week',
            filter: DateFilter.nextWeek,
            icon: Icons.next_week_rounded,
          ),
          const SizedBox(width: 8),
          _buildDateFilterChip(
            label: 'Today',
            filter: DateFilter.today,
            icon: Icons.today_rounded,
          ),
          const SizedBox(width: 8),
          _buildDateFilterChip(
            label: 'This Month',
            filter: DateFilter.thisMonth,
            icon: Icons.calendar_month_rounded,
          ),
          const SizedBox(width: 8),
          _buildDateFilterChip(
            label: 'Next Month',
            filter: DateFilter.nextMonth,
            icon: Icons.event_rounded,
          ),
          const SizedBox(width: 8),
          _buildDateFilterChip(
            label: 'This Year',
            filter: DateFilter.thisYear,
            icon: Icons.calendar_today_rounded,
          ),
          const SizedBox(width: 8),
          _buildDateFilterChip(
            label: 'Passed',
            filter: DateFilter.passed,
            icon: Icons.history_rounded,
          ),
          const SizedBox(width: 8),
          _buildDateFilterChip(
            label: _customDateLabel,
            filter: DateFilter.custom,
            icon: Icons.date_range_rounded,
          ),
        ],
      ),
    );
  }

  Widget _buildDateFilterChip({
    required String label,
    required DateFilter filter,
    required IconData icon,
  }) {
    final isSelected = _selectedDateFilter == filter;
    return GestureDetector(
      onTap: () => _onDateFilterChanged(filter),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          gradient: AppDepth.face(
            isSelected ? _primaryColor : AppColors.card(context),
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected ? _primaryColor : AppColors.border(context),
          ),
          boxShadow: AppDepth.control(context),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: isSelected
                  ? AppTheme.white
                  : AppColors.secondaryText(context),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: AppTextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                fontFamily: 'Poppins',
                color: isSelected
                    ? AppTheme.white
                    : AppColors.primaryText(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _onDateFilterChanged(DateFilter filter) async {
    if (filter == DateFilter.custom) {
      await _showCustomDateRangePicker();
    } else {
      setState(() {
        _selectedDateFilter = filter;
        _customStartDate = null;
        _customEndDate = null;
      });
    }
  }

  Future<void> _showCustomDateRangePicker() async {
    final now = DateTime.now();
    final initialRange = DateTimeRange(
      start: _customStartDate ?? now.subtract(const Duration(days: 7)),
      end: _customEndDate ?? now,
    );

    final picked = await showAppRangeCalendar(
      context: context,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 2),
      initialDateRange: initialRange,
    );

    if (picked != null) {
      setState(() {
        _selectedDateFilter = DateFilter.custom;
        _customStartDate = picked.start;
        _customEndDate = picked.end;
      });
    }
  }

  // Get date range based on selected filter Returns null for 'all' and 'passed' filters which need special handling
  (DateTime start, DateTime end)? _getDateRange() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    switch (_selectedDateFilter) {
      case DateFilter.all:
        // Return null to indicate no date filtering
        return null;
      case DateFilter.passed:
        // Return null - will be handled specially in _visibleOrders
        return null;
      case DateFilter.today:
        return (today, today.add(const Duration(days: 1)));
      case DateFilter.thisWeek:
        // Get start of week (Monday)
        final weekStart = today.subtract(Duration(days: today.weekday - 1));
        final weekEnd = weekStart.add(const Duration(days: 7));
        return (weekStart, weekEnd);
      case DateFilter.nextWeek:
        // Get start of next week (Monday)
        final thisWeekStart = today.subtract(Duration(days: today.weekday - 1));
        final nextWeekStart = thisWeekStart.add(const Duration(days: 7));
        final nextWeekEnd = nextWeekStart.add(const Duration(days: 7));
        return (nextWeekStart, nextWeekEnd);
      case DateFilter.thisMonth:
        final monthStart = DateTime(now.year, now.month, 1);
        final monthEnd = DateTime(now.year, now.month + 1, 1);
        return (monthStart, monthEnd);
      case DateFilter.nextMonth:
        final nextMonthStart = DateTime(now.year, now.month + 1, 1);
        final nextMonthEnd = DateTime(now.year, now.month + 2, 1);
        return (nextMonthStart, nextMonthEnd);
      case DateFilter.thisYear:
        final yearStart = DateTime(now.year, 1, 1);
        final yearEnd = DateTime(now.year + 1, 1, 1);
        return (yearStart, yearEnd);
      case DateFilter.custom:
        if (_customStartDate != null) {
          final start = DateTime(
            _customStartDate!.year,
            _customStartDate!.month,
            _customStartDate!.day,
          );
          final end = _customEndDate != null
              ? DateTime(
                  _customEndDate!.year,
                  _customEndDate!.month,
                  _customEndDate!.day,
                ).add(const Duration(days: 1))
              : start.add(const Duration(days: 1));
          return (start, end);
        }
        // Default to this week if no custom dates
        final weekStart = today.subtract(Duration(days: today.weekday - 1));
        final weekEnd = weekStart.add(const Duration(days: 7));
        return (weekStart, weekEnd);
    }
  }

  // Filter orders by date range
  List<EventOrder> _visibleOrders(List<EventOrder> orders) {
    final status = _selectedStatus;
    if (status != null) {
      orders = orders.where((order) => order.status == status).toList();
    }
    // Handle 'all' filter - return all orders
    if (_selectedDateFilter == DateFilter.all) {
      return orders;
    }

    // Handle 'passed' filter - return orders with event date before today
    if (_selectedDateFilter == DateFilter.passed) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      return orders.where((order) {
        final orderDate = DateTime(
          order.eventDate.year,
          order.eventDate.month,
          order.eventDate.day,
        );
        return orderDate.isBefore(today);
      }).toList();
    }

    final dateRange = _getDateRange();
    if (dateRange == null) return orders;

    final (start, end) = dateRange;
    return orders.where((order) {
      final orderDate = DateTime(
        order.eventDate.year,
        order.eventDate.month,
        order.eventDate.day,
      );
      return orderDate.isAfter(start.subtract(const Duration(days: 1))) &&
          orderDate.isBefore(end);
    }).toList();
  }

  void _onStatusFilterChanged(OrderStatus? status) {
    setState(() {
      _selectedStatus = _selectedStatus == status ? null : status;
    });
  }

  void _navigateToCreate(BuildContext context) async {
    final cubit = context.read<EventOrderCubit>();
    final result = await showAppPage(
      context,
      BlocProvider.value(
        value: cubit,
        child: const EventOrderScreen(),
      ),
    );
    if (result == true) {
      cubit.loadEventOrders(searchQuery: _searchQuery);
    }
  }

  void _navigateToEdit(BuildContext context, EventOrder order) async {
    final cubit = context.read<EventOrderCubit>();
    final result = await showAppPage(
      context,
      BlocProvider.value(
        value: cubit,
        child: EventOrderScreen(existingOrder: order),
      ),
    );
    if (result == true) {
      cubit.loadEventOrders(searchQuery: _searchQuery);
    }
  }

  // Open settings page
  void _openSettings(BuildContext context) async {
    await showAppPage(context, const EventOrderSettingsPage());
  }

  // Show invoice preview with share/print options
  Future<void> _showInvoicePreview(
    BuildContext context,
    EventOrder order,
  ) async {
    if (_processingOrderId != null) {
      debugPrint(
        '[EventOrderList] Already processing order: $_processingOrderId, resetting...',
      );
      // Reset stale state and allow retry
      setState(() => _processingOrderId = null);
      _pdfService.resetGeneratingState();
    }

    setState(() => _processingOrderId = order.id);

    // Clear any existing snackbars first
    GlassyToast.dismiss();

    debugPrint(
      '[EventOrderList] Starting invoice preview for: ${order.orderName}',
    );

    // Track if dialog is shown to ensure proper cleanup
    bool dialogShown = false;

    // Helper to safely close dialog
    void closeDialog() {
      if (dialogShown && mounted) {
        try {
          Navigator.of(context, rootNavigator: true).pop();
          dialogShown = false;
        } catch (e) {
          debugPrint('[EventOrderList] Error closing dialog: $e');
        }
      }
    }

    // Show loading dialog instead of snackbar for better UX
    showAppDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(color: _primaryColor),
              const SizedBox(width: 20),
              const Expanded(
                child: Text(
                  'Generating invoice...',
                  style: AppTextStyle(fontFamily: 'Poppins'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    dialogShown = true;

    // Allow dialog to render
    await Future.delayed(const Duration(milliseconds: 50));

    try {
      if (!mounted) {
        closeDialog();
        return;
      }

      debugPrint('[EventOrderList] Fetching shop details...');
      Shop shop;
      try {
        shop = await ShopRepository().getShopDetailsForPrint();
        debugPrint('[EventOrderList] Got shop: ${shop.shopName}');
      } catch (shopError) {
        debugPrint(
          '[EventOrderList] Shop fetch error: $shopError, using empty shop',
        );
        shop = Shop.empty;
      }

      if (!mounted) {
        closeDialog();
        return;
      }

      debugPrint('[EventOrderList] Generating PDF...');
      final posFormat = await _pdfService.isPosFormat();
      debugPrint(
        '[EventOrderList] Order details - name: ${order.orderName}, type: ${order.orderType}, items: ${order.items.length}, subEvents: ${order.subEvents.length}',
      );

      // Generate PDF document with timeout to prevent hanging
      final pdf = await _pdfService
          .generateEventOrderPdf(order: order, shopDetails: shop)
          .timeout(
            const Duration(seconds: 30),
            onTimeout: () {
              throw Exception('PDF generation timed out. Please try again.');
            },
          );

      debugPrint('[EventOrderList] PDF document generated, saving bytes...');
      final pdfBytes = await pdf.save().timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          throw Exception('PDF save timed out. Please try again.');
        },
      );
      debugPrint('[EventOrderList] PDF bytes: ${pdfBytes.length}');

      if (pdfBytes.isEmpty) {
        throw Exception('PDF generation failed - empty result');
      }

      if (kIsWeb) {
        closeDialog();
        if (!mounted || !context.mounted) return;
        setState(() => _processingOrderId = null);
        await FilePreviewPage.open(
          context,
          bytes: pdfBytes,
          fileName: 'Order Invoice - ${order.orderName}',
          fileType: FilePreviewType.pdf,
          subtitle: DateFormat('dd MMM yyyy').format(order.eventDate),
          customerPhone: order.customerContact,
          onViewPaymentQr: () => showEventOrderPaymentQrSheet(
            context: context,
            order: order,
          ),
          printPageFormat: posFormat ? PdfPageFormat.roll80 : null,
          rebuildPdfForPrint: posFormat
              ? (format) => _pdfService.buildPosPdfBytes(
                  order: order,
                  shopDetails: shop,
                  pageFormat: format,
                )
              : null,
        );
        return;
      }

      // Save PDF to temp file for preview
      debugPrint('[EventOrderList] Saving PDF to temp file...');
      final tempDir = await Directory.systemTemp.createTemp('invoice_');
      final safeOrderName = order.orderName
          .replaceAll(RegExp(r'[^\w\s]'), '')
          .replaceAll(' ', '_');
      final fileName = 'order_invoice_$safeOrderName.pdf';
      final file = File('${tempDir.path}/$fileName');
      await file.writeAsBytes(pdfBytes);
      debugPrint('[EventOrderList] PDF saved to: ${file.path}');

      // Close loading dialog
      closeDialog();

      if (!mounted || !context.mounted) {
        debugPrint('[EventOrderList] Widget not mounted, returning');
        return;
      }

      // Reset processing state before preview
      setState(() => _processingOrderId = null);

      // Navigate to FilePreviewPage for preview with share/print/QR options
      debugPrint('[EventOrderList] Opening PDF preview...');
      await FilePreviewPage.open(
        context,
        file: file,
        fileName: 'Order Invoice - ${order.orderName}',
        fileType: FilePreviewType.pdf,
        subtitle: DateFormat('dd MMM yyyy').format(order.eventDate),
        customerPhone: order.customerContact,
        onViewPaymentQr: () => showEventOrderPaymentQrSheet(
          context: context,
          order: order,
        ),
        printPageFormat: posFormat ? PdfPageFormat.roll80 : null,
        rebuildPdfForPrint: posFormat
            ? (format) => _pdfService.buildPosPdfBytes(
                order: order,
                shopDetails: shop,
                pageFormat: format,
              )
            : null,
      );
      debugPrint('[EventOrderList] PDF preview closed');
    } catch (e, stack) {
      debugPrint('[EventOrderList] ERROR generating invoice: $e');
      debugPrint('[EventOrderList] Stack trace: $stack');

      // Close loading dialog
      closeDialog();

      // Reset PDF service state on error
      _pdfService.resetGeneratingState();

      if (mounted && context.mounted) {
        GlassyToast.show(
          context,
          'Failed to generate invoice: ${e.toString()}',
        );
      }
    } finally {
      debugPrint('[EventOrderList] Finally block - resetting state');
      // Ensure dialog is closed in all cases
      closeDialog();
      if (mounted) {
        setState(() => _processingOrderId = null);
      }
    }
  }

  Future<void> _shareOrder(BuildContext context, EventOrder order) async {
    if (_processingOrderId != null) {
      debugPrint('[EventOrderList] Already processing, resetting state...');
      setState(() => _processingOrderId = null);
      _pdfService.resetGeneratingState();
    }

    setState(() => _processingOrderId = order.id);

    // Show loading indicator
    GlassyToast.show(context, 'Preparing to share...', kind: GlassyToastKind.primary);

    try {
      final shop = await ShopRepository().getShopDetailsForPrint();
      await _pdfService
          .shareOrderAsPdf(order: order, shopDetails: shop)
          .timeout(
            const Duration(seconds: 30),
            onTimeout: () => throw Exception('Share timed out'),
          );

      // Clear loading snackbar on success
      if (mounted) {
        GlassyToast.dismiss();
      }
    } catch (e) {
      debugPrint('[EventOrderList] Share error: $e');
      _pdfService.resetGeneratingState();
      if (mounted && context.mounted) {
        GlassyToast.dismiss();
        GlassyToast.show(
          context,
          'Failed to share: ${e.toString()}',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _processingOrderId = null);
      }
    }
  }

  Future<void> _printOrder(BuildContext context, EventOrder order) async {
    if (_processingOrderId != null) {
      debugPrint('[EventOrderList] Already processing, resetting state...');
      setState(() => _processingOrderId = null);
      _pdfService.resetGeneratingState();
    }

    setState(() => _processingOrderId = order.id);

    // Show loading indicator
    GlassyToast.show(context, 'Preparing to print...', kind: GlassyToastKind.primary);

    try {
      final shop = await ShopRepository().getShopDetailsForPrint();
      await _pdfService
          .printOrder(order: order, shopDetails: shop)
          .timeout(
            const Duration(seconds: 30),
            onTimeout: () => throw Exception('Print timed out'),
          );

      // Clear loading snackbar on success
      if (mounted) {
        GlassyToast.dismiss();
      }
    } catch (e) {
      debugPrint('[EventOrderList] Print error: $e');
      _pdfService.resetGeneratingState();
      if (mounted && context.mounted) {
        GlassyToast.dismiss();
        GlassyToast.show(
          context,
          'Failed to print: ${e.toString()}',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _processingOrderId = null);
      }
    }
  }

  void _confirmCancel(BuildContext context, EventOrder order) {
    final l10n = AppLocalizations.of(LanguageService.instance.currentLanguage);
    final reasonController = TextEditingController();
    final refundable = EventOrderCancelMath.refundableAdvance(
      advanceAmount: order.advanceAmount,
      refundedAdvanceAmount: order.refundedAdvanceAmount,
    );
    var refundAdvance = refundable > EventOrderCancelMath.epsilon;
    String? reasonError;

    showAppDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.card(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            l10n.cancelOrderTitle,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.bold,
              color: AppColors.primaryText(context),
            ),
          ),
          content: SingleChildScrollView(
            child: RepaintBoundary(child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '"${order.orderName}"',
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w600,
                    color: AppColors.secondaryText(context),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.cancelOrderReasonLabel,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    color: AppColors.secondaryText(context),
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: reasonController,
                  textCapitalization: TextCapitalization.sentences,
                  inputFormatters: AppTextCase.formatters(
                    TextCapitalization.sentences,
                  ),
                  maxLines: 3,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: l10n.cancelOrderReasonHint,
                    errorText: reasonError,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onChanged: (_) {
                    if (reasonError != null) {
                      setDialogState(() => reasonError = null);
                    }
                  },
                ),
                if (refundable > EventOrderCancelMath.epsilon) ...[
                  const SizedBox(height: 12),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: refundAdvance,
                    onChanged: (v) =>
                        setDialogState(() => refundAdvance = v ?? true),
                    title: Text(
                      '${l10n.returnAdvanceToCustomer} (${MoneyFormat.rupee(refundable)})',
                      style: const AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      l10n.returnAdvanceHelp,
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        color: AppColors.mutedText(context),
                      ),
                    ),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                ],
              ],
            )),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                l10n.cancel,
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  color: AppColors.mutedText(context),
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                final reason = reasonController.text.trim();
                if (!EventOrderCancelMath.isReasonValid(reason)) {
                  setDialogState(
                    () => reasonError = l10n.cancelOrderReasonRequired,
                  );
                  return;
                }
                Navigator.pop(ctx);
                // Pass domain id (local_N or Firestore server id). Cubit
                // resolves the Drift row — never int.tryParse(uuid) ?? 0.
                final ok = await context.read<EventOrderCubit>().cancelEventOrder(
                      orderId: order.id,
                      reason: reason,
                      refundAdvance: refundAdvance,
                    );
                if (!context.mounted) return;
                if (ok) {
                  GlassyToast.show(
                    context,
                    refundAdvance && refundable > EventOrderCancelMath.epsilon
                        ? l10n.orderCancelledWithRefund
                        : l10n.orderCancelled,
                  );
                } else {
                  GlassyToast.show(
                    context,
                    l10n.failedToCancelOrder,
                    isError: true,
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.orange,
                foregroundColor: AppTheme.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                l10n.cancelOrderConfirm,
                style: const AppTextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, EventOrder order) {
    showAppDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.card(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Delete Order?',
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontWeight: FontWeight.bold,
            color: AppColors.primaryText(context),
          ),
        ),
        content: Text(
          'Are you sure you want to delete "${order.orderName}"? This action cannot be undone.',
          style: AppTextStyle(fontFamily: 'Poppins', color: AppColors.secondaryText(context)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Cancel',
              style: AppTextStyle(fontFamily: 'Poppins', color: AppColors.mutedText(context)),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final cubit = context.read<EventOrderCubit>();
              final localId = await cubit.resolveLocalOrderId(order.id);
              if (localId == null) {
                if (context.mounted) {
                  GlassyToast.show(
                    context,
                    'Order not found',
                    isError: true,
                  );
                }
                return;
              }
              await cubit.deleteEventOrder(localId);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.red,
              foregroundColor: AppTheme.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Delete',
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Show report generation bottom sheet
  void _showReportBottomSheet(
    BuildContext context,
    List<EventOrder> allOrders,
  ) {
    final filteredOrders = _visibleOrders(allOrders);

    showAppBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.transparent,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const GlassSheetHandle(),
          // Header
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _primaryColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.summarize_rounded,
                    color: AppColors.actionBright(context),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Generate Order Report',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryText(context),
                        ),
                      ),
                      Text(
                        'Export as PDF',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          color: AppColors.mutedText(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          // Filter info banner
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _primaryColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _primaryColor.withValues(alpha: 0.2)),
            ),
            child: Row(
              children: [
                Icon(_getDateFilterIcon(), color: AppColors.actionBright(context), size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Filter: ${_getDateFilterLabel()}',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryText(context),
                        ),
                      ),
                      Text(
                        '${filteredOrders.length} orders will be included',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          color: AppColors.mutedText(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Summary info
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.scaffold(context),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildReportSummaryItem(
                  'Total Amount',
                  'Rs. ${_formatAmount(filteredOrders.fold(0.0, (total, o) => total + o.totalAmount))}',
                  AppTheme.green,
                ),
                Container(height: 30, width: 1, color: AppTheme.grey300),
                _buildReportSummaryItem(
                  'Advance',
                  'Rs. ${_formatAmount(filteredOrders.fold(0.0, (total, o) => total + o.advanceAmount))}',
                  AppTheme.blue,
                ),
                Container(height: 30, width: 1, color: AppTheme.grey300),
                _buildReportSummaryItem(
                  'Due',
                  'Rs. ${_formatAmount(filteredOrders.fold(0.0, (total, o) => total + o.remainingAmount))}',
                  AppTheme.orange,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Generate Button
          Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              bottom: MediaQuery.of(context).padding.bottom + 16,
            ),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: filteredOrders.isEmpty
                    ? null
                    : () {
                        Navigator.pop(ctx);
                        _generateReport(filteredOrders);
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryColor,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.picture_as_pdf, size: 20, color: AppTheme.white),
                    SizedBox(width: 8),
                    Text(
                      'Preview & Generate PDF',
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReportSummaryItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          label,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 10,
            color: AppColors.mutedText(context),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }

  IconData _getDateFilterIcon() {
    switch (_selectedDateFilter) {
      case DateFilter.all:
        return Icons.all_inclusive_rounded;
      case DateFilter.today:
        return Icons.today_rounded;
      case DateFilter.thisWeek:
        return Icons.view_week_rounded;
      case DateFilter.nextWeek:
        return Icons.next_week_rounded;
      case DateFilter.thisMonth:
        return Icons.calendar_month_rounded;
      case DateFilter.nextMonth:
        return Icons.event_rounded;
      case DateFilter.thisYear:
        return Icons.calendar_today_rounded;
      case DateFilter.passed:
        return Icons.history_rounded;
      case DateFilter.custom:
        return Icons.date_range_rounded;
    }
  }

  String _getDateFilterLabel() {
    switch (_selectedDateFilter) {
      case DateFilter.all:
        return 'All Orders';
      case DateFilter.today:
        return 'Today';
      case DateFilter.thisWeek:
        return 'This Week';
      case DateFilter.nextWeek:
        return 'Next Week';
      case DateFilter.thisMonth:
        return 'This Month';
      case DateFilter.nextMonth:
        return 'Next Month';
      case DateFilter.thisYear:
        return 'This Year';
      case DateFilter.passed:
        return 'Past Orders';
      case DateFilter.custom:
        if (_customStartDate != null) {
          final start = DateFormat('dd/MM').format(_customStartDate!);
          final end = DateFormat(
            'dd/MM',
          ).format(_customEndDate ?? _customStartDate!);
          return '$start - $end';
        }
        return 'Custom';
    }
  }

  Future<void> _generateReport(List<EventOrder> orders) async {
    try {
      // Show loading
      GlassyToast.show(context, 'Generating report...', kind: GlassyToastKind.primary);

      final filterDesc = _getDateFilterLabel();

      // Fetch shop details for the report header
      Shop? shopDetails;
      try {
        shopDetails = await ShopRepository().getShopDetailsForPrint();
      } catch (e) {
        debugPrint('[EventOrderList] Failed to get shop details: $e');
        shopDetails = Shop.empty;
      }

      // Generate PDF bytes with timeout
      final pdfBytes =
          await EventOrderReportPdfGenerator.generate(
            orders: orders,
            shopDetails: shopDetails,
            filterDescription: filterDesc,
          ).timeout(
            const Duration(seconds: 45),
            onTimeout: () {
              throw Exception(
                'Report generation timed out. Please try again with fewer orders.',
              );
            },
          );

      if (pdfBytes.isEmpty) {
        throw Exception('Report generation failed - empty result');
      }

      if (kIsWeb) {
        if (mounted) GlassyToast.dismiss();
        if (!mounted) return;
        await FilePreviewPage.open(
          context,
          isReport: true,
          bytes: pdfBytes,
          fileName: 'Order Report',
          fileType: FilePreviewType.pdf,
          subtitle: _getDateFilterLabel(),
          details: FilePreviewDetails(
            title: 'Report preview',
            documentNo: 'Order Report',
            dateLabel: _getDateFilterLabel(),
            itemsQty: '${orders.length} orders',
          ),
        );
        return;
      }

      // Save to file with timeout
      final file =
          await EventOrderReportPdfGenerator.saveToFile(
            pdfBytes,
          ).timeout(
            const Duration(seconds: 15),
            onTimeout: () {
              throw Exception('Failed to save report file');
            },
          );

      // Clear snackbar
      if (mounted) {
        GlassyToast.dismiss();
      }

      if (!mounted) return;

      // Navigate to preview
      await FilePreviewPage.open(
        context,
        isReport: true,
        file: file,
        fileName: 'Order Report',
        fileType: FilePreviewType.pdf,
        subtitle: _getDateFilterLabel(),
        details: FilePreviewDetails(
          title: 'Report preview',
          documentNo: 'Order Report',
          dateLabel: _getDateFilterLabel(),
          itemsQty: '${orders.length} orders',
        ),
      );
    } catch (e) {
      debugPrint('[EventOrderList] Report generation error: $e');
      if (mounted) {
        GlassyToast.dismiss();
        GlassyToast.show(context, GlassyToastStyle.userFacingMessage(e, fallback: 'Failed to generate report'), isError: true);
      }
    }
  }
}
