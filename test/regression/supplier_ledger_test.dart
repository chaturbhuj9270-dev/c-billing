import 'package:c_billing/features/supplier/domain/utils/supplier_ledger_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:io';

void main() {
  group('SupplierLedgerMath', () {
    test('purchase raises payable; payment lowers it', () {
      expect(SupplierLedgerMath.afterPurchase(100, 50), 150);
      expect(SupplierLedgerMath.afterPayment(150, 40), 110);
    });

    test('payment cannot exceed pending or be zero', () {
      expect(
        SupplierLedgerMath.canRecordPayment(
          pendingPayable: 100,
          paymentAmount: 100,
        ),
        isTrue,
      );
      expect(
        SupplierLedgerMath.canRecordPayment(
          pendingPayable: 100,
          paymentAmount: 100.01,
        ),
        isFalse,
      );
      expect(
        SupplierLedgerMath.canRecordPayment(
          pendingPayable: 100,
          paymentAmount: 0,
        ),
        isFalse,
      );
    });

    test('one invoice reference posts once (bulk-purchase-ready)', () {
      expect(
        SupplierLedgerMath.shouldPostPurchase(
          existingPurchaseReferenceIds: const {'local_1', 'inv-9'},
          invoiceReferenceId: 'local_2',
        ),
        isTrue,
      );
      expect(
        SupplierLedgerMath.shouldPostPurchase(
          existingPurchaseReferenceIds: const {'local_1'},
          invoiceReferenceId: 'local_1',
        ),
        isFalse,
      );
      expect(
        SupplierLedgerMath.shouldPostPurchase(
          existingPurchaseReferenceIds: const {},
          invoiceReferenceId: '',
        ),
        isFalse,
      );
      expect(
        SupplierLedgerMath.bulkInvoiceReference(' batch-42 '),
        'batch-42',
      );
      expect(
        SupplierLedgerMath.purchaseLineReference(7),
        'local_7',
      );
      expect(
        SupplierLedgerMath.purchaseLineReference(7, serverId: 'abc'),
        'abc',
      );
    });

    test('normalizes Cash / UPI / Bank', () {
      expect(SupplierLedgerMath.normalizePaymentMethod('cash'), 'Cash');
      expect(SupplierLedgerMath.normalizePaymentMethod('UPI'), 'UPI');
      expect(SupplierLedgerMath.normalizePaymentMethod('bank transfer'), 'Bank');
      expect(SupplierLedgerMath.normalizePaymentMethod(null), 'Cash');
    });
  });

  group('supplier ledger wiring', () {
    test('purchase posts via SupplierTransactionOfflineController only', () {
      final purchaseSrc = File(
        'lib/features/inventory_management/offline/controllers/'
        'purchase_offline_controller.dart',
      ).readAsStringSync();
      expect(
        purchaseSrc.contains('SupplierTransactionOfflineController'),
        isTrue,
      );
      expect(
        purchaseSrc.contains('_postSupplierPayableForPurchase'),
        isTrue,
      );
      expect(
        purchaseSrc.contains('addBillTransaction'),
        isFalse,
      );
    });

    test('supplier ledger is sole writer for pendingPayable', () {
      final ctrl = File(
        'lib/features/supplier/offline/controllers/'
        'supplier_transaction_offline_controller.dart',
      ).readAsStringSync();
      expect(ctrl.contains('addPurchaseTransaction'), isTrue);
      expect(ctrl.contains('addPaymentTransaction'), isTrue);
      expect(ctrl.contains('pendingPayable'), isTrue);
      expect(ctrl.contains('addBillTransaction'), isFalse);

      final form = File(
        'lib/features/supplier/presentation/pages/enhanced_supplier_page.dart',
      ).readAsStringSync();
      expect(form.contains('pendingPayable:'), isFalse);
    });

    test('sync path + firestore rules exist for supplier_transactions', () {
      final rules = File('firestore.rules').readAsStringSync();
      expect(rules.contains('match /supplier_transactions/'), isTrue);

      final live = File(
        'lib/core/services/live_sync_service.dart',
      ).readAsStringSync();
      expect(live.contains("name: 'supplier_transactions'"), isTrue);

      final boot = File(
        'lib/core/services/sync_bootstrap.dart',
      ).readAsStringSync();
      expect(
        boot.contains('SupplierTransactionSyncService'),
        isTrue,
      );
    });

    test('EN/HI/MR supplier ledger terminology avoids Collect', () {
      for (final path in [
        'lib/core/localization/english.dart',
        'lib/core/localization/hindi.dart',
        'lib/core/localization/marathi.dart',
      ]) {
        final src = File(path).readAsStringSync();
        expect(src.contains('pendingPayable'), isTrue);
        expect(src.contains('paidToSupplier'), isTrue);
        expect(src.contains('recordSupplierPayment'), isTrue);
        expect(src.contains('supplierLedger'), isTrue);
      }
      final en = File('lib/core/localization/english.dart').readAsStringSync();
      final ledgerBlock = en.substring(en.indexOf('// Supplier ledger'));
      expect(ledgerBlock.toLowerCase().contains('collect'), isFalse);
    });
  });
}
