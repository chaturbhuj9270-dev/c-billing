import 'dart:io';

import 'package:c_billing/features/billing/domain/entities/bill_service_charge.dart';
import 'package:c_billing/features/event_order/domain/entities/order_item.dart';
import 'package:c_billing/features/event_order/domain/entities/sub_event.dart';
import 'package:c_billing/features/quotation/domain/entities/quotation.dart';
import 'package:c_billing/features/quotation/domain/quotation_math.dart';
import 'package:c_billing/features/quotation/domain/quotation_service_charges.dart';
import 'package:c_billing/features/quotation/offline/entities/quotation_entity.dart';
import 'package:flutter_test/flutter_test.dart';

OrderItem _item({
  required double subtotal,
  required double tax,
  double discount = 0,
}) {
  return OrderItem(
    id: 'i1',
    productId: 'p1',
    productName: 'Item',
    quantity: 1,
    rate: subtotal,
    discountAmount: discount,
    taxAmount: tax,
    subtotal: subtotal,
    total: subtotal - discount + tax,
  );
}

void main() {
  test('product quotation adds service charges after discount', () {
    final total = QuotationMath.total(
      type: QuotationType.product,
      subEvents: const [],
      items: [_item(subtotal: 100, tax: 18)],
      eventCharges: 0,
      discountAmount: 10,
      serviceCharges: const [
        BillServiceCharge(id: 's1', description: 'Labour', amount: 50),
      ],
    );
    // Taxable 100, discount 10, tax scaled to 16.2, plus labour 50.
    expect(total, closeTo(156.2, 0.001));
  });

  test('event quotation discount does not reduce service charges', () {
    final total = QuotationMath.total(
      type: QuotationType.event,
      subEvents: [
        SubEvent(
          id: 'e1',
          name: 'Hall',
          date: DateTime(2026, 12, 20),
          charges: 200,
        ),
      ],
      items: const [],
      eventCharges: 100,
      discountAmount: 50,
      serviceCharges: const [
        BillServiceCharge(id: 's1', description: 'Delivery', amount: 40),
      ],
    );
    expect(total, 290);
  });

  test('hybrid discount applies to products only, then services add on top', () {
    final total = QuotationMath.total(
      type: QuotationType.hybrid,
      subEvents: [
        SubEvent(
          id: 'e1',
          name: 'Stage',
          date: DateTime(2026, 12, 20),
          charges: 80,
        ),
      ],
      items: [_item(subtotal: 100, tax: 0)],
      eventCharges: 20,
      discountAmount: 10,
      serviceCharges: const [
        BillServiceCharge(id: 's1', description: 'Setup', amount: 25),
      ],
    );
    expect(total, 215);
  });

  test('service charges round-trip through local customData only', () {
    final now = DateTime(2026, 12, 20);
    final quotation = Quotation(
      id: 'local_1',
      quotationNumber: 'Q-1',
      quotationType: QuotationType.product,
      customerName: 'Asha',
      title: 'Kitchen quote',
      referenceDate: now,
      validUntil: now,
      totalAmount: 150,
      serviceCharges: const [
        BillServiceCharge(id: 's1', description: 'Installation', amount: 150),
      ],
      createdAt: now,
      updatedAt: now,
    );

    final entity = QuotationEntity.fromDomain(quotation, localId: 1);
    final restored = entity.toDomain();
    expect(restored.serviceCharges, hasLength(1));
    expect(restored.serviceCharges.first.description, 'Installation');
    expect(restored.serviceCharges.first.amount, 150);
    expect(
      QuotationServiceCharges.fromCustomData(restored.customData),
      hasLength(1),
    );
  });

  test('quotation save path stays offline and never posts ledger or stock', () {
    final controller = File(
      'lib/features/quotation/offline/controllers/quotation_offline_controller.dart',
    ).readAsStringSync();
    final screen = File(
      'lib/features/quotation/presentation/pages/quotation_screen.dart',
    ).readAsStringSync();

    expect(controller.contains('FirebaseFirestore'), isFalse);
    expect(controller.contains('cloud_firestore'), isFalse);
    expect(controller.contains('BillOfflineController'), isFalse);
    expect(controller.contains('CustomerTransaction'), isFalse);
    expect(controller.contains('StockLedger'), isFalse);
    expect(controller.contains('serviceCharges'), isTrue);
    expect(screen.contains('otherServiceCharges'), isTrue);
    expect(screen.contains('serviceCharges: _serviceCharges'), isTrue);
  });
}
