import 'package:flutter/material.dart';
import 'package:c_billing/common_widgets/app_data_table.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';
import 'package:c_billing/core/utils/qty.dart';
import 'package:c_billing/features/product/offline/entities/product_entity.dart';
import 'package:c_billing/core/utils/money_format.dart';
import 'product_filter_widget.dart';
import 'package:c_billing/core/theme/app_depth.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/sync_status_icon.dart';
import 'package:c_billing/core/ui/app_scroll_behavior.dart';

// Enhanced list widget for displaying products Features: Shimmer loading, Enhanced cards, Stock badges, Sync icons, Empty states
class ProductListWidget extends StatelessWidget {
  final List<ProductEntity> products;
  final bool isLoading;
  final String searchQuery;
  final ProductSortField sortField;
  final bool sortAscending;
  final String? selectedCategory;
  final Future<void> Function() onRefresh;
  final void Function(ProductEntity) onProductTap;
  final void Function(ProductEntity)? onProductLongPress;

  /// Search and filters of the table on wide desktop windows.
  final ValueChanged<String>? onSearchChanged;
  final String searchHint;
  final Widget? tableFilters;

  // Labels
  final String emptyTitle;
  final String emptySubtitle;
  final String noResultsTitle;
  final String noResultsSubtitle;

  const ProductListWidget({
    super.key,
    required this.products,
    required this.isLoading,
    required this.searchQuery,
    required this.sortField,
    required this.sortAscending,
    this.selectedCategory,
    required this.onRefresh,
    required this.onProductTap,
    this.onProductLongPress,
    this.onSearchChanged,
    this.searchHint = '',
    this.tableFilters,
    this.emptyTitle = 'No products yet',
    this.emptySubtitle = 'Add your first product to get started',
    this.noResultsTitle = 'No results found',
    this.noResultsSubtitle = 'Try a different search term',
  });

  List<ProductEntity> get _filteredAndSortedProducts {
    var filtered = products.where((p) => p.isActive).toList();

    // Apply category filter
    if (selectedCategory != null && selectedCategory!.isNotEmpty) {
      filtered = filtered
          .where(
            (p) => p.category.toLowerCase() == selectedCategory!.toLowerCase(),
          )
          .toList();
    }

    // Apply search filter
    if (searchQuery.isNotEmpty) {
      final query = searchQuery.toLowerCase();
      filtered = filtered.where((p) {
        final name = p.name.toLowerCase();
        final company = p.companyName.toLowerCase();
        final category = p.category.toLowerCase();
        final barcode = (p.barcode ?? '').toLowerCase();
        final productCode = p.indexNo.toString();
        return name.contains(query) ||
            company.contains(query) ||
            category.contains(query) ||
            barcode.contains(query) ||
            productCode.contains(query);
      }).toList();
    }

    // Apply sort
    filtered.sort((a, b) {
      int result;
      switch (sortField) {
        case ProductSortField.name:
          result = a.name.toLowerCase().compareTo(b.name.toLowerCase());
          break;
        case ProductSortField.stock:
          result = a.currentStock.compareTo(b.currentStock);
          break;
        case ProductSortField.price:
          result = a.salesPrice.compareTo(b.salesPrice);
          break;
        case ProductSortField.category:
          result = a.category.toLowerCase().compareTo(b.category.toLowerCase());
          break;
        case ProductSortField.createdDate:
          result = a.createdAt.compareTo(b.createdAt);
          break;
      }
      if (result != 0) return sortAscending ? result : -result;
      // Stable tie-break by name so the order never jumps around
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    if (DesktopCanvas.wide(context)) return _buildTable(context);

    // Show shimmer while loading
    if (isLoading && products.isEmpty) {
      return _buildShimmerList();
    }

    // Empty state - no products at all
    if (products.isEmpty) {
      return RefreshIndicator(
        color: AppColors.accent(context),
        onRefresh: onRefresh,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: AppScrollPhysics.alwaysScrollable(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: _buildEmptyState(
                  context: context,
                  icon: Icons.inventory_2_outlined,
                  title: emptyTitle,
                  subtitle: emptySubtitle,
                ),
              ),
            );
          },
        ),
      );
    }

    final filtered = _filteredAndSortedProducts;

