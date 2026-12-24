import '../entities/event_order.dart';
import '../entities/event_service_charge.dart';
import '../entities/order_item.dart';
import '../entities/sub_event.dart';

/// Booked / advance / due / profit for a set of events and sales orders.
class EventOrderFigures {
  /// Active (not cancelled, not converted to a bill) orders counted.
  final int count;

  /// Total booked value (event charges + sub events + products + other services).
  final double booked;

  /// Advance money already received on those orders.
  final double advance;

  /// Still to collect on those orders (booked - advance).
  final double due;

  /// Service charges plus product margin of those orders.
  final double profit;

  const EventOrderFigures({
    this.count = 0,
    this.booked = 0,
    this.advance = 0,
    this.due = 0,
    this.profit = 0,
  });

  static const empty = EventOrderFigures();
}

/// Pure calculations for events and sales orders. No database or Firebase.
///
/// Money model (registry feature `event-order-ledger`): a customer's pending is
/// `ledger pending + due of open events/orders`. The event's total, advance and
/// due live on the order itself, so they are NOT written as customer ledger rows
/// (that would count the same money twice and break across devices). Anything a
/// customer pays later is a normal ledger payment. Cancelling drops the due via
/// [countsInBooks]; returning a prepaid advance is a separate ledger credit
/// (see `EventOrderCancelMath`) so it never double-counts with these figures.
abstract final class EventOrderMath {
  /// A cancelled order never happened; a converted order is already a bill and
  /// is counted in sales there. Neither belongs in event figures or dues.
  static bool countsInBooks(OrderStatus status) =>
      status != OrderStatus.cancelled && status != OrderStatus.convertedToBill;

  /// Same rule for the integer status stored in the local database.
  static bool countsInBooksIndex(int statusIndex) {
    if (statusIndex < 0 || statusIndex >= OrderStatus.values.length) {
      return true;
    }
    return countsInBooks(OrderStatus.values[statusIndex]);
  }

  /// Sum of valid named other-service charges on an order.
  static double serviceChargesTotal(
    Iterable<EventServiceCharge> charges,
  ) =>
      charges.fold(0.0, (total, c) => total + (c.isValid ? c.amount : 0.0));

  /// Type to store: [computeTotalAmount] and [profitOf] count order charges and
  /// schedule items only for [OrderType.event], so an order with either is
  /// saved as one. A saved event booking never changes back.
  static OrderType storedTypeFor({
    required bool savedAsEvent,
    required double eventCharges,
    required List<SubEvent> subEvents,
  }) => savedAsEvent || eventCharges > 0 || subEvents.isNotEmpty
      ? OrderType.event
      : OrderType.salesOrder;

  /// Order total used for due / dashboard / customer pending.
  ///
  /// Events: event charges + sub-events + products + other services.
  /// Sales orders: products + other services (eventCharges stays event-only).
  static double computeTotalAmount({
    required OrderType orderType,
    double eventCharges = 0.0,
    List<SubEvent> subEvents = const [],
    List<OrderItem> items = const [],
    List<EventServiceCharge> serviceCharges = const [],
  }) {
    final products = items.fold(0.0, (total, e) => total + e.total);
    final services = serviceChargesTotal(serviceCharges);
    if (orderType == OrderType.event) {
      final subs = subEvents.fold(0.0, (total, e) => total + e.charges);
      return eventCharges + subs + products + services;
    }
    return products + services;
  }

  /// Advance must never exceed the order total (tiny float epsilon allowed).
  static bool isAdvanceWithinTotal({
    required double advanceAmount,
    required double totalAmount,
  }) {
    if (advanceAmount < -0.009) return false;
    return advanceAmount <= totalAmount + 0.009;
  }

  /// Caps advance to `[0, totalAmount]` so due never goes negative.
  static double clampAdvanceAmount({
    required double advanceAmount,
    required double totalAmount,
  }) {
    if (totalAmount <= 0) return 0.0;
    if (advanceAmount <= 0) return 0.0;
    return advanceAmount > totalAmount ? totalAmount : advanceAmount;
  }

  /// Due after applying a capped advance (`total - advance`).
  static double computeRemainingAmount({
    required double totalAmount,
    required double advanceAmount,
  }) {
    final advance = clampAdvanceAmount(
      advanceAmount: advanceAmount,
      totalAmount: totalAmount,
    );
    return totalAmount - advance;
  }

  /// Positive money slots for the View QR chooser (advance / due / total).
  ///
  /// Returns kind labels only — amounts are read from the order. Empty when
  /// the order has nothing to collect or show.
  static List<String> qrAmountKinds({
    required double totalAmount,
    required double advanceAmount,
    required double remainingAmount,
  }) {
    final kinds = <String>[];
    if (advanceAmount > 0.009) kinds.add('advance');
    if (remainingAmount > 0.009) kinds.add('pending');
    if (totalAmount > 0.009) kinds.add('total');
    return kinds;
  }

  /// Profit of one order.
  ///
  /// Service revenue (event charges + sub events + other named services) is
  /// all margin. Products earn their selling value (after discount, before
  /// tax) minus the purchase cost. [purchasePriceByProductId] maps a product
  /// id (server id or `local_<id>`) to its purchase price; an unknown product
  /// has cost 0.
  static double profitOf(
    EventOrder order, {
    Map<String, double> purchasePriceByProductId = const {},
  }) {
    var profit = 0.0;
    if (order.orderType == OrderType.event) {
      profit += order.eventCharges;
      for (final subEvent in order.subEvents) {
        profit += subEvent.charges;
      }
    }
    profit += serviceChargesTotal(order.serviceCharges);
    for (final item in order.items) {
      final revenue = item.subtotal - item.discountAmount;
      final cost =
          (purchasePriceByProductId[item.productId] ?? 0.0) * item.quantity;
      profit += revenue - cost;
    }
    return profit;
  }

  /// Totals over [orders] booked inside [start]..[end] (by `createdAt`, so an
  /// order added today shows today). Null bounds mean unbounded. Cancelled and
  /// converted orders are skipped.
  static EventOrderFigures summarize(
    Iterable<EventOrder> orders, {
    DateTime? start,
    DateTime? end,
    Map<String, double> purchasePriceByProductId = const {},
  }) {
    var count = 0;
    var booked = 0.0;
    var advance = 0.0;
    var due = 0.0;
    var profit = 0.0;
    for (final order in orders) {
      if (!countsInBooks(order.status)) continue;
      if (start != null && order.createdAt.isBefore(start)) continue;
      if (end != null && order.createdAt.isAfter(end)) continue;
      count++;
      booked += order.totalAmount;
      advance += order.advanceAmount;
      due += order.remainingAmount;
      profit += profitOf(
        order,
        purchasePriceByProductId: purchasePriceByProductId,
      );
    }
    return EventOrderFigures(
      count: count,
      booked: booked,
      advance: advance,
      due: due,
      profit: profit,
    );
  }
}
