import '../../billing/domain/entities/bill_service_charge.dart';
import '../../event_order/domain/entities/order_item.dart';
import '../../event_order/domain/entities/sub_event.dart';
import 'entities/quotation.dart';

/// Quotation totals. Mirrors the quotation screen and billing's rule that
/// other service charges are added after discount and are not GST-taxed.
///
/// Quotations never post to customer/supplier ledger, stock, or Firestore.
class QuotationMath {
  QuotationMath._();

  static double productsTaxable(List<OrderItem> items) => items.fold(
    0.0,
    (total, item) => total + (item.subtotal - item.discountAmount),
  );

  static double productsTax(List<OrderItem> items) =>
      items.fold(0.0, (total, item) => total + item.taxAmount);

  /// Product total after bill-level discount, with tax scaled to the
  /// discounted taxable base. Same formula the quotation screen already used.
  static double productsTotal(List<OrderItem> items, double discountAmount) {
    final taxable = productsTaxable(items);
    final discount = discountAmount.clamp(0.0, taxable);
    final afterDiscount = taxable - discount;
    final tax = taxable > 0
        ? productsTax(items) * (afterDiscount / taxable)
        : 0.0;
    return afterDiscount + tax;
  }

  static double eventsTotal({
    required double eventCharges,
    required List<SubEvent> subEvents,
  }) {
    return eventCharges +
        subEvents.fold(0.0, (total, event) => total + event.charges);
  }

  static double serviceChargesTotal(List<BillServiceCharge> charges) {
    return charges
        .where((charge) => charge.isValid)
        .fold(0.0, (total, charge) => total + charge.amount);
  }

  static double total({
    required QuotationType type,
    required List<SubEvent> subEvents,
    required List<OrderItem> items,
    required double eventCharges,
    required double discountAmount,
    List<BillServiceCharge> serviceCharges = const [],
  }) {
    final services = serviceChargesTotal(serviceCharges);
    final events = eventsTotal(eventCharges: eventCharges, subEvents: subEvents);

    late final double base;
    if (type == QuotationType.product) {
      base = productsTotal(items, discountAmount);
    } else if (type == QuotationType.event) {
      base = (events - discountAmount).clamp(0.0, double.infinity);
    } else {
      // Hybrid: discount applies to product lines only, matching the screen.
      base = events + productsTotal(items, discountAmount);
    }
    return (base + services).clamp(0.0, double.infinity);
  }
}
