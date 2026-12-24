// Event and order are the same thing: the user sees only orders, and bookings
// saved earlier as an event keep their money. Feature: orders-module-branding.
import 'dart:io';

import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/localization/english.dart';
import 'package:c_billing/features/event_order/data/services/event_order_pdf_service.dart';
import 'package:c_billing/features/event_order/domain/entities/event_order.dart';
import 'package:c_billing/features/event_order/domain/entities/event_service_charge.dart';
import 'package:c_billing/features/event_order/domain/entities/sub_event.dart';
import 'package:c_billing/features/event_order/domain/utils/event_order_cancel_math.dart';
import 'package:c_billing/features/event_order/domain/utils/event_order_math.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 12, 24);

EventOrder _booking(OrderType type) => EventOrder(
  id: 'local_1',
  orderType: type,
  customerName: 'Asha',
  customerContact: '9',
  orderName: 'Decoration',
  eventDate: _now,
  subEvents: [SubEvent(id: 's', name: 'Setup', date: _now, charges: 300)],
  eventCharges: 500,
  serviceCharges: const [
    EventServiceCharge(id: 'c', description: 'Transport', amount: 200),
  ],
  totalAmount: 1000,
  advanceAmount: 400,
  remainingAmount: 600,
  createdAt: _now,
  updatedAt: _now,
);

/// Text a user can read: string literals, without interpolations, log lines,
/// imports, keys and ids.
Iterable<String> _visibleTexts(String source) sync* {
  for (final line in source.split('\n')) {
    final code = line.trimLeft();
    if (code.startsWith('//') || code.startsWith('import ')) continue;
    if (code.contains('debugPrint')) continue;
    for (final m in RegExp(r"'((?:[^'\\]|\\.)*)'").allMatches(line)) {
      final text = m[1]!.replaceAll(RegExp(r'\$\{[^}]*\}|\$\w+'), '');
      // Log lines continue as '[Tag] ...'; ids and keys have no capital/space.
      if (text.startsWith('[')) continue;
      if (RegExp(r'^[a-z][A-Za-z_]*$').hasMatch(text)) continue;
      yield text;
    }
  }
}

void main() {
  test('no screen, print or message says event', () {
    final word = RegExp(
      r'\bevents?\b|sub-?events?\b|कार्यक्रम|इव्हेंट|इवेंट',
      caseSensitive: false,
    );
    final found = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      if (file.path.endsWith('.g.dart')) continue;
      for (final text in _visibleTexts(file.readAsStringSync())) {
        if (word.hasMatch(text)) found.add('${file.path}: $text');
      }
    }
    // Written by older versions; only recognised here, never shown.
    found.removeWhere((f) => f.endsWith('^Event cancel advance refund'));
    // Startup log only.
    found.removeWhere((f) => f.contains('Events/Orders: '));
    expect(found, isEmpty);
  });

  test('one order wording in every language', () {
    expect(EnglishLocalization.orders, 'Orders');
    expect(EnglishLocalization.newOrder, 'New Order');
    expect(EnglishLocalization.upcomingEvents, 'Upcoming orders');
    for (final language in ['English', 'Hindi', 'Marathi']) {
      final l10n = AppLocalizations.of(language);
      expect(l10n.orders, isNotEmpty);
      expect(l10n.subEvents, isNotEmpty);
      expect(l10n.eventOrderDate, isNotEmpty);
    }
  });

  group('money of bookings saved as an event', () {
    test('total, advance, due and profit stay the same', () {
      final old = _booking(OrderType.event);
      final total = EventOrderMath.computeTotalAmount(
        orderType: old.orderType,
        eventCharges: old.eventCharges,
        subEvents: old.subEvents,
        serviceCharges: old.serviceCharges,
      );
      expect(total, 1000);
      final figures = EventOrderMath.summarize([old]);
      expect(figures.booked, 1000);
      expect(figures.advance, 400);
      expect(figures.due, 600);
      expect(figures.profit, 1000);
    });

    test('the type matters, so saving must not change it', () {
      final asSales = _booking(OrderType.salesOrder);
      expect(
        EventOrderMath.computeTotalAmount(
          orderType: asSales.orderType,
          eventCharges: asSales.eventCharges,
          subEvents: asSales.subEvents,
          serviceCharges: asSales.serviceCharges,
        ),
        200,
      );
      final form = File(
        'lib/features/event_order/presentation/pages/event_order_screen.dart',
      ).readAsStringSync();
      expect(
        form,
        contains('_savedAsEvent = order.orderType == OrderType.event;'),
      );
      OrderType stored({bool old = false, double charges = 0, int items = 0}) =>
          EventOrderMath.storedTypeFor(
            savedAsEvent: old,
            eventCharges: charges,
            subEvents: List.filled(items, asSales.subEvents.first),
          );
      expect(stored(), OrderType.salesOrder);
      expect(stored(charges: 1), OrderType.event);
      expect(stored(items: 1), OrderType.event);
      expect(stored(old: true), OrderType.event);
    });

    test('stored numbers of the types never move', () {
      expect(OrderType.event.index, 0);
      expect(OrderType.salesOrder.index, 1);
    });

    test('prints as an order with every charge', () {
      final d = EventOrderPdfService().createPrintData(
        _booking(OrderType.event),
      );
      expect(d.documentHeaderTitle, 'ORDER INVOICE');
      expect(d.items.map((i) => i.name).first, 'Order Charges');
      expect(d.grandTotal, 1000);
      expect(d.pendingAmount, 600);
    });
  });

  test('an old refund entry reads as an order, bills are left alone', () {
    expect(
      EventOrderCancelMath.refundLabel('Event cancel advance refund: A — B'),
      'Order cancel advance refund: A — B',
    );
    expect(EventOrderCancelMath.refundLabel('Bill Event Co'), 'Bill Event Co');
  });
}