    // Empty state - no search results
    if (filtered.isEmpty) {
      return RefreshIndicator(
        color: AppColors.accent(context),
        onRefresh: onRefresh,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: AppScrollPhysics.alwaysScrollable(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: _buildEmptyState(
                  context: context,
                  icon: Icons.search_off_rounded,
                  title: noResultsTitle,
                  subtitle: noResultsSubtitle,
                ),
              ),
            );
          },
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.accent(context),
      onRefresh: onRefresh,
      child: ListView.builder(
        physics: AppScrollPhysics.alwaysScrollable(),
        padding: const EdgeInsets.only(top: 8, bottom: 100),
        itemCount: filtered.length,
        itemBuilder: (context, index) {
          return RepaintBoundary(
            child: _ProductCard(
              product: filtered[index],
              onTap: () => onProductTap(filtered[index]),
              onLongPress: onProductLongPress != null
                  ? () => onProductLongPress!(filtered[index])
                  : null,
            ),
          );
        },
      ),
    );
  }

  Widget _buildTable(BuildContext context) {
    final l = AppLocalizations.of(LanguageService.instance.currentLanguage);
    bool isOut(ProductEntity p) => p.currentStock <= 0;
    bool isLow(ProductEntity p) => p.currentStock <= (p.minStockLevel ?? 5);

    return AppDataTable<ProductEntity>(
      id: 'product',
      rows: _filteredAndSortedProducts,
      rowId: (p) => p.id,
      localizations: l,
      sortedBy: switch (sortField) {
        ProductSortField.name => 'name',
        ProductSortField.stock => 'stock',
        ProductSortField.price => 'sale',
        ProductSortField.category => 'category',
        ProductSortField.createdDate => 'added',
      },
      sortedAscending: sortAscending,
      isLoading: isLoading && products.isEmpty,
      emptyState: products.isEmpty
          ? AppTableEmpty(
              icon: Icons.inventory_2_outlined,
              title: emptyTitle,
              subtitle: emptySubtitle,
            )
          : AppTableEmpty(
              icon: Icons.search_off_rounded,
              title: noResultsTitle,
              subtitle: noResultsSubtitle,
            ),
      filterKey: (searchQuery, selectedCategory),
      searchQuery: searchQuery,
      searchHint: searchHint,
      onSearchChanged: onSearchChanged,
      filters: tableFilters,
      onRefresh: onRefresh,
      onRowTap: onProductTap,
      onRowMenu: onProductLongPress,
      columns: [
        AppTableColumn(
          id: 'code',
          label: l.stockCodeLabel,
          width: 76,
          sortKey: (p) => p.indexNo,
          cell: (context, p, _) => TableCells.text(
            context,
            '#${p.indexNo}',
            color: AppColors.secondaryText(context),
          ),
        ),
        AppTableColumn(
          id: 'name',
          label: l.product,
          width: 180,
          flex: 6,
          canHide: false,
          sortKey: (p) => p.name.toLowerCase(),
          cell: (context, p, look) =>
              TableCells.title(context, p.name, look: look),
        ),
        AppTableColumn(
          id: 'company',
          label: l.company,
          width: 120,
          flex: 4,
          sortKey: (p) => p.companyName.toLowerCase(),
          cell: (context, p, _) => TableCells.text(context, p.companyName),
        ),
        AppTableColumn(
          id: 'category',
          label: l.category,
          width: 112,
          flex: 3,
          sortKey: (p) => p.category.toLowerCase(),
          cell: (context, p, _) => TableCells.text(context, p.category),
        ),
        AppTableColumn(
          id: 'barcode',
          label: l.barcode,
          width: 140,
          hiddenAtFirst: true,
          sortKey: (p) => p.barcode ?? '',
          cell: (context, p, _) => TableCells.text(context, p.barcode),
        ),
        AppTableColumn(
          id: 'added',
          label: l.tableAddedOn,
          width: 112,
          hiddenAtFirst: true,
          descendingFirst: true,
          sortKey: (p) => p.createdAt,
          cell: (context, p, look) =>
              TableCells.date(context, p.createdAt, look: look),
        ),
        AppTableColumn(
          id: 'stock',
          label: l.stock,
          width: 104,
          isNumber: true,
          // What runs out is looked for first.
          descendingFirst: false,
          sortKey: (p) => p.currentStock,
          cell: (context, p, _) => Text(
            '${Qty.formatDisplay(p.currentStock)} ${p.unit ?? ''}'.trim(),
            style: TableCells.style(context, weight: FontWeight.w700),
          ),
        ),
        AppTableColumn(
          id: 'status',
          label: l.tableStatus,
          width: 118,
          gapBefore: 8,
          sortKey: (p) => isOut(p)
              ? 0
              : isLow(p)
              ? 1
              : 2,
          cell: (context, p, _) => isOut(p)
              ? TableCells.chip(context, l.outOfStock, AppTheme.toneRose)
              : isLow(p)
              ? TableCells.chip(context, l.lowStock, AppTheme.toneAmber)
              : TableCells.chip(context, l.inStock, AppTheme.teal400),
        ),
        AppTableColumn(
          id: 'purchase',
          label: l.purchasePrice,
          width: 128,
          isNumber: true,
          sortKey: (p) => p.purchasePrice,
          cell: (context, p, _) => TableCells.money(context, p.purchasePrice),
        ),
        AppTableColumn(
          id: 'sale',
          label: l.salesPrice,
          width: 118,
          isNumber: true,
          sortKey: (p) => p.salesPrice,
          cell: (context, p, _) =>
              TableCells.money(context, p.salesPrice, bold: true),
        ),
        TableCells.syncColumn(l, (p) => p.syncStatus == SyncStatus.synced),
      ],
    );
  }

  Widget _buildShimmerList() {
    return ListView.builder(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 8),
      itemCount: 6,
      itemBuilder: (context, index) {
        return const _ShimmerCard();
      },
    );
  }

  Widget _buildEmptyState({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: AppColors.accentSoft(context, 0.1),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(
                icon,
                size: 48,
                color: AppColors.accentSoft(context, 0.4),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              title,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                fontSize: 18,
                color: AppColors.secondaryText(context),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w400,
                fontSize: 14,
                color: AppColors.mutedText(context),
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

// Enhanced product card widget
class _ProductCard extends StatelessWidget {
  final ProductEntity product;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _ProductCard({
    required this.product,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final isSynced = product.syncStatus == SyncStatus.synced;
    final isLowStock = product.currentStock <= (product.minStockLevel ?? 5);
    final isOutOfStock = product.currentStock <= 0;

    final accentColors = [
      AppColors.action(context),
      AppColors.primaryDark(context),
      AppColors.primaryLight(context),
      AppColors.headerEnd(context),
    ];
    final accentColor = accentColors[product.name.hashCode.abs() % 4];
    final initials = product.name.isNotEmpty
        ? product.name[0].toUpperCase()
        : 'P';

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        margin: EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: AppColors.card(context),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: AppTheme.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
            BoxShadow(
              color: accentColor.withValues(alpha: 0.08),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Row: Avatar + Info + Stock/Arrow
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Avatar with gradient and low stock indicator
                  Stack(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: isOutOfStock
                                ? [AppTheme.error, AppTheme.toneRose]
                                : isLowStock
                                ? [AppTheme.orange400, AppTheme.orange300]
                                : [
                                    accentColor,
                                    accentColor.withValues(alpha: 0.7),
                                  ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: isOutOfStock
                                  ? AppTheme.red.withValues(alpha: 0.3)
                                  : isLowStock
                                  ? AppTheme.orange.withValues(alpha: 0.3)
                                  : accentColor.withValues(alpha: 0.3),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Center(
                          child:
                              product.imageUrl != null &&
                                  product.imageUrl!.isNotEmpty
                              ? ClipOval(
                                  child: Image.network(
                                    product.imageUrl!,
                                    width: 52,
                                    height: 52,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Text(
                                      initials,
                                      style: AppTextStyle(
                                        color: AppTheme.white,
                                        fontSize: 20,
                                        fontWeight: FontWeight.w700,
                                        fontFamily: 'Poppins',
                                      ),
                                    ),
                                  ),
                                )
                              : Text(
                                  initials,
                                  style: const AppTextStyle(
                                    color: AppTheme.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                    fontFamily: 'Poppins',
                                  ),
                                ),
                        ),
                      ),
                      // Low stock indicator dot
                      if (isOutOfStock || isLowStock)
                        Positioned(
                          top: 0,
                          right: 0,
                          child: Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              color: isOutOfStock
                                  ? AppTheme.red
                                  : AppTheme.orange,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppTheme.white,
                                width: 2,
                              ),
                            ),
                            child: Center(
                              child: Icon(
                                isOutOfStock
                                    ? Icons.close_rounded
                                    : Icons.warning_rounded,
                                size: 8,
                                color: AppTheme.white,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  // Name + Company + Category
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            // Product Code Badge
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              margin: const EdgeInsets.only(right: 8),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    accentColor,
                                    accentColor.withValues(alpha: 0.8),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(6),
                                boxShadow: [
                                  BoxShadow(
                                    color: accentColor.withValues(alpha: 0.2),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Text(
                                '#${product.indexNo}',
                                style: const AppTextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.white,
                                  fontFamily: 'Poppins',
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                product.name,
                                style: AppTextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.accent(context),
                                  fontFamily: 'Poppins',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            SyncStatusIcon(isSynced: isSynced),
                          ],
                        ),
                        const SizedBox(height: 4),
                        // Company name
                        if (product.companyName.isNotEmpty) ...[
                          Row(
                            children: [
                              Icon(
                                Icons.business_rounded,
                                size: 13,
                                color: AppColors.mutedText(context),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  product.companyName,
                                  style: AppTextStyle(
                                    fontSize: 13,
                                    color: AppColors.secondaryText(context),
                                    fontFamily: 'Poppins',
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                        // Category tag
                        if (product.category.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.action(
                                context,
                              ).withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              product.category,
                              style: AppTextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: AppColors.accent(context),
                                fontFamily: 'Poppins',
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Stock badge
                  _buildStockBadge(isOutOfStock, isLowStock),
                ],
              ),
              // Price row
              const SizedBox(height: 10),
              Container(
                padding: EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.scaffold(context),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Purchase price
                    _buildPriceItem(
                      context: context,
                      icon: Icons.shopping_cart_outlined,
                      label: 'Purchase',
                      value: MoneyFormat.rupee(product.purchasePrice),
                      color: AppColors.secondaryText(context),
                    ),
                    Container(
                      width: 1,
                      height: 28,
                      color: AppColors.border(context),
                    ),
                    // Sales price
                    _buildPriceItem(
                      context: context,
                      icon: Icons.sell_outlined,
                      label: 'Sale',
                      value: MoneyFormat.rupee(product.salesPrice),
                      color: AppColors.isDark(context)
                          ? AppTheme.white
                          : AppTheme.green700,
                    ),
                    Container(
                      width: 1,
                      height: 28,
                      color: AppColors.border(context),
                    ),
                    // Stock
                    _buildPriceItem(
                      context: context,
                      icon: Icons.inventory_rounded,
                      label: 'Stock',
                      value: '${product.currentStock}',
                      color: isOutOfStock
                          ? (AppColors.isDark(context)
                                ? AppTheme.white70
                                : AppTheme.red700)
                          : isLowStock
                          ? (AppColors.isDark(context)
                                ? AppTheme.white60
                                : AppTheme.orange700)
                          : AppColors.accent(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStockBadge(bool isOutOfStock, bool isLowStock) {
    if (isOutOfStock) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppTheme.red50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.red100, width: 1),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.warning_rounded, size: 16, color: AppTheme.red700),
            const SizedBox(height: 2),
            Text(
              'Out',
              style: AppTextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: AppTheme.red700,
                fontFamily: 'Poppins',
              ),
            ),
          ],
        ),
      );
    } else if (isLowStock) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppTheme.orange50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.orange100, width: 1),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${product.currentStock}',
              style: AppTextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppTheme.orange700,
                fontFamily: 'Poppins',
              ),
            ),
            Text(
              'low',
              style: AppTextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w500,
                color: AppTheme.orange400,
                fontFamily: 'Poppins',
              ),
            ),
          ],
        ),
      );
    } else {
      return Icon(
        Icons.chevron_right_rounded,
        size: 24,
        color: AppTheme.grey400,
      );
    }
  }

  Widget _buildPriceItem({
    required BuildContext context,
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: AppColors.mutedText(context)),
            const SizedBox(width: 4),
            Text(
              label,
              style: AppTextStyle(
                fontSize: 10,
                color: AppColors.mutedText(context),
                fontFamily: 'Poppins',
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: color,
            fontFamily: 'Poppins',
          ),
        ),
      ],
    );
  }
}

