import 'package:flutter_test/flutter_test.dart';

import 'package:c_billing/features/customer/domain/utils/adjusted_amount_sync.dart';

void main() {
  group('AdjustedAmountSync', () {
    test('toServerAmount preserves positive orphanPaid reverse', () {
      expect(AdjustedAmountSync.toServerAmount(250), 250);
    });

    test('toServerAmount preserves negative credit / refund', () {
      expect(AdjustedAmountSync.toServerAmount(-100), -100);
    });

    test('fromServer preserves signed positive when amountIsSigned', () {
      expect(
        AdjustedAmountSync.fromServer(serverAmount: 250, amountIsSigned: true),
        250,
      );
    });

    test('fromServer preserves signed negative refund when amountIsSigned', () {
      expect(
        AdjustedAmountSync.fromServer(serverAmount: -80, amountIsSigned: true),
        -80,
      );
    });

    test('fromServer legacy positive magnitude becomes credit', () {
      expect(
        AdjustedAmountSync.fromServer(serverAmount: 100, amountIsSigned: false),
        -100,
      );
    });

    test('fromServer legacy already-negative stays credit', () {
      expect(
        AdjustedAmountSync.fromServer(serverAmount: -40, amountIsSigned: false),
        -40,
      );
    });

    test('twinMatchAmount matches signed positive for orphanPaid', () {
      expect(
        AdjustedAmountSync.twinMatchAmount(
          serverAmount: 250,
          amountIsSigned: true,
        ),
        250,
      );
    });

    test('twinMatchAmount matches legacy credit magnitude to local negative', () {
      expect(
        AdjustedAmountSync.twinMatchAmount(
          serverAmount: 100,
          amountIsSigned: false,
        ),
        -100,
      );
    });

    test('readAmountIsSigned requires explicit true', () {
      expect(AdjustedAmountSync.readAmountIsSigned({}), isFalse);
      expect(
        AdjustedAmountSync.readAmountIsSigned({'amountIsSigned': false}),
        isFalse,
      );
      expect(
        AdjustedAmountSync.readAmountIsSigned({'amountIsSigned': true}),
        isTrue,
      );
    });
  });
}
