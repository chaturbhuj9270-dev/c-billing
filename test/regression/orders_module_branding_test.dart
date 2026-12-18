import 'package:c_billing/core/localization/english.dart';
import 'package:c_billing/core/localization/hindi.dart';
import 'package:c_billing/core/localization/marathi.dart';
import 'package:c_billing/features/event_order/domain/entities/event_order.dart';
import 'package:c_billing/features/event_order/domain/utils/order_list_date_default.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('OrderListDateDefault', () {
    test('Event bookings default to Today', () {
      expect(
        OrderListDateDefault.forFilter(OrderType.event),
        OrderListDatePreset.today,
      );
    });

    test('All and Sales orders default to All dates', () {
      expect(
        OrderListDateDefault.forFilter(null),
        OrderListDatePreset.all,
      );
      expect(
        OrderListDateDefault.forFilter(OrderType.salesOrder),
        OrderListDatePreset.all,
      );
    });
  });

  group('Orders module copy anchors', () {
    test('English chrome is Orders-centric with dual type labels', () {
      expect(EnglishLocalization.orders, 'Orders');
      expect(EnglishLocalization.eventsAndOrders, 'Orders');
      expect(EnglishLocalization.eventBooking, 'Event booking');
      expect(EnglishLocalization.eventBookings, 'Event bookings');
      expect(EnglishLocalization.newEvent, 'Event booking');
      expect(EnglishLocalization.editEvent, 'Edit Event booking');
      expect(EnglishLocalization.newOrder, 'New Order');
      expect(EnglishLocalization.editOrder, 'Edit Order');
      expect(EnglishLocalization.salesOrder, 'Sales order');
      expect(EnglishLocalization.salesOrders, 'Sales orders');
      expect(EnglishLocalization.searchEventsOrOrders, 'Search orders...');
      expect(EnglishLocalization.upcomingEvents, 'Upcoming orders');
      expect(EnglishLocalization.manageYourEventsAndOrders, 'Manage your orders');
      expect(EnglishLocalization.noOrdersFound, 'No orders found');
      // Keep Events usable for non-module contexts (e.g. quotation event type).
      expect(EnglishLocalization.events, 'Events');
    });

    test('Hindi and Marathi expose eventBookings and orders keys', () {
      expect(HindiLocalization.eventBookings, isNotEmpty);
      expect(HindiLocalization.eventBooking, isNotEmpty);
      expect(HindiLocalization.newEvent, isNotEmpty);
      expect(HindiLocalization.editEvent, isNotEmpty);
      expect(HindiLocalization.orders, isNotEmpty);
      expect(HindiLocalization.searchEventsOrOrders, isNotEmpty);
      expect(MarathiLocalization.eventBookings, isNotEmpty);
      expect(MarathiLocalization.eventBooking, isNotEmpty);
      expect(MarathiLocalization.newEvent, isNotEmpty);
      expect(MarathiLocalization.editEvent, isNotEmpty);
      expect(MarathiLocalization.orders, isNotEmpty);
      expect(MarathiLocalization.searchEventsOrOrders, isNotEmpty);
    });
  });
}
