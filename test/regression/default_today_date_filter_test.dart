import 'package:c_billing/features/dashboard/domain/repositories/dashboard_repository_interface.dart';
import 'package:c_billing/features/dashboard/presentation/cubit/dashboard_state.dart'
    as legacy_dashboard;
import 'package:c_billing/features/inventory_management/domain/utils/purchase_totals_math.dart';
import 'package:c_billing/features/inventory_management/presentation/widgets/purchase_filter_widget.dart';
import 'package:c_billing/features/inventory_management/presentation/widgets/purchase_list_widget.dart';
import 'package:c_billing/features/reports/domain/models/report_filter_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('default-today-date-filter', () {
    test('PurchaseListWidget and PurchaseSummaryWidget default to all', () {
      // Purchase tab intentionally opens on All (not Today).
      const list = PurchaseListWidget(purchases: []);
      expect(list.dateFilter, PurchaseDateFilter.all);
      expect(
        purchaseDateFilterToPeriod(list.dateFilter),
        PurchaseTotalsPeriod.all,
      );

      const summary = PurchaseSummaryWidget(purchases: []);
      expect(summary.dateFilter, PurchaseDateFilter.all);
      expect(
        purchaseDateFilterToPeriod(summary.dateFilter),
        PurchaseTotalsPeriod.all,
      );
    });

    test('DashboardParams and DashboardInitial default to today', () {
      expect(const DashboardParams().filter, DashboardFilter.today);
      expect(
        const legacy_dashboard.DashboardInitial().filter,
        legacy_dashboard.DashboardFilter.today,
      );
    });

    test('ReportFilterModel.today covers the current calendar day', () {
      final now = DateTime.now();
      final filter = ReportFilterModel.today();
      expect(filter.presetLabel, 'Today');
      expect(filter.startDate.year, now.year);
      expect(filter.startDate.month, now.month);
      expect(filter.startDate.day, now.day);
      expect(filter.endDate.year, now.year);
      expect(filter.endDate.month, now.month);
      expect(filter.endDate.day, now.day);
    });

    test('PurchaseTotalsMath.today matches only same calendar day', () {
      final now = DateTime(2026, 3, 15, 12);
      expect(
        PurchaseTotalsMath.matchesPeriod(
          purchaseDate: DateTime(2026, 3, 15, 8),
          period: PurchaseTotalsPeriod.today,
          now: now,
        ),
        isTrue,
      );
      expect(
        PurchaseTotalsMath.matchesPeriod(
          purchaseDate: DateTime(2026, 3, 14, 23),
          period: PurchaseTotalsPeriod.today,
          now: now,
        ),
        isFalse,
      );
    });
  });
}
