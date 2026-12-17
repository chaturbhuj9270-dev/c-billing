// Regression guard: named other service charges on events / sales orders.
// Feature: event-order-service-charges.
import 'package:c_billing/features/event_order/domain/entities/event_order.dart';
import 'package:c_billing/features/event_order/domain/entities/event_service_charge.dart';
import 'package:c_billing/features/event_order/domain/entities/order_item.dart';
import 'package:c_billing/features/event_order/domain/entities/sub_event.dart';
import 'package:c_billing/features/event_order/domain/utils/event_order_math.dart';
import 'package:c_billing/features/event_order/data/services/event_order_pdf_service.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 3, 15);

EventServiceCharge _svc(String name, double amount) => EventServiceCharge(
      id: 'svc-$name',
      description: name,
      amount: amount,
    );

OrderItem _item() => OrderItem(
      id: 'i1',
      productId: 'p1',
      productName: 'Cake',
      quantity: 2,
      rate: 100,
      subtotal: 200,
      total: 200,
    );

void main() {
  group('EventServiceCharge', () {
    test('valid requires non-empty description and positive amount', () {
      expect(_svc('Labour', 500).isValid, isTrue);
      expect(const EventServiceCharge(id: 'x', description: ' ', amount: 10)
          .isValid, isFalse);
      expect(_svc('Labour', 0).isValid, isFalse);
    });

    test('json round trip keeps description and amount', () {
      final c = _svc('Delivery', 150.5);
      final back = EventServiceCharge.fromJson(c.toJson());
      expect(back.id, c.id);
      expect(back.description, 'Delivery');
      expect(back.amount, 150.5);
    });
  });

  group('EventOrderMath totals with service charges', () {
    test('event total includes eventCharges + subs + items + services', () {
      final total = EventOrderMath.computeTotalAmount(
        orderType: OrderType.event,
        eventCharges: 500,
        subEvents: [
          SubEvent(id: 's1', name: 'Haldi', date: _now, charges: 300),
        ],
        items: [_item()],
        serviceCharges: [_svc('Labour', 100), _svc('Delivery', 50)],
      );
      expect(total, 1150);
    });

    test('sales order total is items + services (not eventCharges)', () {
      final total = EventOrderMath.computeTotalAmount(
        orderType: OrderType.salesOrder,
        eventCharges: 9999,
        items: [_item()],
        serviceCharges: [_svc('Installation', 75)],
      );
      expect(total, 275);
    });

    test('charges-only order still raises total and remaining (model B display)', () {
      // UX allows booking with Other service charges and no products.
      final eventTotal = EventOrderMath.computeTotalAmount(
        orderType: OrderType.event,
        serviceCharges: [_svc('Labour', 400)],
      );
      expect(eventTotal, 400);
      expect(
        EventOrderMath.computeRemainingAmount(
          totalAmount: eventTotal,
          advanceAmount: 100,
        ),
        300,
      );

      final salesTotal = EventOrderMath.computeTotalAmount(
        orderType: OrderType.salesOrder,
        serviceCharges: [_svc('Delivery', 80)],
      );
      expect(salesTotal, 80);
    });

    test('invalid service lines are ignored in the sum', () {
      expect(
        EventOrderMath.serviceChargesTotal([
          _svc('Ok', 40),
          const EventServiceCharge(id: 'bad', description: '', amount: 99),
          _svc('Zero', 0),
        ]),
        40,
      );
    });

    test('profit treats other services as full margin on both types', () {
      final event = EventOrder(
        id: 'e1',
        orderType: OrderType.event,
        customerName: 'A',
        customerContact: '1',
        orderName: 'Wedding',
        eventDate: _now,
        eventCharges: 1000,
        serviceCharges: [_svc('Labour', 200)],
        totalAmount: 1200,
        remainingAmount: 1200,
        createdAt: _now,
        updatedAt: _now,
      );
      expect(EventOrderMath.profitOf(event), 1200);

      final sales = EventOrder(
        id: 'o1',
        orderType: OrderType.salesOrder,
        customerName: 'A',
        customerContact: '1',
        orderName: 'Order',
        eventDate: _now,
        items: [_item()],
        serviceCharges: [_svc('Delivery', 50)],
        totalAmount: 250,
        remainingAmount: 250,
        createdAt: _now,
        updatedAt: _now,
      );
      // item margin 200 (no purchase cost) + service 50
      expect(EventOrderMath.profitOf(sales), 250);
    });

    test('summarize due includes service charges baked into remaining', () {
      final total = EventOrderMath.computeTotalAmount(
        orderType: OrderType.event,
        eventCharges: 1000,
        serviceCharges: [_svc('Labour', 500)],
      );
      final order = EventOrder(
        id: 'e1',
        orderType: OrderType.event,
        customerName: 'A',
        customerContact: '1',
        orderName: 'X',
        eventDate: _now,
        eventCharges: 1000,
        serviceCharges: [_svc('Labour', 500)],
        totalAmount: total,
        advanceAmount: 400,
        remainingAmount: total - 400,
        createdAt: _now,
        updatedAt: _now,
      );
      final f = EventOrderMath.summarize([order]);
      expect(f.booked, 1500);
      expect(f.advance, 400);
      expect(f.due, 1100);
      expect(f.profit, 1500);
    });

    test('cancelled orders with services still drop out of books', () {
      final order = EventOrder(
        id: 'e1',
        orderType: OrderType.event,
        customerName: 'A',
        customerContact: '1',
        orderName: 'X',
        eventDate: _now,
        serviceCharges: [_svc('Labour', 500)],
        totalAmount: 500,
        remainingAmount: 500,
        status: OrderStatus.cancelled,
        cancellationReason: 'changed mind',
        createdAt: _now,
        updatedAt: _now,
      );
      final f = EventOrderMath.summarize([order]);
      expect(f.count, 0);
      expect(f.booked, 0);
      expect(f.due, 0);
    });
  });

  group('invoice mapping', () {
    test('POS print includes service lines in grand total and balance', () {
      final order = EventOrder(
        id: 'e1',
        orderType: OrderType.event,
        customerName: 'Asha',
        customerContact: '9999999999',
        orderName: 'Wedding',
        eventDate: _now,
        eventCharges: 500,
        subEvents: [
          SubEvent(id: 's1', name: 'Haldi', date: _now, charges: 300),
        ],
        serviceCharges: [_svc('Labour', 200)],
        totalAmount: 1000,
        advanceAmount: 250,
        remainingAmount: 750,
        createdAt: _now,
        updatedAt: _now,
      );
      final d = EventOrderPdfService().createPrintData(order);
      expect(d.grandTotal, 1000);
      expect(d.pendingAmount, 750);
      expect(d.items.any((i) => i.name == 'Labour' && i.amount == 200), isTrue);
      expect(d.items.fold<double>(0, (t, i) => t + i.amount), 1000);
    });

    test('sales order invoice adds services on top of products', () {
      final order = EventOrder(
        id: 'o1',
        orderType: OrderType.salesOrder,
        customerName: 'A',
        customerContact: '1',
        orderName: 'Order 1',
        eventDate: _now,
        items: [_item()],
        serviceCharges: [_svc('Delivery', 30)],
        totalAmount: 230,
        remainingAmount: 230,
        createdAt: _now,
        updatedAt: _now,
      );
      final d = EventOrderPdfService().createPrintData(order);
      expect(d.grandTotal, 230);
      expect(d.numberLabel, 'Order');
      expect(d.items.length, 2);
    });
  });
}
