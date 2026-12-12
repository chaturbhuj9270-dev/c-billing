import 'package:c_billing/core/config/subscription_products.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Play yearly product id and Android package stay aligned with Functions', () {
    expect(SubscriptionProducts.yearlyProductId, 'cbilling_yearly');
    expect(SubscriptionProducts.androidPackageName, 'com.cbilling.app');
  });
}
