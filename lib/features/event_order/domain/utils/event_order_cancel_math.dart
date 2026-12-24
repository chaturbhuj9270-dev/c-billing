import '../entities/event_order.dart';

/// Pure cancel / advance-return math for events and sales orders.
///
/// Money model (registry `event-order-ledger` + `event-order-cancel`):
/// * Booking never writes the event total, advance or due to the customer
///   ledger — they live on the order. Display pending =
///   `ledger pending + remaining of open (not cancelled / not converted) orders`.
/// * Cancelling removes the order from [EventOrderMath.countsInBooks], so its
///   remaining drops out of display pending with **no** ledger write.
/// * The advance was also never a ledger row. Returning it must therefore be a
///   **ledger credit** (negative adjustment through the customer transaction
///   offline controller) equal to the refundable advance — otherwise the shop
///   keeps prepaid cash with no books trail. That credit does **not**
///   double-count with [EventOrderMath]: cancelled orders are skipped, so their
///   advance is no longer in dashboard Collected / dues.
/// * Forfeiture (cancel without refund) writes no ledger row; the advance
///   stays on the cancelled order for audit only.
abstract final class EventOrderCancelMath {
  static const double epsilon = 0.009;

  /// Converted bills and already-cancelled orders cannot be cancelled again.
  static bool canCancel(OrderStatus status) =>
      status != OrderStatus.cancelled &&
      status != OrderStatus.convertedToBill;

  static bool canCancelIndex(int statusIndex) {
    if (statusIndex < 0 || statusIndex >= OrderStatus.values.length) {
      return false;
    }
    return canCancel(OrderStatus.values[statusIndex]);
  }

  /// Advance still eligible to return (not already credited on a prior cancel).
  static double refundableAdvance({
    required double advanceAmount,
    double refundedAdvanceAmount = 0,
  }) {
    final left = advanceAmount - refundedAdvanceAmount;
    return left > epsilon ? left : 0.0;
  }

  /// Ledger pending delta when crediting a returned advance.
  /// Negative = customer credit (reduces what they owe). Zero when not
  /// refunding or nothing left to refund.
  static double ledgerCreditDelta({
    required double refundableAdvance,
    required bool refundAdvance,
  }) {
    if (!refundAdvance) return 0.0;
    return refundableAdvance > epsilon ? -refundableAdvance : 0.0;
  }

  /// Open due that leaves customer display pending when the order is cancelled.
  static double openDueRemoved(double remainingAmount) =>
      remainingAmount > epsilon ? remainingAmount : 0.0;

  /// Non-empty trimmed reason is required to cancel.
  static bool isReasonValid(String? reason) =>
      reason != null && reason.trim().isNotEmpty;

  /// Parse a Drift local row id from a domain [EventOrder.id] when possible.
  ///
  /// Domain ids are `local_<driftId>` for never-synced rows, or the Firestore
  /// server id once synced (`toDomain` prefers serverId). Returns null for a
  /// server UUID so callers can resolve via `getEventOrderByServerId` — never
  /// fall back to `0` (that silently cancelled nothing).
  static int? tryParseLocalId(String domainId) {
    if (domainId.startsWith('local_')) {
      return int.tryParse(domainId.substring(6));
    }
    return int.tryParse(domainId);
  }

  /// Refunds saved by older versions start with "Event"; the stored ledger
  /// entry stays as it is, only its text on screen changes.
  static String refundLabel(String description) => description.replaceFirst(
    RegExp('^Event cancel advance refund'),
    'Order cancel advance refund',
  );
}
