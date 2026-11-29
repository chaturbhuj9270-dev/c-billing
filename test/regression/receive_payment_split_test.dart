import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/features/customer/domain/receive_payment_split.dart';

EventDueEntry _due(String key, double remaining) =>
    EventDueEntry(key: key, remaining: remaining);

void main() {
  group('maxCollectable', () {
    test('screenshot case: no invoice balance, event due 4550 is collectable', () {
      expect(
        ReceivePaymentSplit.maxCollectable(
          ledgerPending: 0,
          eventDues: [_due('1', 4550)],
        ),
        4550,
      );
    });

    test('invoice balance and event dues add up', () {
      expect(
        ReceivePaymentSplit.maxCollectable(
          ledgerPending: 1000,
          eventDues: [_due('1', 4550), _due('2', 250)],
        ),
        5800,
      );
    });

    test('a credit balance offsets event dues', () {
      expect(
        ReceivePaymentSplit.maxCollectable(
          ledgerPending: -500,
          eventDues: [_due('1', 4550)],
        ),
        4050,
      );
    });

    test('nothing owed means nothing to collect, never negative', () {
      expect(
        ReceivePaymentSplit.maxCollectable(ledgerPending: 0, eventDues: []),
        0,
      );
      expect(
        ReceivePaymentSplit.maxCollectable(
          ledgerPending: -300,
          eventDues: [_due('1', 100)],
        ),
        0,
      );
    });

    test('an overpaid event (negative remaining) never reduces what is owed', () {
      expect(
        ReceivePaymentSplit.maxCollectable(
          ledgerPending: 200,
          eventDues: [_due('1', -50)],
        ),
        200,
      );
    });
  });

  group('plan', () {
    test('event-only customer: whole payment settles the event, no ledger row', () {
      final plan = ReceivePaymentSplit.plan(
        amount: 4550,
        ledgerPending: 0,
        eventDues: [_due('1', 4550)],
      );
      expect(plan.ledgerAmount, 0);
      expect(plan.eventAllocations.length, 1);
      expect(plan.eventAllocations.single.key, '1');
      expect(plan.eventAllocations.single.amount, 4550);
      expect(plan.unallocated, 0);
    });

    test('partial payment on an event leaves the rest due', () {
      final plan = ReceivePaymentSplit.plan(
        amount: 1000,
        ledgerPending: 0,
        eventDues: [_due('1', 4550)],
      );
      expect(plan.eventAmount, 1000);
      expect(4550 - plan.eventAmount, 3550);
    });

    test('invoice balance is settled first, the rest goes to events oldest first', () {
      final plan = ReceivePaymentSplit.plan(
        amount: 3000,
        ledgerPending: 1000,
        eventDues: [_due('old', 1500), _due('new', 4000)],
      );
      expect(plan.ledgerAmount, 1000);
      expect(plan.eventAllocations.map((a) => a.key), ['old', 'new']);
      expect(plan.eventAllocations[0].amount, 1500);
      expect(plan.eventAllocations[1].amount, 500);
      expect(plan.unallocated, 0);
    });

    test('a payment within the invoice balance never touches events', () {
      final plan = ReceivePaymentSplit.plan(
        amount: 400,
        ledgerPending: 1000,
        eventDues: [_due('1', 4550)],
      );
      expect(plan.ledgerAmount, 400);
      expect(plan.eventAllocations, isEmpty);
    });

    test('the ledger part never exceeds the ledger pending (never below zero)', () {
      final plan = ReceivePaymentSplit.plan(
        amount: 5000,
        ledgerPending: 1000,
        eventDues: [_due('1', 4550)],
      );
      expect(plan.ledgerAmount, 1000);
      expect(plan.eventAmount, 4000);
    });

    test('the parts always add up to the amount when it is within what is owed', () {
      for (final amount in [1.0, 999.5, 1000.0, 2500.0, 5550.0]) {
        final plan = ReceivePaymentSplit.plan(
          amount: amount,
          ledgerPending: 1000,
          eventDues: [_due('a', 3000), _due('b', 1550)],
        );
        expect(
          plan.ledgerAmount + plan.eventAmount + plan.unallocated,
          closeTo(amount, 0.001),
        );
        expect(plan.unallocated, 0);
      }
    });

    test('more than owed leaves an unallocated remainder, never over-settles', () {
      final plan = ReceivePaymentSplit.plan(
        amount: 6000,
        ledgerPending: 0,
        eventDues: [_due('1', 4550)],
      );
      expect(plan.eventAmount, 4550);
      expect(plan.unallocated, 1450);
    });

    test('a credit balance reduces what events can take', () {
      final plan = ReceivePaymentSplit.plan(
        amount: 4050,
        ledgerPending: -500,
        eventDues: [_due('1', 4550)],
      );
      expect(plan.ledgerAmount, 0);
      expect(plan.eventAmount, 4050);
      expect(plan.unallocated, 0);
    });

    test('events that are already fully paid are skipped', () {
      final plan = ReceivePaymentSplit.plan(
        amount: 100,
        ledgerPending: 0,
        eventDues: [_due('paid', 0), _due('open', 300)],
      );
      expect(plan.eventAllocations.map((a) => a.key), ['open']);
      expect(plan.eventAmount, 100);
    });
  });
}
