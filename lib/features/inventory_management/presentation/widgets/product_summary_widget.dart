import 'package:flutter/material.dart';
import '../../../product/offline/entities/product_entity.dart';
import 'package:c_billing/common_widgets/collapsible_overview_card.dart';
import 'package:c_billing/common_widgets/desktop_stat_bar.dart';
import 'package:c_billing/core/services/overview_collapse_prefs.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';

// Summary widget for product statistics Displays: Total products, Total stock, Out of stock, Sync status
class ProductSummaryWidget extends StatelessWidget {
  final List<ProductEntity> products;
  final String searchQuery;

  const ProductSummaryWidget({
    super.key,
    required this.products,
    this.searchQuery = '',
  });

  List<ProductEntity> get _filteredProducts {
    if (searchQuery.isEmpty) return products;

    final query = searchQuery.toLowerCase();
    return products.where((p) {
      final name = p.name.toLowerCase();
      final company = p.companyName.toLowerCase();
      final category = p.category.toLowerCase();
      return name.contains(query) ||
          company.contains(query) ||
          category.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredProducts;
    final totalStock = filtered.fold<double>(
      0.0,
      (total, p) => total + p.currentStock,
    );
    final outOfStock = filtered.where((p) => p.currentStock == 0).length;
    final unsyncedCount = filtered
        .where((p) => p.syncStatus != SyncStatus.synced)
        .length;

    if (DesktopCanvas.isDesktopPlatform) {
      return DesktopStatBar(
        stats: [
          DesktopStat(value: '${filtered.length}', label: 'Products'),
          DesktopStat(value: '$totalStock', label: 'Total Stock'),
          DesktopStat(value: '$outOfStock', label: 'Out of Stock'),
          DesktopStat(
            value: unsyncedCount > 0 ? '$unsyncedCount' : '✓',
            label: 'Cloud',
          ),
        ],
      );
    }

    final header = AppColors.headerGradient(context);
    return CollapsibleOverviewCard(
      preferenceKey: OverviewCollapsePrefs.pageProducts,
      collapsedTitle: 'Products',
      collapsedValue: '${filtered.length}',
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [header.first, header.last],
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: AppTheme.black.withValues(
                alpha: AppColors.isDark(context) ? 0.45 : 0.3,
              ),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            _buildStatItem(
              icon: Icons.inventory_2_rounded,
              label: 'Products',
              value: '${filtered.length}',
            ),
            _buildDivider(),
            _buildStatItem(
              icon: Icons.widgets_rounded,
              label: 'Total Stock',
              value: '$totalStock',
            ),
            _buildDivider(),
            _buildStatItem(
              icon: Icons.warning_amber_rounded,
              label: 'Out of Stock',
              value: '$outOfStock',
              valueColor: outOfStock > 0 ? AppTheme.toneRose : null,
            ),
            _buildDivider(),
            Expanded(
              child: _buildStatItem(
                icon: unsyncedCount > 0
                    ? Icons.cloud_upload_rounded
                    : Icons.cloud_done_rounded,
                label: 'Cloud',
                value: unsyncedCount > 0 ? '$unsyncedCount' : '✓',
                valueColor: unsyncedCount > 0 ? AppTheme.toneAmber : null,
                isExpanded: true,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String label,
    required String value,
    Color? valueColor,
    bool isExpanded = false,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppTheme.white, size: 18),
          const SizedBox(height: 6),
          Text(
            value,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: valueColor ?? AppTheme.white,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w400,
              fontSize: 10,
              color: AppTheme.white.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Container(
      width: 1,
      height: 40,
      color: AppTheme.white.withValues(alpha: 0.2),
    );
  }
}
