import 'package:flutter/material.dart';
import 'package:c_billing/common_widgets/master_data_form.dart';
import '../../../../core/services/communication_service.dart';
import 'supplier_filter_widget.dart';
import 'package:c_billing/core/theme/app_depth.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/app_scroll_behavior.dart';
import 'package:c_billing/core/ui/sync_status_icon.dart';
import 'package:c_billing/core/utils/money_format.dart';

/// Supplier list with customer-parity card chrome (icons, pending panel, sync).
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
  final void Function(Map<String, dynamic>)? onPayTap;
  final String? pendingPayableLabel;
  final String? viewLedgerLabel;
  final String pendingLabel;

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
    this.onPayTap,
    this.pendingPayableLabel,
    this.viewLedgerLabel,
    this.pendingLabel = 'pending',
    this.emptyTitle = 'No suppliers yet',
    this.emptySubtitle = 'Add your first supplier to get started',
    this.noResultsTitle = 'No results found',
    this.noResultsSubtitle = 'Try a different search term',
  });

  List<Map<String, dynamic>> get _filteredAndSortedSuppliers {
    var filtered = suppliers.toList();

    if (searchQuery.isNotEmpty) {
      final query = searchQuery.toLowerCase();
      filtered = filtered.where((s) {
        final firstName = (s['firstName'] ?? '').toString().toLowerCase();
        final lastName = (s['lastName'] ?? '').toString().toLowerCase();
        final person = (s['contactPerson'] ?? '').toString().toLowerCase();
        final contact = (s['contact'] ?? '').toString().toLowerCase();
        final supplierCode = (s['supplierCode'] ?? '').toString().toLowerCase();
        final email = (s['email'] ?? '').toString().toLowerCase();
        final gstNumber = (s['gstNumber'] ?? '').toString().toLowerCase();
        final fullName = '$firstName $lastName';
        return firstName.contains(query) ||
            lastName.contains(query) ||
            fullName.contains(query) ||
            person.contains(query) ||
            contact.contains(query) ||
            supplierCode.contains(query) ||
            email.contains(query) ||
            gstNumber.contains(query);
      }).toList();
    }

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
    if (isLoading && suppliers.isEmpty) {
      return _buildShimmerList();
    }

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
              onPayTap: onPayTap != null
                  ? () => onPayTap!(filtered[index])
                  : null,
              pendingPayableLabel: pendingPayableLabel,
              viewLedgerLabel: viewLedgerLabel,
              pendingLabel: pendingLabel,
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
        padding: const EdgeInsets.all(32),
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

class _SupplierCard extends StatelessWidget {
  final Map<String, dynamic> supplier;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onLedgerTap;
  final VoidCallback? onPayTap;
  final String? pendingPayableLabel;
  final String? viewLedgerLabel;
  final String pendingLabel;

  const _SupplierCard({
    required this.supplier,
    required this.onTap,
    this.onLongPress,
    this.onLedgerTap,
    this.onPayTap,
    this.pendingPayableLabel,
    this.viewLedgerLabel,
    this.pendingLabel = 'pending',
  });

  @override
  Widget build(BuildContext context) {
    final fullName =
        '${supplier['firstName'] ?? ''} ${supplier['lastName'] ?? ''}'.trim();
    final person = (supplier['contactPerson'] ?? '').toString().trim();
    final contact = (supplier['contact'] ?? '').toString();
    final address = (supplier['address'] ?? '').toString();
    final email = (supplier['email'] ?? '').toString().trim();
    final gstNumber = (supplier['gstNumber'] ?? '').toString().trim();
    final supplierCode = (supplier['supplierCode'] ?? '').toString();
    final isActive = supplier['isActive'] as bool? ?? true;
    final isSynced = supplier['isSynced'] as bool? ?? true;
    final pendingPayable =
        (supplier['pendingPayable'] as num?)?.toDouble() ?? 0.0;
    final showsPendingPanel = pendingPayable > 0.009 && onPayTap != null;
    final initial = fullName.isNotEmpty ? fullName[0].toUpperCase() : 'S';

    final accent = AppColors.actionBright(context);
    final isDark = AppColors.isDark(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border(context)),
        boxShadow: AppDepth.card(context),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Material(
          color: AppTheme.transparent,
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            splashColor: accent.withValues(alpha: 0.08),
            highlightColor: accent.withValues(alpha: 0.04),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: isDark ? 0.18 : 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Center(
                          child: Text(
                            initial,
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                              color: accent,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    fullName.isNotEmpty ? fullName : '—',
                                    style: AppTextStyle(
                                      fontFamily: 'Poppins',
                                      fontWeight: FontWeight.w700,
                                      fontSize: 16,
                                      color: AppColors.primaryText(context),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (supplierCode.isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.accentSoft(context, 0.1),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '#$supplierCode',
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
                            if (person.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              CardInfoLine(
                                icon: Icons.person_outline_rounded,
                                text: person,
                              ),
                            ],
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Icon(
                                  Icons.phone_outlined,
                                  size: 13,
                                  color: AppColors.mutedText(context),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    contact.isNotEmpty ? contact : '—',
                                    style: AppTextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 12,
                                      color: AppColors.mutedText(context),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (pendingPayable > 0.009 && !showsPendingPanel)
                            Text(
                              MoneyFormat.rupee(pendingPayable),
                              style: const AppTextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: AppTheme.toneRose,
                              ),
                            )
                          else if (!isActive)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.chipFill(context),
                                borderRadius: BorderRadius.circular(8),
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
                              size: 22,
                              color: AppColors.mutedText(context),
                            ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SyncStatusIcon(
                                isSynced: isSynced,
                                size: 14,
                                padded: false,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isSynced ? 'Synced' : pendingLabel,
                                style: AppTextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: isSynced
                                      ? (isDark
                                          ? AppColors.actionBright(context)
                                          : AppTheme.primaryLight)
                                      : AppTheme.toneAmber,
                                ),
                              ),
                            ],
                          ),
                        ],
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
                  if (address.isNotEmpty && address != 'N/A') ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 14,
                          color: AppColors.mutedText(context),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            address,
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 12,
                              color: AppColors.mutedText(context),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (showsPendingPanel) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                      decoration: BoxDecoration(
                        color: AppTheme.toneRose.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppTheme.toneRose.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  pendingPayableLabel ?? 'Pending payable',
                                  style: AppTextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: AppTheme.toneRose.withValues(
                                      alpha: 0.9,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  MoneyFormat.rupee(pendingPayable),
                                  style: const AppTextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.toneRose,
                                    height: 1.1,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Material(
                            color: AppTheme.transparent,
                            child: InkWell(
                              onTap: onPayTap,
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.action(context),
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: accent.withValues(alpha: 0.28),
                                      blurRadius: 8,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.payments_rounded,
                                      size: 15,
                                      color: AppTheme.white,
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'Pay',
                                      style: AppTextStyle(
                                        fontFamily: 'Poppins',
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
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
                    ),
                  ],
                  if (contact.isNotEmpty || onLedgerTap != null) ...[
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (onLedgerTap != null)
                          Tooltip(
                            message: viewLedgerLabel ?? 'Supplier ledger',
                            child: GestureDetector(
                              onTap: onLedgerTap,
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: AppTheme.toneAmber.withValues(
                                    alpha: 0.16,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.swap_horiz_rounded,
                                  size: 16,
                                  color: AppTheme.toneAmber,
                                ),
                              ),
                            ),
                          ),
                        if (onLedgerTap != null && contact.isNotEmpty)
                          const SizedBox(width: 8),
                        if (contact.isNotEmpty)
                          CommunicationActionIcons(
                            phoneNumber: contact,
                            iconSize: 16,
                            containerSize: 34,
                            spacing: 8,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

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
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.card(context),
            borderRadius: BorderRadius.circular(16),
            boxShadow: AppDepth.card(context),
          ),
          child: Row(
            children: [
              _buildShimmerBox(42, 42, radius: 12),
              const SizedBox(width: 12),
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

  Widget _buildShimmerBox(double width, double height, {double? radius}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius ?? 8),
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
