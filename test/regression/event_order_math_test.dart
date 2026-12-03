import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:c_billing/features/event_order/domain/entities/event_order.dart';
import 'package:c_billing/features/event_order/domain/entities/event_service_charge.dart';
import 'package:c_billing/features/event_order/domain/entities/order_item.dart';
import 'package:c_billing/features/event_order/domain/entities/sub_event.dart';
import 'package:c_billing/features/event_order/domain/utils/event_order_math.dart';

EventOrder _order({
  String id = 'o1',
  OrderType type = OrderType.event,
  OrderStatus status = OrderStatus.pending,
  double charges = 0,
  List<SubEvent> subEvents = const [],
  List<OrderItem> items = const [],
  List<EventServiceCharge> serviceCharges = const [],
  double? total,
  double advance = 0,
  DateTime? createdAt,
}) {
  final computedTotal = total ??
      EventOrderMath.computeTotalAmount(
        orderType: type,
        eventCharges: charges,
        subEvents: subEvents,
        items: items,
        serviceCharges: serviceCharges,
      );
  final created = createdAt ?? DateTime(2026, 11, 28, 10);
  return EventOrder(
    id: id,
    orderType: type,
    customerName: 'Cust',
    customerContact: '9999999999',
    orderName: 'Order $id',
    eventDate: DateTime(2026, 12, 20),
    subEvents: subEvents,
    items: items,
    eventCharges: charges,
    serviceCharges: serviceCharges,
    totalAmount: computedTotal,
    advanceAmount: advance,
    remainingAmount: computedTotal - advance,
    status: status,
    createdAt: created,
    updatedAt: created,
  );
}

OrderItem _item(String productId, int qty, double rate,
    {double discountPercent = 0}) {
  return OrderItem.fromProductData(
    id: 'i-$productId',
    productId: productId,
    productName: 'P $productId',
    quantity: qty,
    rate: rate,
    discountPercent: discountPercent,
  );
}

SubEvent _sub(double charges) => SubEvent(
  id: 's$charges',
  name: 'Haldi',
  date: DateTime(2026, 12, 19),
  charges: charges,
);

