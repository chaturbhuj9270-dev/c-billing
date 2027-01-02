import 'package:flutter/material.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/common_widgets/app_data_table.dart';
import 'package:c_billing/common_widgets/master_data_form.dart';
import 'company_filter_widget.dart';
import 'package:c_billing/core/theme/app_depth.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/sync_status_icon.dart';
import 'package:c_billing/core/ui/app_scroll_behavior.dart';

// Enhanced list widget for displaying companies Features: Shimmer loading, Enhanced cards with sync icons, Empty states
class CompanyListWidget extends StatelessWidget {
  final List<Map<String, dynamic>> companies;
  final bool isLoading;
  final String searchQuery;
  final CompanySortField sortField;
  final bool sortAscending;
  final Future<void> Function() onRefresh;
  final void Function(Map<String, dynamic>) onCompanyTap;
  final void Function(Map<String, dynamic>)? onCompanyLongPress;
  
  /// Search of the table on wide desktop windows.
  final ValueChanged<String>? onSearchChanged;
  final String searchHint;

  // Labels
  final String emptyTitle;
  final String emptySubtitle;
  final String noResultsTitle;
  final String noResultsSubtitle;

  const CompanyListWidget({
    super.key,
    required this.companies,
    required this.isLoading,
    required this.searchQuery,
    required this.sortField,
    required this.sortAscending,
    required this.onRefresh,
    required this.onCompanyTap,
    this.onCompanyLongPress,
    this.onSearchChanged,
    this.searchHint = '',
    this.emptyTitle = 'No companies yet',
    this.emptySubtitle = 'Add your first company to get started',
    this.noResultsTitle = 'No results found',
    this.noResultsSubtitle = 'Try a different search term',
  });

