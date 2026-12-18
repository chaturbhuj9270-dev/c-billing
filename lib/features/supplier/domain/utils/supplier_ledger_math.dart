/// Pure helpers for supplier payable math and bulk-purchase-ready posting.
///
/// Invariant: one purchase / invoice document posts **one** payable increase for
/// the invoice total — never one ledger row per line item. Future bulk purchase
/// must call [addPurchaseTransaction] once with the invoice/batch id and the
/// bill total.
class SupplierLedgerMath {
  SupplierLedgerMath._();

  static const double epsilon = 0.009;

  static double afterPurchase(double pendingPayable, double invoiceTotal) {
    return pendingPayable + invoiceTotal;
  }

  static double afterPayment(double pendingPayable, double paymentAmount) {
    return pendingPayable - paymentAmount;
  }

  /// True when a recompute should rewrite [SupplierEntity.pendingPayable]
  /// (and dirty sync). Same value within [epsilon] must not re-mark synced.
  static bool pendingPayableNeedsWrite(double current, double next) {
    final a = current.abs() <= epsilon ? 0.0 : current;
    final b = next.abs() <= epsilon ? 0.0 : next;
    return (a - b).abs() > epsilon;
  }

  /// Payments may be partial or full, but not above what is owed.
  static bool canRecordPayment({
    required double pendingPayable,
    required double paymentAmount,
  }) {
    if (paymentAmount <= epsilon) return false;
    return paymentAmount <= pendingPayable + epsilon;
  }

  /// Skip a second payable post when this invoice reference already exists.
  static bool shouldPostPurchase({
    required Iterable<String> existingPurchaseReferenceIds,
    required String invoiceReferenceId,
  }) {
    final ref = invoiceReferenceId.trim();
    if (ref.isEmpty) return false;
    return !existingPurchaseReferenceIds.contains(ref);
  }

  /// Reference for a single-line purchase row (today's path).
  static String purchaseLineReference(int localId, {String? serverId}) {
    if (serverId != null && serverId.isNotEmpty) return serverId;
    return 'local_$localId';
  }

  /// Reference for a future multi-line purchase bill / batch.
  static String bulkInvoiceReference(String invoiceOrBatchId) {
    return invoiceOrBatchId.trim();
  }

  /// Unique reference for a manual / opening payable (one row per amount).
  ///
  /// Pass a uuid or other unique token; result is always `manual_<id>` so it
  /// never collides with purchase `local_*` / server ids.
  static String manualPayableReference(String uniqueId) {
    final id = uniqueId.trim();
    if (id.isEmpty) return '';
    if (id.startsWith('manual_')) return id;
    return 'manual_$id';
  }

  /// Normalize UI payment method to Cash / UPI / Bank.
  /// Check / Cheque / CHQ map to Bank (cheque settlement).
  static String normalizePaymentMethod(String? raw) {
    final v = (raw ?? '').trim().toUpperCase();
    if (v == 'CASH') return 'Cash';
    if (v == 'UPI') return 'UPI';
    if (v == 'BANK' ||
        v == 'BANK TRANSFER' ||
        v == 'ONLINE' ||
        v == 'ONLINE TRANSFER' ||
        v == 'CHECK' ||
        v == 'CHEQUE' ||
        v == 'CHQ') {
      return 'Bank';
    }
    if (raw == null || raw.trim().isEmpty) return 'Cash';
    return raw.trim();
  }
}
