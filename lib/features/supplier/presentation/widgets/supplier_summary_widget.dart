import 'package:flutter/material.dart';
import 'package:c_billing/common_widgets/desktop_stat_bar.dart';
import 'package:c_billing/common_widgets/glass_summary_card.dart';
import 'package:c_billing/core/services/overview_collapse_prefs.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';
import 'package:c_billing/core/utils/money_format.dart';

/// Summary for supplier list: count, total pending payable, sync status.
/// Display-only — never writes ledger / pendingPayable.
class SupplierSummaryWidget extends StatelessWidget {
  final List<Map<String, dynamic>> suppliers;
  final String searchQuery;
  final String suppliersLabel;
  final String pendingLabel;
  final String syncedLabel;
  final String unsyncedLabel;

  const SupplierSummaryWidget({
    super.key,
    required this.suppliers,
    this.searchQuery = '',
    this.suppliersLabel = 'Suppliers',
    this.pendingLabel = 'Pending payable',
    this.syncedLabel = 'Synced',
    this.unsyncedLabel = 'Unsynced',
  });

  List<Map<String, dynamic>> get _filteredSuppliers {
    if (searchQuery.isEmpty) return suppliers;

    final query = searchQuery.toLowerCase();
    return suppliers.where((s) {
      final firstName = (s['firstName'] ?? '').toString().toLowerCase();
      final lastName = (s['lastName'] ?? '').toString().toLowerCase();
      final person = (s['contactPerson'] ?? '').toString().toLowerCase();
      final contact = (s['contact'] ?? '').toString().toLowerCase();
      final supplierCode = (s['supplierCode'] ?? '').toString().toLowerCase();
      final fullName = '$firstName $lastName';
      return firstName.contains(query) ||
          lastName.contains(query) ||
          fullName.contains(query) ||
          person.contains(query) ||
          contact.contains(query) ||
          supplierCode.contains(query);
    }).toList();
  }

  /// Positive-only sum of pending payable (same display rule as customer overview).
  double _totalPendingPayable(List<Map<String, dynamic>> list) {
    var total = 0.0;
    for (final s in list) {
      final pending = (s['pendingPayable'] as num?)?.toDouble() ?? 0.0;
      if (pending > 0) total += pending;
    }
    return total;
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredSuppliers;
    final totalPending = _totalPendingPayable(filtered);
    final unsyncedCount = filtered.where((s) => s['isSynced'] != true).length;
    final synced = unsyncedCount == 0;

    if (DesktopCanvas.wide(context)) {
      return DesktopStatBar(
        stats: [
          DesktopStat(value: '${filtered.length}', label: suppliersLabel),
          DesktopStat(
            value: totalPending.round() == 0
                ? '₹0'
                : MoneyFormat.rupee(totalPending),
            label: pendingLabel,
          ),
          DesktopStat(
            value: synced ? syncedLabel : '$unsyncedCount',
            label: synced ? syncedLabel : unsyncedLabel,
          ),
        ],
      );
    }

    final isDark = AppColors.isDark(context);

    return GlassSummaryCard(
      preferenceKey: OverviewCollapsePrefs.pageSuppliers,
      title: pendingLabel,
      amount: totalPending.round() == 0
          ? '₹0'
          : MoneyFormat.rupee(totalPending),
      trailing: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppTheme.white.withValues(alpha: isDark ? 0.16 : 0.28),
          border: Border.all(
            color: AppTheme.white.withValues(alpha: 0.45),
          ),
        ),
        child: Icon(
          Icons.local_shipping_rounded,
          size: 18,
          color: AppTheme.white.withValues(alpha: 0.95),
        ),
      ),
      stats: [
        GlassSummaryStat(
          value: '${filtered.length}',
          label: suppliersLabel,
        ),
        GlassSummaryStat(
          value: totalPending.round() == 0
              ? '₹0'
              : MoneyFormat.rupee(totalPending),
          label: pendingLabel,
        ),
        GlassSummaryStat(
          value: synced ? syncedLabel : '$unsyncedCount',
          label: 'Cloud',
        ),
      ],
    );
  }
}
