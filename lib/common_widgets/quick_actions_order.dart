/// Stable Quick Action ids (aligned with [WebShell] destinations).
///
/// Display order is locked here so regression tests can assert the retail
/// usage ranking without depending on Flutter widgets or AccessControl.
abstract final class QuickActionIds {
  static const billing = 'billing';
  static const invoices = 'invoices';
  static const products = 'products';
  static const customers = 'customers';
  static const availability = 'availability';
  static const purchase = 'purchase';
  static const suppliers = 'suppliers';
  static const companies = 'companies';
  static const purchaseReturn = 'purchaseReturn';
  static const events = 'events';
  static const quotations = 'quotations';
  static const barcode = 'barcode';
  static const gst = 'gst';
}

/// Most-used-first order for a typical retail/billing shop.
///
/// Primary daily flow (billing → invoices → products → customers → stock),
/// then purchasing/parties, then the previous trailing actions in their
/// prior relative order (events, quotations, barcode, gst). Every existing
/// Quick Action id must appear exactly once.
const List<String> kQuickActionsDisplayOrder = [
  QuickActionIds.billing,
  QuickActionIds.invoices,
  QuickActionIds.products,
  QuickActionIds.customers,
  QuickActionIds.availability,
  QuickActionIds.purchase,
  QuickActionIds.suppliers,
  QuickActionIds.companies,
  QuickActionIds.purchaseReturn,
  QuickActionIds.events,
  QuickActionIds.quotations,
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