void main() {
  group('countsInBooks', () {
    test('cancelled and converted orders are out, the rest are in', () {
      expect(EventOrderMath.countsInBooks(OrderStatus.pending), isTrue);
      expect(EventOrderMath.countsInBooks(OrderStatus.confirmed), isTrue);
      expect(EventOrderMath.countsInBooks(OrderStatus.inProgress), isTrue);
      expect(EventOrderMath.countsInBooks(OrderStatus.delivered), isTrue);
      expect(EventOrderMath.countsInBooks(OrderStatus.cancelled), isFalse);
      expect(EventOrderMath.countsInBooks(OrderStatus.convertedToBill), isFalse);
    });

    test('integer status from the database follows the same rule', () {
      expect(
        EventOrderMath.countsInBooksIndex(OrderStatus.cancelled.index),
        isFalse,
      );
      expect(
        EventOrderMath.countsInBooksIndex(OrderStatus.convertedToBill.index),
        isFalse,
      );
      expect(EventOrderMath.countsInBooksIndex(0), isTrue);
      // An unknown value never hides money.
      expect(EventOrderMath.countsInBooksIndex(99), isTrue);
    });
  });

  group('summarize', () {
    test('booked, advance and due add up for active orders', () {
      final f = EventOrderMath.summarize([
        _order(id: 'a', charges: 10000, advance: 4000),
        _order(id: 'b', charges: 5000, advance: 5000),
      ]);
      expect(f.count, 2);
      expect(f.booked, 15000);
      expect(f.advance, 9000);
      expect(f.due, 6000);
      expect(f.booked - f.advance, f.due);
    });

    test('cancelled and converted orders are skipped', () {
      final f = EventOrderMath.summarize([
        _order(id: 'a', charges: 1000, advance: 100),
        _order(id: 'b', charges: 9000, status: OrderStatus.cancelled),
        _order(id: 'c', charges: 7000, status: OrderStatus.convertedToBill),
      ]);
      expect(f.count, 1);
      expect(f.booked, 1000);
      expect(f.advance, 100);
      expect(f.due, 900);
    });

    test('period uses the booking date so an order added today shows today', () {
      final today = DateTime(2026, 11, 28);
      final f = EventOrderMath.summarize(
        [
          _order(id: 'now', charges: 1000, createdAt: DateTime(2026, 11, 28, 9)),
          _order(id: 'old', charges: 4000, createdAt: DateTime(2026, 10, 1)),
        ],
        start: today,
        end: DateTime(2026, 11, 28, 23, 59, 59),
      );
      expect(f.count, 1);
      expect(f.booked, 1000);
    });

    test('no period means every active order counts', () {
      final f = EventOrderMath.summarize([
        _order(id: 'now', charges: 1000, createdAt: DateTime(2026, 11, 28)),
        _order(id: 'old', charges: 4000, createdAt: DateTime(2020, 1, 1)),
      ]);
      expect(f.booked, 5000);
    });

    test('empty list is all zero', () {
      final f = EventOrderMath.summarize(const []);
      expect(f.count, 0);
      expect(f.booked, 0);
      expect(f.profit, 0);
    });
  });

  group('profit', () {
    test('event service charges are margin', () {
      final p = EventOrderMath.profitOf(
        _order(charges: 2000, subEvents: [_sub(3000), _sub(1500)]),
      );
      expect(p, 6500);
    });

    test('products earn selling value minus purchase cost', () {
      final order = _order(
        type: OrderType.salesOrder,
        items: [_item('p1', 10, 100)], // revenue 1000
      );
      final p = EventOrderMath.profitOf(
        order,
        purchasePriceByProductId: const {'p1': 70}, // cost 700
      );
      expect(p, 300);
    });

    test('discount lowers the margin, tax is not revenue', () {
      final item = OrderItem.fromProductData(
        id: 'i',
        productId: 'p1',
        productName: 'P',
        quantity: 10,
        rate: 100,
        discountPercent: 10, // revenue 900
        cgstPercent: 9,
        sgstPercent: 9, // tax on top of the 900
      );
      final order = _order(type: OrderType.salesOrder, items: [item]);
      final p = EventOrderMath.profitOf(
        order,
        purchasePriceByProductId: const {'p1': 70}, // cost 700
      );
      expect(p, closeTo(200, 0.001));
    });

    test('an event that also sells products counts charges and product margin',
        () {
      final order = _order(
        charges: 5000,
        items: [_item('p1', 4, 250)], // revenue 1000
      );
      final p = EventOrderMath.profitOf(
        order,
        purchasePriceByProductId: const {'p1': 150}, // cost 600
      );
      expect(p, 5400);
    });

    test('unknown product cost counts as zero', () {
      final order = _order(
        type: OrderType.salesOrder,
        items: [_item('ghost', 2, 100)],
      );
      expect(EventOrderMath.profitOf(order), 200);
    });
  });

  group('DashboardSummary event profit', () {
    test('survives copyWith, json round trip and equality', () {
      final base = DashboardSummary(
        eventOrdersAmount: 15000,
        eventOrdersAdvance: 9000,
        eventOrdersPending: 6000,
        eventOrdersProfit: 4200,
        lastUpdated: DateTime(2026, 11, 28),
      );
      expect(base.copyWith().eventOrdersProfit, 4200);
      expect(base.copyWith(eventOrdersProfit: 1).eventOrdersProfit, 1);
      final back = DashboardSummary.fromJson(base.toJson());
      expect(back.eventOrdersProfit, 4200);
      expect(back.eventOrdersAmount, 15000);
      expect(back.eventOrdersAdvance, 9000);
      expect(back.eventOrdersPending, 6000);
      expect(
        base == base.copyWith(eventOrdersProfit: 9),
        isFalse,
        reason: 'event profit must be part of equality so the dashboard emits',
      );
    });

    test('an old cached summary without the field reads as zero', () {
      final json = DashboardSummary(
        lastUpdated: DateTime(2026, 11, 28),
      ).toJson()..remove('eventOrdersProfit');
      expect(DashboardSummary.fromJson(json).eventOrdersProfit, 0);
    });
  });
}
