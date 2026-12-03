/// Named other-service / labour / delivery line on an event or sales order.
///
/// Persisted as JSON on the order (`serviceChargesJson` / Firestore
/// `serviceCharges`), not as product items — stock / FIFO never sees these.
/// Same money shape as billing's [BillServiceCharge], kept local to event_order
/// so billing's sentinel-product-id path is not reused here.
class EventServiceCharge {
  final String id;
  final String description;
  final double amount;

  const EventServiceCharge({
    required this.id,
    required this.description,
    required this.amount,
  });

  bool get isValid => description.trim().isNotEmpty && amount > 0;

  Map<String, dynamic> toJson() => {
        'id': id,
        'description': description,
        'amount': amount,
      };

  factory EventServiceCharge.fromJson(Map<String, dynamic> json) {
    return EventServiceCharge(
      id: (json['id'] ?? '') as String,
      description: (json['description'] ?? json['productName'] ?? '') as String,
      amount: ((json['amount'] ?? json['subtotal'] ?? 0) as num).toDouble(),
    );
  }
}
