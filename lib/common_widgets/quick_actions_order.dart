/// Stable Quick Action ids (aligned with [WebShell] destinations).
///
/// Display order is locked here so regression tests can assert the retail
/// usage ranking without depending on Flutter widgets or AccessControl.
///
/// Bottom-tab destinations (Dashboard, Customers, Billing, Stock/Availability,
/// Purchase) are **not** Quick Actions — they are already one tap away.
abstract final class QuickActionIds {
  static const invoices = 'invoices';
  static const products = 'products';
  static const suppliers = 'suppliers';
  static const companies = 'companies';
  static const purchaseReturn = 'purchaseReturn';
  static const events = 'events';
  static const quotations = 'quotations';
  static const expenses = 'expenses';
  static const reports = 'reports';
  static const barcode = 'barcode';
  static const gst = 'gst';
}

/// Most-used-first order for modules that are **not** on the bottom tabs.
///
/// Invoices / catalog / parties first, then returns & orders, then books
/// (expenses, reports, GST) and tools (barcode).
const List<String> kQuickActionsDisplayOrder = [
  QuickActionIds.invoices,
  QuickActionIds.products,
  QuickActionIds.suppliers,
  QuickActionIds.companies,
  QuickActionIds.purchaseReturn,
  QuickActionIds.events,
  QuickActionIds.quotations,
  QuickActionIds.expenses,
  QuickActionIds.reports,
  QuickActionIds.barcode,
  QuickActionIds.gst,
];

/// Returns [candidates] filtered and sorted by [kQuickActionsDisplayOrder].
///
/// Unknown ids are dropped. Ids present in the order but missing from
/// [candidates] are skipped (e.g. access-filtered out).
List<String> orderQuickActionIds(Iterable<String> candidates) {
  final available = candidates.toSet();
  return [
    for (final id in kQuickActionsDisplayOrder)
      if (available.contains(id)) id,
  ];
}
