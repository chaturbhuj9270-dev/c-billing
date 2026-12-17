import 'package:flutter/material.dart';
import 'package:c_billing/common_widgets/master_data_form.dart';
import '../../../../core/services/communication_service.dart';
import 'supplier_filter_widget.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/sync_status_icon.dart';
import 'package:c_billing/core/ui/app_scroll_behavior.dart';

// Enhanced list widget for displaying suppliers Features: Shimmer loading, Enhanced cards with sync icons, Empty states
class SupplierListWidget extends StatelessWidget {
  final List<Map<String, dynamic>> suppliers;
  final bool isLoading;
  final String searchQuery;
  final SupplierSortField sortField;
  final bool sortAscending;
  final Future<void> Function() onRefresh;
  final void Function(Map<String, dynamic>) onSupplierTap;
  final void Function(Map<String, dynamic>)? onSupplierLongPress;
  final void Function(Map<String, dynamic>)? onLedgerTap;
  final String? pendingPayableLabel;
  final String? viewLedgerLabel;

  // Labels
  final String emptyTitle;
  final String emptySubtitle;
  final String noResultsTitle;
  final String noResultsSubtitle;

  const SupplierListWidget({
    super.key,
    required this.suppliers,
    required this.isLoading,
    required this.searchQuery,
    required this.sortField,
    required this.sortAscending,
    required this.onRefresh,
    required this.onSupplierTap,
    this.onSupplierLongPress,
    this.onLedgerTap,
    this.pendingPayableLabel,
    this.viewLedgerLabel,
    this.emptyTitle = 'No suppliers yet',
    this.emptySubtitle = 'Add your first supplier to get started',
    this.noResultsTitle = 'No results found',
    this.noResultsSubtitle = 'Try a different search term',
  });

