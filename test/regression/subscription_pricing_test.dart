import 'package:c_billing/core/services/subscription_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SubscriptionPricing defaults', () {
    test('yearly offer is 7999 against list price 9999', () {
      const pricing = SubscriptionPricing.defaults;
      expect(pricing.offerEnabled, isTrue);
      expect(pricing.offerAmount, 7999);
      expect(pricing.amount, 9999);
      expect(pricing.payableAmount, 7999);
      expect(pricing.showOffer, isTrue);
      expect(pricing.priceLabel, '₹7,999');
      expect(pricing.originalPriceLabel, '₹9,999');
    });

    test('fromMap keeps explicit current prices', () {
      final pricing = SubscriptionPricing.fromMap({
        'amount': 9999,
        'offerAmount': 7999,
        'offerEnabled': true,
        'currency': 'INR',
        'durationDays': 365,
      });
      expect(pricing.payableAmount, 7999);
      expect(pricing.amount, 9999);
    });
  });
}
