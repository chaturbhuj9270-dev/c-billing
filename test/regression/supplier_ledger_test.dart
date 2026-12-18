import 'package:c_billing/features/supplier/domain/utils/supplier_ledger_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:io';

void main() {
  group('SupplierLedgerMath', () {
    test('purchase raises payable; payment lowers it', () {
      expect(SupplierLedgerMath.afterPurchase(100, 50), 150);
      expect(SupplierLedgerMath.afterPayment(150, 40), 110);
    });

    test('recompute does not dirty pendingPayable when unchanged', () {
      expect(
        SupplierLedgerMath.pendingPayableNeedsWrite(100, 100),
        isFalse,
      );
      expect(
        SupplierLedgerMath.pendingPayableNeedsWrite(100, 100.005),
        isFalse,
      );
      expect(
        SupplierLedgerMath.pendingPayableNeedsWrite(100, 110),
        isTrue,
      );
      expect(
        SupplierLedgerMath.pendingPayableNeedsWrite(0.004, 0),
        isFalse,
      );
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

    test('manual payable reference is unique-prefixed and posts once', () {
      expect(
        SupplierLedgerMath.manualPayableReference('abc-123'),
        'manual_abc-123',
      );
      expect(
        SupplierLedgerMath.manualPayableReference('manual_already'),
        'manual_already',
      );
      expect(SupplierLedgerMath.manualPayableReference(''), '');
      expect(
        SupplierLedgerMath.manualPayableReference(' a '),
        'manual_a',
      );

      final ref = SupplierLedgerMath.manualPayableReference(
        '11111111-2222-3333-4444-555555555555',
      );
      expect(ref.startsWith('manual_'), isTrue);
      expect(
        SupplierLedgerMath.shouldPostPurchase(
          existingPurchaseReferenceIds: const {},
          invoiceReferenceId: ref,
        ),
        isTrue,
      );
      expect(
        SupplierLedgerMath.shouldPostPurchase(
          existingPurchaseReferenceIds: {ref},
          invoiceReferenceId: ref,
        ),
        isFalse,
      );
      // Does not collide with purchase local_/server ids.
      expect(
        SupplierLedgerMath.shouldPostPurchase(
          existingPurchaseReferenceIds: const {'local_1', 'abc'},
          invoiceReferenceId: ref,
        ),
        isTrue,
      );
    });

    test('payment still capped at zero pending after manual-payable path', () {
      expect(
        SupplierLedgerMath.canRecordPayment(
          pendingPayable: 0,
          paymentAmount: 1,
        ),
        isFalse,
      );
      expect(
        SupplierLedgerMath.canRecordPayment(
          pendingPayable: 0,
          paymentAmount: 0,
        ),
        isFalse,
      );
      final afterManual = SupplierLedgerMath.afterPurchase(0, 250);
      expect(afterManual, 250);
      expect(
        SupplierLedgerMath.canRecordPayment(
          pendingPayable: afterManual,
          paymentAmount: 250,
        ),
        isTrue,
      );
      expect(
        SupplierLedgerMath.canRecordPayment(
          pendingPayable: afterManual,
          paymentAmount: 250.01,
        ),
        isFalse,
      );
    });

    test('normalizes Cash / UPI / Bank', () {
      expect(SupplierLedgerMath.normalizePaymentMethod('cash'), 'Cash');
      expect(SupplierLedgerMath.normalizePaymentMethod('UPI'), 'UPI');
      expect(SupplierLedgerMath.normalizePaymentMethod('bank transfer'), 'Bank');
      expect(SupplierLedgerMath.normalizePaymentMethod('Check'), 'Bank');
      expect(SupplierLedgerMath.normalizePaymentMethod('Cheque'), 'Bank');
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
        expect(src.contains('addSupplierPayable'), isTrue);
        expect(src.contains('addPayableFirst'), isTrue);
        expect(src.contains('supplierLedgerEmptyHint'), isTrue);
        expect(src.contains('supplierLedger'), isTrue);
      }
      final en = File('lib/core/localization/english.dart').readAsStringSync();
      final ledgerBlock = en.substring(en.indexOf('// Supplier ledger'));
      expect(ledgerBlock.toLowerCase().contains('collect'), isFalse);
    });

    test('Supplier Ledger UI always offers Add payable + Record payment', () {
      final page = File(
        'lib/features/supplier/presentation/pages/'
        'supplier_transactions_page.dart',
      ).readAsStringSync();
      expect(page.contains('addSupplierPayable'), isTrue);
      expect(page.contains('manualPayableReference'), isTrue);
      expect(page.contains("referenceType: 'manual'"), isTrue);
      expect(page.contains('addPayableFirst'), isTrue);
      expect(page.contains('_onRecordPaymentPressed'), isTrue);
      expect(page.contains('_showAddPayableSheet'), isTrue);
      expect(page.contains('_buildActionBar'), isTrue);
      expect(page.contains('supplierLedgerEmptyHint'), isTrue);
      // Payment sheet still gated; button stays visible via toast path.
      expect(page.contains('if (!_canRecordPayment) return;'), isTrue);
      expect(
        page.contains('CustomerTransactionOfflineController'),
        isFalse,
      );
    });
  });
}
