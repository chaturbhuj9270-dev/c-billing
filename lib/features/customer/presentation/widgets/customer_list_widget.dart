import 'package:flutter/material.dart';
import '../../../../core/services/communication_service.dart';
import 'customer_filter_widget.dart';
import '../../domain/customer_birthday.dart';
import '../../offline/entities/customer_entity.dart' show birthDateFromValue;
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/ui/app_scroll_behavior.dart';
import 'package:c_billing/core/utils/money_format.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';

// Enhanced list widget for displaying customers Features: Shimmer loading, Enhanced cards, Empty states
class CustomerListWidget extends StatelessWidget {
  final List<Map<String, dynamic>> customers;
  final bool isLoading;
  final String searchQuery;
  final CustomerSortField sortField;
  final bool sortAscending;
  final CustomerDateFilter dateFilter;
  final DateTime? customStartDate;
  final DateTime? customEndDate;
  final Future<void> Function() onRefresh;
  final void Function(Map<String, dynamic>) onCustomerTap;
  final void Function(Map<String, dynamic>)? onCustomerLongPress;
  final void Function(Map<String, dynamic>)? onFinanceTap;
  final void Function(Map<String, dynamic>)? onTransactionsTap;
  final void Function(Map<String, dynamic>)? onCollectTap;

  // Opens the pending-amount report (shown for customers with a pending amount).
  final void Function(Map<String, dynamic>)? onReportTap;
  final String reportTooltip;

  // Labels
  final String emptyTitle;
  final String emptySubtitle;
  final String noResultsTitle;
  final String noResultsSubtitle;
  final String pendingLabel;
  final String birthdayTodayLabel;

  const CustomerListWidget({
    super.key,
    required this.customers,
    required this.isLoading,
    required this.searchQuery,
    required this.sortField,
    required this.sortAscending,
    this.dateFilter = CustomerDateFilter.all,
    this.customStartDate,
    this.customEndDate,
    required this.onRefresh,
    required this.onCustomerTap,
    this.onCustomerLongPress,
    this.onFinanceTap,
    this.onTransactionsTap,
    this.onCollectTap,
    this.onReportTap,
    this.reportTooltip = 'Pending report',
    this.emptyTitle = 'No customers yet',
    this.emptySubtitle = 'Add your first customer to get started',
    this.noResultsTitle = 'No results found',
    this.noResultsSubtitle = 'Try a different search term',
    this.pendingLabel = 'pending',
    this.birthdayTodayLabel = 'Birthday today',
  });