  List<Map<String, dynamic>> get _filteredAndSortedCompanies {
    var filtered = companies.toList();

    // Apply search filter
    if (searchQuery.isNotEmpty) {
      final query = searchQuery.toLowerCase();
      filtered = filtered.where((c) {
        final name = (c['companyName'] ?? '').toString().toLowerCase();
        final contact = (c['contact'] ?? '').toString().toLowerCase();
        final companyCode = (c['companyCode'] ?? '').toString().toLowerCase();
        final address = (c['address'] ?? '').toString().toLowerCase();
        final email = (c['email'] ?? '').toString().toLowerCase();
        final contactPerson = (c['contactPerson'] ?? '')
            .toString()
            .toLowerCase();
        return name.contains(query) ||
            contact.contains(query) ||
            companyCode.contains(query) ||
            address.contains(query) ||
            email.contains(query) ||
            contactPerson.contains(query);
      }).toList();
    }

    // Apply sort
    filtered.sort((a, b) {
      int result;
      switch (sortField) {
        case CompanySortField.name:
          final aName = (a['companyName'] ?? '').toString().toLowerCase();
          final bName = (b['companyName'] ?? '').toString().toLowerCase();
          result = aName.compareTo(bName);
          break;
        case CompanySortField.createdDate:
          final aDate = a['createdAt'] as DateTime? ?? DateTime(2000);
          final bDate = b['createdAt'] as DateTime? ?? DateTime(2000);
          result = aDate.compareTo(bDate);
          break;
        case CompanySortField.companyCode:
          final aCode = (a['companyCode'] ?? '').toString();
          final bCode = (b['companyCode'] ?? '').toString();
          result = aCode.compareTo(bCode);
          break;
      }
      if (result != 0) return sortAscending ? result : -result;
      // Stable tie-break by name so the order never jumps around
      return (a['companyName'] ?? '').toString().toLowerCase().compareTo(
        (b['companyName'] ?? '').toString().toLowerCase(),
      );
    });

    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    if (DesktopCanvas.wide(context)) return _buildTable(context);

    // Show shimmer while loading
    if (isLoading && companies.isEmpty) {
      return _buildShimmerList();
    }

    // Empty state - no companies at all
    if (companies.isEmpty) {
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
                  icon: Icons.business_outlined,
                  title: emptyTitle,
                  subtitle: emptySubtitle,
                ),
              ),
            );
          },
        ),
      );
    }

    final filtered = _filteredAndSortedCompanies;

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
            child: _CompanyCard(
              company: filtered[index],
              onTap: () => onCompanyTap(filtered[index]),
              onLongPress: onCompanyLongPress != null
                  ? () => onCompanyLongPress!(filtered[index])
                  : null,
            ),
          );
        },
      ),
    );
  }

  Widget _buildTable(BuildContext context) {
    final l = AppLocalizations.of(LanguageService.instance.currentLanguage);
    String text(Map<String, dynamic> c, String key) =>
        (c[key] ?? '').toString().trim();
    AppTableColumn<Map<String, dynamic>> plain(
      String id,
      String label,
      String key, {
      required double width,
      int? flex,
    }) => AppTableColumn(
      id: id,
      label: label,
      width: width,
      flex: flex,
      sortKey: (c) => text(c, key).toLowerCase(),
      cell: (context, c, _) => TableCells.text(
        context,
        text(c, key) == 'N/A' ? '' : text(c, key),
      ),
    );

    return AppDataTable<Map<String, dynamic>>(
      id: 'company',
      rows: _filteredAndSortedCompanies,
      rowId: (c) => c['localId'] ?? c['id'] ?? c,
      localizations: l,
      sortedBy: switch (sortField) {
        CompanySortField.name => 'name',
        CompanySortField.createdDate => 'added',
        CompanySortField.companyCode => 'code',
      },
      sortedAscending: sortAscending,
      isLoading: isLoading && companies.isEmpty,
      emptyState: companies.isEmpty
          ? AppTableEmpty(
              icon: Icons.business_outlined,
              title: emptyTitle,
              subtitle: emptySubtitle,
            )
          : AppTableEmpty(
              icon: Icons.search_off_rounded,
              title: noResultsTitle,
              subtitle: noResultsSubtitle,
            ),
      filterKey: searchQuery,
      searchQuery: searchQuery,
      searchHint: searchHint,
      onSearchChanged: onSearchChanged,
      onRefresh: onRefresh,
      onRowTap: onCompanyTap,
      onRowMenu: onCompanyLongPress,
      columns: [
        AppTableColumn(
          id: 'code',
          label: l.stockCodeLabel,
          width: 84,
          sortKey: (c) => TableCells.codeKey(c['companyCode']),
          cell: (context, c, _) => TableCells.text(
            context,
            text(c, 'companyCode').isEmpty ? '' : '#${text(c, 'companyCode')}',
            color: AppColors.secondaryText(context),
          ),
        ),
        AppTableColumn(
          id: 'name',
          label: l.company,
          width: 180,
          flex: 5,
          canHide: false,
          sortKey: (c) => text(c, 'companyName').toLowerCase(),
          cell: (context, c, look) => TableCells.title(
            context,
            text(c, 'companyName'),
            chip: c['isActive'] as bool? ?? true
                ? null
                : TableCells.chip(
                    context,
                    l.tableInactive,
                    AppColors.mutedText(context),
                  ),
            look: look,
          ),
        ),
        plain('person', l.contactPerson, 'contactPerson', width: 130, flex: 3),
        plain('phone', l.phone, 'contact', width: 120),
        plain('email', l.email, 'email', width: 140, flex: 4),
        plain('address', l.address, 'address', width: 130, flex: 4),
        AppTableColumn(
          id: 'added',
          label: l.tableAddedOn,
          width: 112,
          hiddenAtFirst: true,
          descendingFirst: true,
          sortKey: (c) => c['createdAt'] as DateTime?,
          cell: (context, c, look) =>
              TableCells.date(context, c['createdAt'] as DateTime?, look: look),
        ),
        TableCells.syncColumn(l, (c) => c['isSynced'] as bool? ?? true),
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

// Enhanced company card widget
class _CompanyCard extends StatelessWidget {
  final Map<String, dynamic> company;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _CompanyCard({
    required this.company,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final companyName = (company['companyName'] ?? '').toString();
    final contact = (company['contact'] ?? '').toString();
    final address = (company['address'] ?? '').toString();
    final email = (company['email'] ?? '').toString().trim();
    final contactPerson = (company['contactPerson'] ?? '').toString().trim();
    final companyCode = (company['companyCode'] ?? '').toString();
    final isActive = company['isActive'] as bool? ?? true;
    final isSynced = company['isSynced'] as bool? ?? true;

    final accentColors = [
      AppColors.action(context),
      AppColors.primaryDark(context),
      AppColors.primaryLight(context),
      AppColors.headerEnd(context),
    ];
    final accentColor =
        accentColors[((company['id'] ?? '').hashCode.abs()) % 4];
    final initials = companyName.isNotEmpty ? companyName[0].toUpperCase() : 'C';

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
              // Row: Avatar + Info + Arrow
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Avatar with gradient
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [accentColor, accentColor.withValues(alpha: 0.7)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: accentColor.withValues(alpha: 0.3),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        initials,
                        style: AppTextStyle(
                          color: AppTheme.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'Poppins',
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Name + Contact + Code
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                companyName.isNotEmpty ? companyName : '-',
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
                        // Contact and Code
                        Row(
                          children: [
                            if (contact.isNotEmpty) ...[
                              Icon(
                                Icons.phone_rounded,
                                size: 13,
                                color: AppColors.mutedText(context),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  contact,
                                  style: AppTextStyle(
                                    fontSize: 13,
                                    color: AppColors.secondaryText(context),
                                    fontFamily: 'Poppins',
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ] else ...[
                              Expanded(
                                child: Text(
                                  'No contact',
                                  style: AppTextStyle(
                                    fontSize: 13,
                                    color: AppColors.mutedText(context),
                                    fontFamily: 'Poppins',
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ),
                            ],
                            if (companyCode.isNotEmpty) ...[
                              SizedBox(width: 8),
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.accentSoft(context, 0.1),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  '#$companyCode',
                                  style: AppTextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.accent(context),
                                    fontFamily: 'Poppins',
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Status badge or arrow
                  if (!isActive)
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.chipFill(context),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.border(context),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        'Inactive',
                        style: AppTextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.secondaryText(context),
                          fontFamily: 'Poppins',
                        ),
                      ),
                    )
                  else
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 24,
                      color: AppTheme.grey400,
                    ),
                ],
              ),
              if (contactPerson.isNotEmpty || email.isNotEmpty) ...[
                const SizedBox(height: 10),
                if (contactPerson.isNotEmpty)
                  CardInfoLine(
                    icon: Icons.person_outline_rounded,
                    text: contactPerson,
                  ),
                if (contactPerson.isNotEmpty && email.isNotEmpty)
                  const SizedBox(height: 4),
                if (email.isNotEmpty)
                  CardInfoLine(icon: Icons.email_outlined, text: email),
              ],
              // Address row (if exists)
              if (address.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.scaffold(context),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.location_on_rounded,
                        size: 14,
                        color: AppColors.mutedText(context),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          address,
                          style: AppTextStyle(
                            fontSize: 12,
                            color: AppColors.secondaryText(context),
                            fontFamily: 'Poppins',
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// Shimmer loading card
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
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
    _animation = Tween<double>(begin: -1.0, end: 2.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );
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
          child: Row(
            children: [
              // Avatar shimmer
              _buildShimmerBox(52, 52, isCircle: true),
              const SizedBox(width: 12),
              // Content shimmer
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildShimmerBox(150, 16),
                    const SizedBox(height: 8),
                    _buildShimmerBox(100, 12),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _buildShimmerBox(24, 24),
            ],
          ),
        );
      },
    );
  }

  Widget _buildShimmerBox(double width, double height, {bool isCircle = false}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: isCircle ? null : BorderRadius.circular(8),
        shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            AppColors.border(context),
            AppColors.chipFill(context),
            AppColors.border(context),
          ],
          stops: [
            (_animation.value - 0.3).clamp(0.0, 1.0),
            _animation.value.clamp(0.0, 1.0),
            (_animation.value + 0.3).clamp(0.0, 1.0),
          ],
        ),
      ),
    );
  }
}
