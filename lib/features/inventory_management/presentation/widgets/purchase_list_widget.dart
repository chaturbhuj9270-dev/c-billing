import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/features/inventory_management/domain/utils/purchase_totals_math.dart';
import '../../offline/entities/purchase_batch_entity.dart';
import 'purchase_card_widget.dart';
import 'purchase_filter_widget.dart';
import 'package:c_billing/common_widgets/desktop_stat_bar.dart';
import 'package:c_billing/common_widgets/glass_summary_card.dart';
import 'package:c_billing/core/services/overview_collapse_prefs.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';
import 'package:c_billing/core/ui/app_scroll_behavior.dart';

class _PurchaseDayGroup {
  final String label;
  final List<PurchaseBatchEntity> items;

  _PurchaseDayGroup({required this.label, required this.items});
}

// Main list widget for displaying purchase history Features: Shimmer loading, empty state, smooth scrolling, real-time updates
class PurchaseListWidget extends StatefulWidget {
  final List<PurchaseBatchEntity> purchases;
  final bool isLoading;
  final PurchaseDateFilter dateFilter;
  final String? supplierFilter;
  final DateTime? customStartDate;
  final DateTime? customEndDate;
  final Future<void> Function()? onRefresh;
  final Function(PurchaseBatchEntity)? onPurchaseTap;
  final Function(PurchaseBatchEntity)? onPurchaseLongPress;
  final String emptyTitle;
  final String emptySubtitle;

  /// A search is active, so an empty list does not mean there is no purchase.
  final bool isSearching;

  /// Invoice grand totals (incl. GST) keyed by batch local id.
  final Map<int, double> invoiceTotalsByBatchId;

  const PurchaseListWidget({
    super.key,
    required this.purchases,
    this.isLoading = false,
    this.dateFilter = PurchaseDateFilter.all,
    this.supplierFilter,
    this.customStartDate,
    this.customEndDate,
    this.onRefresh,
    this.onPurchaseTap,
    this.onPurchaseLongPress,
    this.emptyTitle = 'No Purchases Found',
    this.emptySubtitle = 'Your purchase history will appear here',
    this.isSearching = false,
    this.invoiceTotalsByBatchId = const {},
  });

  @override
  State<PurchaseListWidget> createState() => _PurchaseListWidgetState();
}

class _PurchaseListWidgetState extends State<PurchaseListWidget> {
  final ScrollController _scrollController = ScrollController();
  late AppLocalizations _localizations;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // Filter purchases based on date and supplier (same math as TOTAL VALUE).
  List<PurchaseBatchEntity> get _filteredPurchases {
    return PurchaseTotalsMath.filterByPeriod(
      widget.purchases,
      purchaseDateOf: (p) => p.purchaseDate,
      period: purchaseDateFilterToPeriod(widget.dateFilter),
      customStart: widget.customStartDate,
      customEnd: widget.customEndDate,
      extraKeep: (p) {
        if (widget.supplierFilter == null || widget.supplierFilter!.isEmpty) {
          return true;
        }
        return p.supplierId == widget.supplierFilter;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    _localizations = AppLocalizations.of(
      LanguageService.instance.currentLanguage,
    );
    if (widget.isLoading) {
      return _buildShimmerList();
    }

    final filteredList = _filteredPurchases;

    if (filteredList.isEmpty) {
      return RefreshIndicator(
        color: AppColors.accent(context),
        onRefresh: () async {
          await widget.onRefresh?.call();
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: AppScrollPhysics.alwaysScrollable(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: _buildEmptyState(),
              ),
            );
          },
        ),
      );
    }

    // One list row per card. A whole day in one row built every card of that
    // day in a single frame and froze the scroll.
    final rows = <Object>[
      for (final group in _groupByDate(filteredList)) ...[
        group,
        ...group.items,
      ],
    ];

    return RefreshIndicator(
      onRefresh: () async {
        await widget.onRefresh?.call();
      },
      color: AppColors.accent(context),
      child: ListView.builder(
        controller: _scrollController,
        physics: AppScrollPhysics.alwaysScrollable(),
        padding: const EdgeInsets.only(bottom: 100), // Space for FAB
        itemCount: rows.length,
        itemBuilder: (context, index) {
          final row = rows[index];
          if (row is _PurchaseDayGroup) return _dateHeader(context, row);
          final purchase = row as PurchaseBatchEntity;
          return PurchaseCardWidget(
            key: ValueKey(purchase.id),
            purchase: purchase,
            invoiceTotalAmount: widget.invoiceTotalsByBatchId[purchase.id],
            onTap: widget.onPurchaseTap != null
                ? () => widget.onPurchaseTap!(purchase)
                : null,
            onLongPress: widget.onPurchaseLongPress != null
                ? () => widget.onPurchaseLongPress!(purchase)
                : null,
            showSyncStatus: true,
          );
        },
      ),
    );
  }

