import 'package:c_billing/core/services/overview_collapse_prefs.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('missing prefs keep overview collapsed by default', () {
    expect(OverviewCollapsePrefs.resolveExpanded(null), isFalse);
    expect(OverviewCollapsePrefs.defaultExpanded, isFalse);
  });

  test('stored false means collapsed; true means expanded', () {
    expect(OverviewCollapsePrefs.resolveExpanded(false), isFalse);
    expect(OverviewCollapsePrefs.resolveExpanded(true), isTrue);
  });

  test('preference keys are per page and never share one global key', () {
    final keys = {
      OverviewCollapsePrefs.keyFor(OverviewCollapsePrefs.pageCustomers),
      OverviewCollapsePrefs.keyFor(OverviewCollapsePrefs.pagePurchase),
      OverviewCollapsePrefs.keyFor(OverviewCollapsePrefs.pageAvailability),
      OverviewCollapsePrefs.keyFor(OverviewCollapsePrefs.pageProducts),
      OverviewCollapsePrefs.keyFor(OverviewCollapsePrefs.pageSuppliers),
      OverviewCollapsePrefs.keyFor(OverviewCollapsePrefs.pageCompanies),
      OverviewCollapsePrefs.keyFor(OverviewCollapsePrefs.pageExpenses),
      OverviewCollapsePrefs.keyFor(OverviewCollapsePrefs.pageBills),
    };
    expect(keys.length, 8);
    for (final key in keys) {
      expect(key.startsWith('overview_expanded_'), isTrue);
    }
  });
}
