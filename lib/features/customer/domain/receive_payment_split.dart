/// An open event / sales order that still has money to collect.
class EventDueEntry {
  /// Identifies the order (local row id as text).
  final String key;
  final double remaining;

  const EventDueEntry({required this.key, required this.remaining});
}

/// The part of a received payment that settles one event / order.
class EventAllocation {
  final String key;
  final double amount;

  const EventAllocation({required this.key, required this.amount});
}

/// How one received payment is applied.
class ReceivePaymentPlan {
  /// Goes to the customer ledger as a payment (invoice balance).
  final double ledgerAmount;

  /// Raises the advance of these orders (their due drops by the same amount).
  final List<EventAllocation> eventAllocations;

  /// Part of the amount that nothing could take (more than is owed).
  final double unallocated;

  const ReceivePaymentPlan({
    required this.ledgerAmount,
    required this.eventAllocations,
    required this.unallocated,
  });

  double get eventAmount =>
      eventAllocations.fold(0.0, (total, a) => total + a.amount);
}

/// Splits a received payment between the customer ledger and open events.
///
/// A customer's pending = ledger pending + open event dues (registry features
/// `customer-ledger` and `event-order-ledger`). Collecting must therefore be
/// possible up to that total:
///  * the ledger part is written ONLY through the customer transaction offline
///    controller and never exceeds the ledger pending (the ledger is never driven below
///    zero);
///  * the rest settles open events oldest first by raising their advance. No
///    ledger row is written for that part: the event due is already inside the
///    customer's pending, so a ledger row would reduce it twice.
abstract final class ReceivePaymentSplit {
  static const double _epsilon = 0.009;

  static double _eventTotal(Iterable<EventDueEntry> dues) {
    var total = 0.0;
    for (final due in dues) {
      if (due.remaining > _epsilon) total += due.remaining;
    }
    return total;
  }

  /// Most that can be collected now: the customer's pending (never below 0).
  static double maxCollectable({
    required double ledgerPending,
    required Iterable<EventDueEntry> eventDues,
  }) {
    final total = ledgerPending + _eventTotal(eventDues);
    return total > _epsilon ? total : 0.0;
  }

  /// Applies [amount]: invoice balance first, then open events in the order
  /// given (pass them oldest first).
  static ReceivePaymentPlan plan({
    required double amount,
    required double ledgerPending,
    required Iterable<EventDueEntry> eventDues,
  }) {
    final dues = eventDues.toList();
    final ledgerCap = ledgerPending > _epsilon ? ledgerPending : 0.0;
    final ledgerAmount = amount < ledgerCap ? amount : ledgerCap;

    // A credit balance (negative ledger) first offsets what events are owed.
    final eventTotal = _eventTotal(dues);
    var eventCap = ledgerPending < 0 ? eventTotal + ledgerPending : eventTotal;
    if (eventCap < 0) eventCap = 0;

    var rest = amount - ledgerAmount;
    final allocations = <EventAllocation>[];
    for (final due in dues) {
      if (rest <= _epsilon || eventCap <= _epsilon) break;
      if (due.remaining <= _epsilon) continue;
      var part = due.remaining;
      if (part > rest) part = rest;
      if (part > eventCap) part = eventCap;
      allocations.add(EventAllocation(key: due.key, amount: part));
      rest -= part;
      eventCap -= part;
    }

    return ReceivePaymentPlan(
      ledgerAmount: ledgerAmount,
      eventAllocations: allocations,
      unallocated: rest > _epsilon ? rest : 0.0,
    );
  }
}