  List<_PurchaseDayGroup> _groupByDate(List<PurchaseBatchEntity> list) {
    final sorted = [...list]
      ..sort((a, b) => b.purchaseDate.compareTo(a.purchaseDate));
    final Map<String, _PurchaseDayGroup> map = {};
    final dateFormat = DateFormat('dd MMM yyyy');

    for (final p in sorted) {
      final key =
          '${p.purchaseDate.year}-${p.purchaseDate.month}-${p.purchaseDate.day}';
      final group = map.putIfAbsent(
        key,
        () => _PurchaseDayGroup(
          label: dateFormat.format(p.purchaseDate),
          items: [],
        ),
      );
      group.items.add(p);
    }
    return map.values.toList();
  }

  double _displayTotal(PurchaseBatchEntity purchase) {
    return PurchaseTotalsMath.displayLineTotal(
      quantityPurchased: purchase.quantityPurchased,
      purchasePrice: purchase.purchasePrice,
      invoiceTotalAmount: widget.invoiceTotalsByBatchId[purchase.id],
    );
  }

  Widget _dateHeader(BuildContext context, _PurchaseDayGroup group) {
    final total = PurchaseTotalsMath.sumDisplayLineTotals(
      group.items.map(_displayTotal),
    );
    final countLabel = group.items.length == 1
        ? '1 purchase'
        : '${group.items.length} purchases';
    final amount = total
        .toStringAsFixed(0)
        .replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');

    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 10, 2, 8),
      child: Row(
        children: [
          Text(
            group.label,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w800,
              fontSize: 13,
              color: AppColors.primaryText(context),
            ),
          ),
          const Spacer(),
          Text(
            '$countLabel · ₹$amount',
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w500,
              fontSize: 12,
              color: AppColors.mutedText(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShimmerList() {
    return ListView.builder(
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 6,
      padding: const EdgeInsets.only(bottom: 100),
      itemBuilder: (context, index) {
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.0, end: 1.0),
          duration: Duration(milliseconds: 300 + (index * 100)),
          builder: (context, value, child) {
            return Opacity(
              opacity: value,
              child: Transform.translate(
                offset: Offset(0, 20 * (1 - value)),
                child: child,
              ),
            );
          },
          child: const PurchaseCardShimmer(),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    final isFiltered =
        widget.isSearching ||
        widget.dateFilter != PurchaseDateFilter.all ||
        widget.supplierFilter != null;

    return Center(
      child: SingleChildScrollView(
        physics: AppScrollPhysics.alwaysScrollable(),
        child: RepaintBoundary(child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Animated icon container
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: Duration(milliseconds: 600),
                builder: (context, value, child) {
                  return Transform.scale(
                    scale: value,
                    child: Opacity(opacity: value, child: child),
                  );
                },
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft(context, 0.08),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isFiltered
                        ? Icons.filter_alt_off_rounded
                        : Icons.shopping_cart_outlined,
                    size: 56,
                    color: AppColors.accentSoft(context, 0.5),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Title
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: const Duration(milliseconds: 600),
                builder: (context, value, child) {
                  return Opacity(
                    opacity: value,
                    child: Transform.translate(
                      offset: Offset(0, 20 * (1 - value)),
                      child: child,
                    ),
                  );
                },
                child: Text(
                  isFiltered
                      ? _localizations.noMatchingPurchases
                      : widget.emptyTitle,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w700,
                    fontSize: 20,
                    color: AppColors.accent(context),
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 12),

              // Subtitle
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: const Duration(milliseconds: 800),
                builder: (context, value, child) {
                  return Opacity(opacity: value, child: child);
                },
                child: Text(
                  isFiltered
                      ? _localizations.tryAdjustingFilters
                      : widget.emptySubtitle,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w400,
                    fontSize: 14,
                    color: AppColors.mutedText(context),
                  ),
                  textAlign: TextAlign.center,
                ),
              ),

              // Add button hint (only when not filtered)
              if (!isFiltered) ...[
                const SizedBox(height: 32),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.0, end: 1.0),
                  duration: Duration(milliseconds: 1000),
                  builder: (context, value, child) {
                    return Opacity(opacity: value, child: child);
                  },
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.accentSoft(context, 0.06),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.accentSoft(context, 0.2),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.add_circle_outline_rounded,
                          size: 20,
                          color: AppColors.accentSoft(context, 0.7),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                          _localizations.tapToAddFirstPurchase,
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w500,
                            fontSize: 13,
                            color: AppColors.actionBright(context).withValues(alpha: 0.8),
                          ),
                        ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        )),
      ),
    );
  }
}

