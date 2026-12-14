import 'package:c_billing/features/customer/domain/utils/bill_ledger_reference.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BillLedgerReference.descriptionMentionsBill', () {
    test('matches exact Bill #local_1 without matching local_10', () {
      expect(
        BillLedgerReference.descriptionMentionsBill(
          'Bill #local_1 · Bill Total: ₹100',
          'local_1',
        ),
        isTrue,
      );
      expect(
        BillLedgerReference.descriptionMentionsBill(
          'Bill #local_10 · Bill Total: ₹100',
          'local_1',
        ),
        isFalse,
      );
      expect(
        BillLedgerReference.descriptionMentionsBill(
          'Payment for Bill #local_1',
          'local_1',
        ),
        isTrue,
      );
      expect(
        BillLedgerReference.descriptionMentionsBill(
          'Payment for Bill #local_12',
          'local_1',
        ),
        isFalse,
      );
    });

    test('matches bare numeric key with word boundary', () {
      expect(
        BillLedgerReference.descriptionMentionsBill('Bill #5 pending', '5'),
        isTrue,
      );
      expect(
        BillLedgerReference.descriptionMentionsBill('Bill #50 pending', '5'),
        isFalse,
      );
    });
  });

  group('BillLedgerReference.referenceKeysFor', () {
    test('expands local_ and bare forms', () {
      expect(
        BillLedgerReference.referenceKeysFor('local_7'),
        {'local_7', '7'},
      );
      expect(
        BillLedgerReference.referenceKeysFor('7'),
        {'7', 'local_7'},
      );
    });
  });
}