// Shimmer loading card for product list
class _ShimmerCard extends StatefulWidget {
  const _ShimmerCard();

  @override
  State<_ShimmerCard> createState() => _ShimmerCardState();
}

class _ShimmerCardState extends State<_ShimmerCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat();

    _animation = Tween<double>(
      begin: -1.0,
      end: 2.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Container(
          margin: EdgeInsets.only(bottom: 12),
          padding: EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.card(context),
            borderRadius: BorderRadius.circular(16),
            boxShadow: AppDepth.card(context),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _buildShimmerCircle(52),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildShimmerBox(height: 16, width: double.infinity),
                        const SizedBox(height: 8),
                        _buildShimmerBox(height: 12, width: 120),
                        const SizedBox(height: 6),
                        _buildShimmerBox(height: 14, width: 60),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildShimmerBox(height: 44, width: 44),
                ],
              ),
              SizedBox(height: 10),
              _buildShimmerBox(height: 50, width: double.infinity),
            ],
          ),
        );
      },
    );
  }

  Widget _buildShimmerBox({required double height, required double width}) {
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        gradient: LinearGradient(
          begin: Alignment(_animation.value - 1, 0),
          end: Alignment(_animation.value, 0),
          colors: [
            AppColors.border(context),
            AppColors.chipFill(context),
            AppColors.border(context),
          ],
        ),
      ),
    );
  }

  Widget _buildShimmerCircle(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment(_animation.value - 1, 0),
          end: Alignment(_animation.value, 0),
          colors: [
            AppColors.border(context),
            AppColors.chipFill(context),
            AppColors.border(context),
          ],
        ),
      ),
    );
  }
}