  List<Map<String, dynamic>> get _filteredAndSortedCustomers {
    var filtered = customers.toList();

    // Apply search filter
    if (searchQuery.isNotEmpty) {
      final query = searchQuery.toLowerCase();
      filtered = filtered.where((c) {
        final firstName = (c['firstName'] ?? '').toString().toLowerCase();
        final lastName = (c['lastName'] ?? '').toString().toLowerCase();
        final contact = (c['contact'] ?? '').toString().toLowerCase();
        final fullName = '$firstName $lastName';
        return firstName.contains(query) ||
            lastName.contains(query) ||
            fullName.contains(query) ||
            contact.contains(query);
      }).toList();
    }

    // Created-date range (only when the user applied one)
    final dateRange = customerDateFilterRange(
      dateFilter,
      customStart: customStartDate,
      customEnd: customEndDate,
    );
    if (dateRange != null) {
      filtered = filtered
          .where((c) => customerCreatedInRange(c, dateRange))
          .toList();
    }

    // When pending amount filter is active, show only customers with pending balance
    if (sortField == CustomerSortField.pendingAmount) {
      filtered = filtered.where((c) {
        final pending = (c['currentPendingAmount'] as num?)?.toDouble() ?? 0.0;
        return pending != 0.0;
      }).toList();
    }

    // Apply sort
    filtered.sort((a, b) {
      int result;
      switch (sortField) {
        case CustomerSortField.name:
          final aName = '${a['firstName'] ?? ''} ${a['lastName'] ?? ''}'
              .toLowerCase();
          final bName = '${b['firstName'] ?? ''} ${b['lastName'] ?? ''}'
              .toLowerCase();
          result = aName.compareTo(bName);
          break;
        case CustomerSortField.createdDate:
          final aDate = customerCreatedAt(a) ?? DateTime(2000);
          final bDate = customerCreatedAt(b) ?? DateTime(2000);
          result = aDate.compareTo(bDate);
          break;
        case CustomerSortField.pendingAmount:
          final aPending =
              (a['currentPendingAmount'] as num?)?.toDouble() ?? 0.0;
          final bPending =
              (b['currentPendingAmount'] as num?)?.toDouble() ?? 0.0;
          result = aPending.compareTo(bPending);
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
    if (isLoading && customers.isEmpty) {
      return _buildShimmerList();
    }

    // Empty state - no customers at all
    if (customers.isEmpty) {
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
                  icon: Icons.people_outline_rounded,
                  title: emptyTitle,
                  subtitle: emptySubtitle,
                ),
              ),
            );
          },
        ),
      );
    }

    final filtered = _filteredAndSortedCustomers;

    if (DesktopCanvas.wide(context)) {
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
      return _buildDesktopTable(context, filtered);
    }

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
            child: _CustomerCard(
              customer: filtered[index],
              onTap: () => onCustomerTap(filtered[index]),
              onLongPress: onCustomerLongPress != null
                  ? () => onCustomerLongPress!(filtered[index])
                  : null,
              onFinanceTap: onFinanceTap != null
                  ? () => onFinanceTap!(filtered[index])
                  : null,
              onTransactionsTap: onTransactionsTap != null
                  ? () => onTransactionsTap!(filtered[index])
                  : null,
              onCollectTap: onCollectTap != null
                  ? () => onCollectTap!(filtered[index])
                  : (onTransactionsTap != null
                        ? () => onTransactionsTap!(filtered[index])
                        : null),
              onReportTap: onReportTap != null
                  ? () => onReportTap!(filtered[index])
                  : null,
              reportTooltip: reportTooltip,
              pendingLabel: pendingLabel,
              birthdayTodayLabel: birthdayTodayLabel,
            ),
          );
        },
      ),
    );
  }

  Widget _buildDesktopTable(
    BuildContext context,
    List<Map<String, dynamic>> filtered,
  ) {
    final headerStyle = AppTextStyle(
      fontFamily: 'Poppins',
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.6,
      color: AppColors.mutedText(context),
    );
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border(context)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: [
                Expanded(flex: 3, child: Text('CUSTOMER', style: headerStyle)),
                Expanded(flex: 2, child: Text('PHONE', style: headerStyle)),
                Expanded(flex: 2, child: Text('LOCATION', style: headerStyle)),
                Expanded(flex: 2, child: Text('PENDING', style: headerStyle)),
                Expanded(flex: 2, child: Text('SYNC', style: headerStyle)),
                Expanded(
                  flex: 2,
                  child: Text(
                    'ACTIONS',
                    textAlign: TextAlign.right,
                    style: headerStyle,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: AppColors.border(context)),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.accent(context),
              onRefresh: onRefresh,
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: filtered.length,
                separatorBuilder: (_, _) =>
                    Divider(height: 1, color: AppColors.border(context)),
                itemBuilder: (context, index) {
                  return _desktopRow(context, filtered[index]);
                },
              ),
            ),
          ),
          Divider(height: 1, color: AppColors.border(context)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Showing ${filtered.length} of ${customers.length} customers',
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  color: AppColors.mutedText(context),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _desktopRow(BuildContext context, Map<String, dynamic> customer) {
    final firstName = (customer['firstName'] ?? '').toString();
    final lastName = (customer['lastName'] ?? '').toString();
    final fullName = '$firstName $lastName'.trim();
    final contact = (customer['contact'] ?? '').toString();
    final address = (customer['address'] ?? '').toString();
    final pending = (customer['currentPendingAmount'] as num?)?.toDouble() ?? 0;
    final hasPending = pending > 0;
    final synced = customer['isSynced'] == true;
    final cell = AppTextStyle(
      fontFamily: 'Poppins',
      fontSize: 13,
      color: AppColors.secondaryText(context),
    );
    return InkWell(
      onTap: () => onCustomerTap(customer),
      onLongPress: onCustomerLongPress == null
          ? null
          : () => onCustomerLongPress!(customer),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: AppColors.accentSoft(context, 0.16),
                    child: Text(
                      (fullName.isEmpty ? '?' : fullName[0]).toUpperCase(),
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.actionBright(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      fullName.isEmpty ? '—' : fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryText(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 2,
              child: Text(contact.isEmpty ? '—' : contact, style: cell),
            ),
            Expanded(
              flex: 2,
              child: Text(
                address.isEmpty || address == 'N/A' ? '—' : address,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: cell,
              ),
            ),
            Expanded(
              flex: 2,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: hasPending
                        ? AppTheme.toneRose.withValues(alpha: 0.12)
                        : AppColors.accentSoft(context, 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    hasPending
                        ? MoneyFormat.rupee(pending)
                        : 'No pending',
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: hasPending
                          ? AppTheme.toneRose
                          : AppColors.actionBright(context),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: synced
                        ? AppColors.accentSoft(context, 0.14)
                        : AppTheme.toneAmber.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    synced ? 'Synced' : pendingLabel,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: synced
                          ? AppColors.actionBright(context)
                          : AppTheme.toneAmber,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (hasPending &&
                        (onCollectTap != null ||
                            onTransactionsTap != null)) ...[
                      _desktopCollectButton(
                        context,
                        onTap: () =>
                            (onCollectTap ?? onTransactionsTap)!(customer),
                      ),
                      const SizedBox(width: 6),
                    ],
                    if (contact.isNotEmpty)
                      CommunicationActionIcons(
                        phoneNumber: contact,
                        iconSize: 15,
                        containerSize: 30,
                        spacing: 6,
                      ),
                    if (hasPending && onReportTap != null) ...[
                      const SizedBox(width: 6),
                      Tooltip(
                        message: reportTooltip,
                        child: _roundAction(
                          context,
                          icon: Icons.picture_as_pdf_rounded,
                          color: AppTheme.toneRose,
                          onTap: () => onReportTap!(customer),
                        ),
                      ),
                    ],
                    if (onFinanceTap != null) ...[
                      const SizedBox(width: 6),
                      _roundAction(
                        context,
                        icon: Icons.account_balance_wallet_outlined,
                        color: AppColors.actionBright(context),
                        tooltip: AppLocalizations.of(
                          LanguageService.instance.currentLanguage,
                        ).customerWallet,
                        onTap: () => onFinanceTap!(customer),
                      ),
                    ],
                    if (onTransactionsTap != null) ...[
                      const SizedBox(width: 6),
                      _roundAction(
                        context,
                        icon: Icons.swap_horiz_rounded,
                        color: AppTheme.toneAmber,
                        tooltip: AppLocalizations.of(
                          LanguageService.instance.currentLanguage,
                        ).customerHistory,
                        onTap: () => onTransactionsTap!(customer),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _roundAction(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    String? tooltip,
  }) {
    final button = Material(
      color: AppTheme.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 15, color: color),
        ),
      ),
    );
    if (tooltip == null || tooltip.isEmpty) return button;
    return Tooltip(message: tooltip, child: button);
  }

  Widget _desktopCollectButton(
    BuildContext context, {
    required VoidCallback onTap,
  }) {
    final accent = AppColors.action(context);
    return Material(
      color: accent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.currency_rupee_rounded,
                size: 14,
                color: AppTheme.white,
              ),
              SizedBox(width: 2),
              Text(
                'Collect',
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: AppTheme.white,
                ),
              ),
            ],
          ),
        ),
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

// Enhanced customer card widget
class _CustomerCard extends StatelessWidget {
  final Map<String, dynamic> customer;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onFinanceTap;
  final VoidCallback? onTransactionsTap;
  final VoidCallback? onCollectTap;
  final VoidCallback? onReportTap;
  final String reportTooltip;
  final String pendingLabel;
  final String birthdayTodayLabel;

  const _CustomerCard({
    required this.customer,
    required this.onTap,
    this.onLongPress,
    this.onFinanceTap,
    this.onTransactionsTap,
    this.onCollectTap,
    this.onReportTap,
    this.reportTooltip = 'Pending report',
    this.pendingLabel = 'pending',
    this.birthdayTodayLabel = 'Birthday today',
  });

  String _formatPending(double amount) {
    if (amount == amount.roundToDouble()) {
      return MoneyFormat.amount(amount);
    }
    return amount.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) {
    final fullName =
        '${customer['firstName'] ?? ''} ${customer['lastName'] ?? ''}'.trim();
    final contact = (customer['contact'] ?? '').toString();
    final address = (customer['address'] ?? '').toString();
    final email = (customer['email'] ?? '').toString().trim();
    final birthdayToday = isBirthdayOn(
      birthDateFromValue(customer['birthDate']),
      DateTime.now(),
    );
    final pendingAmount =
        (customer['currentPendingAmount'] as num?)?.toDouble() ?? 0.0;
    final isSynced = customer['isSynced'] as bool? ?? true;
    // The pending panel below already shows the amount prominently, so the
    // header does not repeat it.
    final showsPendingPanel = pendingAmount > 0 && onCollectTap != null;
    final initial = fullName.isNotEmpty ? fullName[0].toUpperCase() : '?';

    final accent = AppColors.actionBright(context);
    final isDark = AppColors.isDark(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border(context)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: isDark ? 0.18 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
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
                            Text(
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
                          if (pendingAmount.round() != 0 && !showsPendingPanel)
                            Text(
                              MoneyFormat.rupee(pendingAmount),
                              style: AppTextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: AppTheme.toneRose,
                              ),
                            )
                          else
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 22,
                              color: AppColors.mutedText(context),
                            ),
                          const SizedBox(height: 4),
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
                  if (email.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          Icons.email_outlined,
                          size: 14,
                          color: AppColors.mutedText(context),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            email,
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
                  if (birthdayToday) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.toneAmber.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.cake_outlined,
                            size: 14,
                            color: AppTheme.toneAmber,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            birthdayTodayLabel,
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.toneAmber,
                            ),
                          ),
                        ],
                      ),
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
                  if (pendingAmount > 0 && onCollectTap != null) ...[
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
                                  'Pending amount',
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
                                  '₹${_formatPending(pendingAmount)}',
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
                              onTap: onCollectTap,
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
                                      Icons.currency_rupee_rounded,
                                      size: 15,
                                      color: AppTheme.white,
                                    ),
                                    SizedBox(width: 2),
                                    Text(
                                      'Collect',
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
                  if (contact.isNotEmpty ||
                      onFinanceTap != null ||
                      onTransactionsTap != null ||
                      (pendingAmount > 0 && onReportTap != null)) ...[
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (pendingAmount > 0 && onReportTap != null) ...[
                          Tooltip(
                            message: reportTooltip,
                            child: GestureDetector(
                              onTap: onReportTap,
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: AppTheme.toneRose.withValues(
                                    alpha: 0.12,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.picture_as_pdf_rounded,
                                  size: 16,
                                  color: AppTheme.toneRose,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        if (onTransactionsTap != null)
                          _cardActionButton(
                            tooltip: AppLocalizations.of(
                              LanguageService.instance.currentLanguage,
                            ).customerHistory,
                            onTap: onTransactionsTap!,
                            color: AppTheme.toneAmber,
                            icon: Icons.swap_horiz_rounded,
                            iconColor: AppTheme.toneAmber,
                          ),
                        if (onTransactionsTap != null &&
                            (onFinanceTap != null || contact.isNotEmpty))
                          const SizedBox(width: 8),
                        if (onFinanceTap != null)
                          _cardActionButton(
                            tooltip: AppLocalizations.of(
                              LanguageService.instance.currentLanguage,
                            ).customerWallet,
                            onTap: onFinanceTap!,
                            color: accent,
                            icon: Icons.account_balance_wallet_rounded,
                            iconColor: accent,
                          ),
                        if (onFinanceTap != null && contact.isNotEmpty)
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

  Widget _cardActionButton({
    required String tooltip,
    required VoidCallback onTap,
    required Color color,
    required IconData icon,
    required Color iconColor,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppTheme.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Ink(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 16, color: iconColor),
          ),
        ),
      ),
    );
  }
}

// Shimmer loading card for customer list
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
    return Container(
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
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(14),
        child: Row(
          children: [
            // Avatar placeholder
            AnimatedBuilder(
              animation: _animation,
              builder: (context, child) => Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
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
              ),
            ),
            const SizedBox(width: 12),
            // Text placeholders
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildShimmerBox(height: 16, width: 120),
                  const SizedBox(height: 8),
                  _buildShimmerBox(height: 12, width: 80),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShimmerBox({required double height, required double width}) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) => Container(
        height: height,
        width: width,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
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
      ),
    );
  }
}
