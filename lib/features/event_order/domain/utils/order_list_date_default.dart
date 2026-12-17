import '../entities/event_order.dart';

/// Date-chip preset for the orders list (maps to [DateFilter] in the UI).
enum OrderListDatePreset {
  all,
  today,
}

/// Pure default for the orders-list date chip by type filter.
///
/// Event bookings open on Today; All + Sales orders open on All dates.
class OrderListDateDefault {
  static OrderListDatePreset forFilter(OrderType? filter) {
    if (filter == OrderType.event) return OrderListDatePreset.today;
    return OrderListDatePreset.all;
  }
}