  List<Map<String, dynamic>> get _filteredAndSortedSuppliers {
    var filtered = suppliers.toList();

    // Apply search filter
    if (searchQuery.isNotEmpty) {
      final query = searchQuery.toLowerCase();
      filtered = filtered.where((s) {
        final firstName = (s['firstName'] ?? '').toString().toLowerCase();
        final lastName = (s['lastName'] ?? '').toString().toLowerCase();
        final contact = (s['contact'] ?? '').toString().toLowerCase();
        final supplierCode = (s['supplierCode'] ?? '').toString().toLowerCase();
        final email = (s['email'] ?? '').toString().toLowerCase();
        final gstNumber = (s['gstNumber'] ?? '').toString().toLowerCase();
        final fullName = '$firstName $lastName';
        return firstName.contains(query) ||
            lastName.contains(query) ||
            fullName.contains(query) ||
            contact.contains(query) ||
            supplierCode.contains(query) ||
            email.contains(query) ||
            gstNumber.contains(query);
      }).toList();
    }

    // Apply sort
    filtered.sort((a, b) {
      int result;
      switch (sortField) {
        case SupplierSortField.name:
          final aName =
              '${a['firstName'] ?? ''} ${a['lastName'] ?? ''}'.toLowerCase();
          final bName =
              '${b['firstName'] ?? ''} ${b['lastName'] ?? ''}'.toLowerCase();
          result = aName.compareTo(bName);
          break;
        case SupplierSortField.createdDate:
          final aDate = a['createdAt'] as DateTime? ?? DateTime(2000);
          final bDate = b['createdAt'] as DateTime? ?? DateTime(2000);
          result = aDate.compareTo(bDate);
          break;
        case SupplierSortField.contact:
          final aContact = (a['contact'] ?? '').toString();
          final bContact = (b['contact'] ?? '').toString();
          result = aContact.compareTo(bContact);
          break;
        case SupplierSortField.supplierCode:
          final aCode = (a['supplierCode'] ?? '').toString();
          final bCode = (b['supplierCode'] ?? '').toString();
          result = aCode.compareTo(bCode);
          break;
      }
      if (result != 0) return sortAscending ? result : -result;
      // Stable tie-break by name so the order never jumps around
      return '${a['firstName'] ?? ''} ${a['lastName'] ?? ''}'
          .toLowerCase()
          .compareTo(
            '${b['firstName'] ?? ''} ${b['lastName'] ?? ''}'.toLowerCase(),
          );
    });

    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    // Show shimmer while loading
    if (isLoading && suppliers.isEmpty) {
      return _buildShimmerList();
    }

    // Empty state - no suppliers at all
    if (suppliers.isEmpty) {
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
                  icon: Icons.local_shipping_outlined,
                  title: emptyTitle,
                  subtitle: emptySubtitle,
                ),
              ),
            );
          },
        ),
      );
    }

    final filtered = _filteredAndSortedSuppliers;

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
            child: _SupplierCard(
              supplier: filtered[index],
              onTap: () => onSupplierTap(filtered[index]),
              onLongPress: onSupplierLongPress != null
                  ? () => onSupplierLongPress!(filtered[index])
                  : null,
              onLedgerTap: onLedgerTap != null
                  ? () => onLedgerTap!(filtered[index])
                  : null,
              pendingPayableLabel: pendingPayableLabel,
              viewLedgerLabel: viewLedgerLabel,
            ),
          );
        },
      ),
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
              style: TextStyle(
                fontFamily: 'Literata',
                fontWeight: FontWeight.w700,
                fontSize: 18,
                color: AppColors.secondaryText(context),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: TextStyle(
                fontFamily: 'Literata',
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

// Enhanced supplier card widget
class _SupplierCard extends StatelessWidget {
  final Map<String, dynamic> supplier;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onLedgerTap;
  final String? pendingPayableLabel;
  final String? viewLedgerLabel;

  const _SupplierCard({
    required this.supplier,
    required this.onTap,
    this.onLongPress,
    this.onLedgerTap,
    this.pendingPayableLabel,
    this.viewLedgerLabel,
  });

  @override
  Widget build(BuildContext context) {
    final fullName =
        '${supplier['firstName'] ?? ''} ${supplier['lastName'] ?? ''}'.trim();
    final firstName = (supplier['firstName'] ?? '').toString();
    final contact = (supplier['contact'] ?? '').toString();
    final address = (supplier['address'] ?? '').toString();
    final email = (supplier['email'] ?? '').toString().trim();
    final gstNumber = (supplier['gstNumber'] ?? '').toString().trim();
    final supplierCode = (supplier['supplierCode'] ?? '').toString();
    final isActive = supplier['isActive'] as bool? ?? true;
    final isSynced = supplier['isSynced'] as bool? ?? true;
    final pendingPayable =
        (supplier['pendingPayable'] as num?)?.toDouble() ?? 0.0;

    final accentColors = [
      AppColors.action(context),
      AppColors.primaryDark(context),
      AppColors.primaryLight(context),
      AppColors.headerEnd(context),
    ];
    final accentColor =
        accentColors[((supplier['id'] ?? '').hashCode.abs()) % 4];
    final initials = firstName.isNotEmpty ? firstName[0].toUpperCase() : 'S';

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
                        style: TextStyle(
                          color: AppTheme.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'Literata',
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
                                fullName.isNotEmpty ? fullName : '-',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.accent(context),
                                  fontFamily: 'Literata',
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
                            Icon(
                              Icons.phone_rounded,
                              size: 13,
                              color: AppColors.mutedText(context),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                contact.isNotEmpty ? contact : '-',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppColors.secondaryText(context),
                                  fontFamily: 'Literata',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (supplierCode.isNotEmpty) ...[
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
                                  '#$supplierCode',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.accent(context),
                                    fontFamily: 'Literata',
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
                          color: AppTheme.grey300,
                          width: 1,
                        ),
                      ),
                      child: Text(
                        'Inactive',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.secondaryText(context),
                          fontFamily: 'Literata',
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
              if (email.isNotEmpty || gstNumber.isNotEmpty) ...[
                const SizedBox(height: 10),
                if (email.isNotEmpty)
                  CardInfoLine(icon: Icons.email_outlined, text: email),
                if (email.isNotEmpty && gstNumber.isNotEmpty)
                  const SizedBox(height: 4),
                if (gstNumber.isNotEmpty)
                  CardInfoLine(
                    icon: Icons.receipt_long_outlined,
                    text: 'GST $gstNumber',
                  ),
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
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.secondaryText(context),
                            fontFamily: 'Literata',
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (pendingPayable > 0.009) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.orange.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppTheme.orange.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.account_balance_wallet_rounded,
                        size: 16,
                        color: AppTheme.orange,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${pendingPayableLabel ?? 'Pending payable'}: '
                          '₹${pendingPayable.toStringAsFixed(0)}',
                          style: TextStyle(
                            fontFamily: 'Literata',
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: AppTheme.orange,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  if (onLedgerTap != null)
                    TextButton.icon(
                      onPressed: onLedgerTap,
                      icon: const Icon(Icons.receipt_long_rounded, size: 16),
                      label: Text(
                        viewLedgerLabel ?? 'Supplier ledger',
                        style: const TextStyle(
                          fontFamily: 'Literata',
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  const Spacer(),
                  if (contact.isNotEmpty)
                    CommunicationActionIcons(
                      phoneNumber: contact,
                      iconSize: 16,
                      containerSize: 32,
                      spacing: 8,
                    ),
                ],
              ),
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
            boxShadow: [
              BoxShadow(
                color: AppTheme.black.withValues(alpha: 0.03),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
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