// Summary stats widget for purchase header
class PurchaseSummaryWidget extends StatelessWidget {
  final List<PurchaseBatchEntity> purchases;
  final PurchaseDateFilter dateFilter;
  final String? supplierFilter;
  final DateTime? customStartDate;
  final DateTime? customEndDate;
  final Map<int, double> invoiceTotalsByBatchId;

  const PurchaseSummaryWidget({
    super.key,
    required this.purchases,
    this.dateFilter = PurchaseDateFilter.all,
    this.supplierFilter,
    this.customStartDate,
    this.customEndDate,
    this.invoiceTotalsByBatchId = const {},
  });

  List<PurchaseBatchEntity> get _filteredPurchases {
    return PurchaseTotalsMath.filterByPeriod(
      purchases,
      purchaseDateOf: (p) => p.purchaseDate,
      period: purchaseDateFilterToPeriod(dateFilter),
      customStart: customStartDate,
      customEnd: customEndDate,
      extraKeep: (p) {
        if (supplierFilter == null || supplierFilter!.isEmpty) return true;
        return p.supplierId == supplierFilter;
      },
    );
  }

  /// Weight or volume, which cannot be added to a number of pieces.
  static bool isWeightUnit(String unit) {
    final u = unit.toLowerCase().trim();
    return u == 'kg' ||
        u == 'g' ||
        u == 'gm' ||
        u.contains('kilogram') ||
        u.contains('gram') ||
        u == 'ltr' ||
        u == 'l' ||
        u == 'ml' ||
        u.contains('liter') ||
        u.contains('litre');
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(
      LanguageService.instance.currentLanguage,
    );
    final filtered = _filteredPurchases;
    final totalAmount = PurchaseTotalsMath.sumDisplayLineTotals(
      filtered.map(
        (p) => PurchaseTotalsMath.displayLineTotal(
          quantityPurchased: p.quantityPurchased,
          purchasePrice: p.purchasePrice,
          invoiceTotalAmount: invoiceTotalsByBatchId[p.id],
        ),
      ),
    );

    double weightQty = 0;
    double itemQty = 0;
    for (final p in filtered) {
      if (isWeightUnit(p.unit)) {
        weightQty += p.quantityPurchased;
      } else {
        itemQty += p.quantityPurchased;
      }
    }

    if (DesktopCanvas.isDesktopPlatform) {
      return DesktopStatBar(
        stats: [
          DesktopStat(
            value: '${filtered.length}',
            label: localizations.purchases,
          ),
          DesktopStat(
            value: weightQty == 0
                ? '0'
                : (weightQty == weightQty.roundToDouble()
                      ? weightQty.toInt().toString()
                      : weightQty.toStringAsFixed(1)),
            label: 'Kg',
          ),
          DesktopStat(
            value: itemQty == 0
                ? '0'
                : (itemQty == itemQty.roundToDouble()
                      ? itemQty.toInt().toString()
                      : itemQty.toStringAsFixed(1)),
            label: 'Items',
          ),
          DesktopStat(
            value: '₹${_compactAmount(totalAmount)}',
            label: localizations.totalValue,
          ),
        ],
      );
    }

    return GlassSummaryCard(
      preferenceKey: OverviewCollapsePrefs.pagePurchase,
      title: localizations.totalValue,
      amount: '₹${_compactAmount(totalAmount)}',
      stats: [
        GlassSummaryStat(
          value: '${filtered.length}',
          label: localizations.purchases,
        ),
        GlassSummaryStat(
          value: weightQty == 0
              ? '0'
              : (weightQty == weightQty.roundToDouble()
                    ? weightQty.toInt().toString()
                    : weightQty.toStringAsFixed(1)),
          label: 'Kg',
        ),
        GlassSummaryStat(
          value: itemQty == 0
              ? '0'
              : (itemQty == itemQty.roundToDouble()
                    ? itemQty.toInt().toString()
                    : itemQty.toStringAsFixed(1)),
          label: 'Items',
        ),
      ],
    );
  }

  String _compactAmount(double amount) {
    return amount
        .toStringAsFixed(0)
        .replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
          (match) => '${match[1]},',
        );
  }
}
