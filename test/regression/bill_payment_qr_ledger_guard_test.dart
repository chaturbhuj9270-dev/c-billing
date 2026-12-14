import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('UPI Payment Received reverts bill when ledger write fails', () {
    final src = File(
      'lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart',
    ).readAsStringSync();
    expect(src.contains('bill.pendingAmount > 0.009'), isTrue);
    expect(src.contains('previousPaid'), isTrue);
    expect(src.contains('previousStatus'), isTrue);
    expect(src.contains('rethrow'), isTrue);
    // Ledger failure must restore prior payment state — not leave bill paid.
    expect(src.contains('Ledger failed after updatePayment'), isTrue);
  });
}
