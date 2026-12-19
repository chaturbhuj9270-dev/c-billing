import 'dart:io';

import 'package:c_billing/features/purchase_return/domain/utils/return_cart_checkout.dart';
import 'package:c_billing/features/purchase_return/domain/utils/return_cart_line.dart';
import 'package:c_billing/features/purchase_return/domain/utils/return_cart_totals.dart';
import 'package:flutter_test/flutter_test.dart';

ReturnCartLine _line({
  required double qty,
  required double rate,
  required double amount,
  double available = 100,
}) {
  return ReturnCartLine(
    id: 't',
    productId: 'p1',
    productName: 'Item',
    batchId: 'b1',
    localBatchId: 1,
    quantity: qty,
    availableQty: available,
    rate: rate,
    amount: amount,
  );
}

void main() {
  group('ReturnCartTotals', () {
    test('return total sums line amounts', () {
      expect(
        ReturnCartTotals.returnTotal([
          _line(qty: 1, rate: 10, amount: 100),
          _line(qty: 2, rate: 5, amount: 50.5),
        ]),
        closeTo(150.5, 0.001),
      );
    });

    test('session return credit is 0 when cart empty', () {
      expect(
        ReturnCartTotals.sessionReturnCredit(
          returnGrandTotal: 4000,
          cartHasLines: false,
        ),
        0,
      );
      expect(
        ReturnCartTotals.sessionReturnCredit(
          returnGrandTotal: 500,
          cartHasLines: true,
        ),
        500,
      );
    });

    test('max ledger credit is min(return, pending)', () {
      expect(
        ReturnCartTotals.maxLedgerCredit(
          returnGrandTotal: 1000,
          pendingPayable: 400,
        ),
        400,
      );
      expect(
        ReturnCartTotals.maxLedgerCredit(
          returnGrandTotal: 200,
          pendingPayable: 4000,
        ),
        200,
      );
    });

    test('clamp return qty never exceeds available', () {
      expect(
        ReturnCartTotals.clampReturnQty(requested: 50, availableQty: 10),
        10,
      );
      expect(
        ReturnCartTotals.clampReturnQty(requested: 0, availableQty: 10),
        0,
      );
      expect(
        ReturnCartTotals.clampReturnQty(requested: 5, availableQty: 10),
        5,
      );
    });

    test('exclusive line amount is qty × rate with no GST add-on', () {
      expect(
        ReturnCartTotals.exclusiveLineAmount(
          quantity: 10,
          purchasePrice: 2500,
        ),
        25000,
      );
      expect(
        ReturnCartTotals.exclusiveLineAmount(
          quantity: 10,
          purchasePrice: 2500,
        ),
        isNot(29500),
      );
      expect(
        ReturnCartTotals.exclusiveLineAmount(quantity: 0, purchasePrice: 100),
        0,
      );
    });
  });

  group('ReturnCartCheckout order', () {
    test('ledger credit must follow processReturn', () {
      expect(
        ReturnCartCheckout.creditAfterProcessReturn([
          'processReturn',
          'addPurchaseReturnCreditTransaction',
        ]),
        isTrue,
      );
      expect(
        ReturnCartCheckout.creditAfterProcessReturn(['processReturn']),
        isTrue,
      );
      expect(
        ReturnCartCheckout.creditAfterProcessReturn([
          'addPurchaseReturnCreditTransaction',
          'processReturn',
        ]),
        isFalse,
      );
    });
  });

  group('wiring', () {
    test('return cart session commits processReturn then optional credit', () {
      final src = File(
        'lib/features/purchase_return/presentation/pages/'
        'return_cart_session_page.dart',
      ).readAsStringSync();
      expect(src.contains('processReturn'), isTrue);
      expect(src.contains('addPurchaseReturnCreditTransaction'), isTrue);
      expect(src.contains('_buildGlassyAddFab'), isTrue);
      expect(
        src.contains('CustomerTransactionOfflineController'),
        isFalse,
      );
      expect(src.contains('Timer.periodic'), isFalse);
    });

    test('purchase return screen launches supplier pick then cart', () {
      final src = File(
        'lib/features/purchase_return/presentation/pages/'
        'purchase_return_screen.dart',
      ).readAsStringSync();
      expect(src.contains('PurchaseSupplierPickSheet'), isTrue);
      expect(src.contains('ReturnCartSessionPage'), isTrue);
      expect(src.contains('GlassIconFab'), isTrue);
      // Start return is FAB-only — not an in-body AppPillButton.
      final newTabStart = src.indexOf('Widget _buildNewReturnTab');
      final newTabEnd = src.indexOf('Widget _buildHistoryTab');
      expect(newTabStart, greaterThanOrEqualTo(0));
      expect(newTabEnd, greaterThan(newTabStart));
      expect(
        src.substring(newTabStart, newTabEnd).contains('AppPillButton'),
        isFalse,
      );
    });

    test('return history does not loop on product/purchase LiveSync', () {
      final src = File(
        'lib/features/purchase_return/presentation/pages/'
        'purchase_return_screen.dart',
      ).readAsStringSync();
      expect(src.contains('onPurchaseReturnChanged'), isTrue);
      expect(src.contains('onProductChanged'), isFalse);
      expect(src.contains('onPurchaseChanged'), isFalse);
      expect(src.contains('silent: _historyLoadedOnce'), isTrue);
      expect(src.contains('_historyLoadInFlight'), isTrue);
    });

    test('supplier ledger has purchaseReturnCredit writer', () {
      final entity = File(
        'lib/features/supplier/offline/entities/'
        'supplier_transaction_entity.dart',
      ).readAsStringSync();
      final ctrl = File(
        'lib/features/supplier/offline/controllers/'
        'supplier_transaction_offline_controller.dart',
      ).readAsStringSync();
      expect(entity.contains('purchaseReturnCredit'), isTrue);
      expect(ctrl.contains('addPurchaseReturnCreditTransaction'), isTrue);
    });
  });
}
