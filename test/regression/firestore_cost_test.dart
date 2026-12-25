// Regression guard: one saved record must not keep the sync running (each
// sync reads Firestore, which is billed). Feature: firestore-cost.
import 'dart:io';

import 'package:c_billing/core/database/local_store.dart';
import 'package:c_billing/core/services/live_sync_policy.dart';
import 'package:c_billing/core/services/live_sync_runner.dart';
import 'package:c_billing/core/services/local_database.dart';
import 'package:c_billing/features/billing/offline/controllers/bill_offline_controller.dart';
import 'package:c_billing/features/billing/offline/entities/bill_entity.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_offline_controller.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_transaction_offline_controller.dart';
import 'package:c_billing/features/customer/offline/entities/customer_transaction_entity.dart';
import 'package:c_billing/features/event_order/offline/controllers/event_order_offline_controller.dart';
import 'package:c_billing/features/event_order/offline/entities/event_order_entity.dart';
import 'package:c_billing/features/product/offline/controllers/product_offline_controller.dart';
import 'package:c_billing/features/product/offline/entities/product_entity.dart';
// ignore: depend_on_referenced_packages
import 'package:fake_async/fake_async.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A sync service like the real ones: push the waiting rows, pull what changed
/// in the last five minutes, and write the pulled rows to the local table.
class _Shop {
  _Shop() {
    runner = LiveSyncRunner(
      name: 'bills',
      sync: sync,
      isSyncing: () => syncing,
      waiting: () async => {...rows},
    );
  }

  late final LiveSyncRunner runner;
  bool syncing = false;

  /// Waiting rows, as id + content.
  final Set<String> rows = {};
  int get waiting => rows.length;
  int _made = 0;
  int syncs = 0;

  /// Rows the server does not accept.
  final Set<String> refusedRows = {};
  bool refused = false;

  /// Table events that arrive after the service said it is done.
  bool lateEvents = false;

  /// Rows the pull reads again because they changed a moment ago.
  bool recentlyChanged = true;
  void Function()? duringSync;

  void userSaves([String? row]) {
    rows.add(row ?? 'row ${_made++}');
    runner.onLocalWrite();
  }

  Future<void> sync() async {
    syncs++;
    syncing = true;
    runner.onServiceNotify();
    final sent = {if (!refused) ...rows.difference(refusedRows)};
    await Future<void>.delayed(const Duration(milliseconds: 200));
    duringSync?.call();
    duringSync = null;
    rows.removeAll(sent);
    if (recentlyChanged && !lateEvents) runner.onLocalWrite();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    syncing = false;
    runner.onServiceNotify();
    if (recentlyChanged && lateEvents) runner.onLocalWrite();
  }
}

void _run(void Function(FakeAsync time, _Shop shop) body) => fakeAsync((time) {
  final shop = _Shop();
  body(time, shop);
  shop.runner.dispose();
});

void main() {
  group('when a collection syncs', () {
    for (final late in [false, true]) {
      test('one saved bill = one sync (late table events: $late)', () {
        _run((time, shop) {
          shop
            ..lateEvents = late
            ..userSaves();
          time.elapse(const Duration(minutes: 30));
          expect(shop.waiting, 0);
          expect(shop.syncs, 1);
        });
      });
    }

    test('an edit made while a sync runs is sent right after it', () {
      _run((time, shop) {
        shop
          ..duringSync = shop.userSaves
          ..userSaves();
        time.elapse(const Duration(seconds: 3));
        expect(shop.waiting, 0);
        expect(shop.syncs, 2);
        time.elapse(const Duration(minutes: 30));
        expect(shop.syncs, 2);
      });
    });

    test('an edit made just after a sync is sent too', () {
      _run((time, shop) {
        shop.userSaves();
        time.elapse(const Duration(seconds: 1));
        expect(shop.syncs, 1);
        shop.userSaves();
        time.elapse(const Duration(seconds: 3));
        expect(shop.waiting, 0);
        expect(shop.syncs, 2);
      });
    });

    test('a signal from another device during a sync pulls once more', () {
      _run((time, shop) {
        shop
          ..duringSync = (() => shop.runner.requestSync(repeatIfBusy: true))
          ..runner.requestSync();
        time.elapse(const Duration(minutes: 30));
        expect(shop.syncs, 2);
      });
    });

    test('opening a screen during a sync does not pull again', () {
      _run((time, shop) {
        shop
          ..duringSync = (() => shop.runner.requestSync())
          ..runner.requestSync();
        time.elapse(const Duration(minutes: 30));
        expect(shop.syncs, 1);
      });
    });

    for (final late in [false, true]) {
      test('a row the server refuses is retried less and less ($late)', () {
        _run((time, shop) {
          shop
            ..refused = true
            ..lateEvents = late
            ..userSaves();
          time.elapse(const Duration(minutes: 1));
          expect(shop.syncs, inInclusiveRange(4, 6));
          time.elapse(const Duration(hours: 1));
          // Every 30 seconds was 120 more in this hour.
          expect(shop.syncs, lessThanOrEqualTo(20));

          // It is never given up, and a network return sends it at once.
          shop.refused = false;
          shop.runner.retryNow();
          time.elapse(const Duration(seconds: 1));
          expect(shop.waiting, 0);
        });
      });
    }

    test('a new edit does not wait for the long retry delay', () {
      _run((time, shop) {
        shop
          ..refused = true
          ..userSaves();
        time.elapse(const Duration(minutes: 20));
        // Not while a sync or its table events may still be running.
        while (shop.syncing) {
          time.elapse(const Duration(milliseconds: 100));
        }
        time.elapse(const Duration(seconds: 2));
        shop
          ..refused = false
          ..userSaves();
        time.elapse(const Duration(seconds: 2));
        expect(shop.waiting, 0);
      });
    });

    test('a new record is sent at once while an old one keeps failing', () {
      _run((time, shop) {
        shop
          ..refusedRows.add('bad')
          ..userSaves('bad');
        time.elapse(const Duration(minutes: 20));
        final before = shop.syncs;

        // The old one goes through in the same sync in which a new one is
        // saved: the number of waiting rows stays the same.
        shop
          ..refusedRows.clear()
          ..duringSync = (() => shop.userSaves('new'))
          ..runner.requestSync();
        time.elapse(const Duration(seconds: 2));
        expect(shop.rows, isEmpty);
        expect(shop.syncs, before + 2);
      });
    });

    test('correcting a failed record right after a sync sends it at once', () {
      _run((time, shop) {
        shop
          ..refusedRows.add('bad')
          ..userSaves('bad');
        time.elapse(const Duration(minutes: 20));
        shop.runner.requestSync();
        time.elapse(const Duration(milliseconds: 500));
        expect(shop.syncing, isFalse);
        shop
          ..rows.remove('bad')
          ..userSaves('corrected');
        time.elapse(const Duration(seconds: 2));
        expect(shop.rows, isEmpty);
      });
    });

    test('retry delay grows to five minutes and stays there', () {
      final delays = [
        for (var i = 0; i < 10; i++) LiveSyncPolicy.pushRetryDelay(i).inSeconds,
      ];
      expect(delays, [2, 5, 15, 30, 60, 120, 300, 300, 300, 300]);
    });
  });

  group('pulling the ledger', () {
    late Directory dir;
    late final ledger = CustomerTransactionOfflineController.instance;
    late final customers = CustomerOfflineController.instance;

    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      setupFirebaseCoreMocks();
      SharedPreferences.setMockInitialValues({});
      dir = await Directory.systemTemp.createTemp('firestore_cost');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => dir.path,
          );
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      for (final name in [
        'registerIdTokenListener',
        'registerAuthStateListener',
      ]) {
        messenger.setMockMessageHandler(
          'dev.flutter.pigeon.firebase_auth_platform_interface.'
          'FirebaseAuthHostApi.$name',
          (_) async => const StandardMessageCodec().encodeMessage(<Object?>[
            'auth_$name',
          ]),
        );
        messenger.setMockMethodCallHandler(
          MethodChannel('auth_$name'),
          (_) async => null,
        );
      }
      await Firebase.initializeApp();
      await LocalDatabase.instance.initialize();
    });

    tearDownAll(() async {
      await LocalDatabase.instance.close();
      await dir.delete(recursive: true);
    });

    test('an edit made during its own upload is not lost', () async {
      final products = ProductOfflineController.instance;
      await products.addProduct(
        name: 'Dolo',
        companyName: 'Micro',
        indexNo: 1,
        purchasePrice: 3,
        salesPrice: 6,
      );
      final sent = (await products.getNewProducts()).single;
      final db = LocalDatabase.instance.db;
      final edited = (await db.loadProducts()).single..salesPrice = 7;
      await db.saveProduct(edited);
      await products.updateWithServerResponse(sent.id, {
        'id': 'p-1',
      }, sent: sent);

      // Linked to the server record, and still waiting with the new price.
      final next = (await products.getUpdatedProducts()).single;
      expect(next.serverId, 'p-1');
      expect(next.salesPrice, 7);
      await products.markAsSynced(next.id, sent: next);
      expect(await products.getUnsyncedCount(), 0);

      // Deleted during an upload: the delete is still sent, and the row is
      // not thrown away before the server has it.
      final row = (await db.loadProducts()).single;
      await db.saveProduct(row.copyWith(syncStatus: SyncStatus.deleted));
      await products.markAsSynced(row.id, sent: row);
      await products.clearDeletedRecords();
      expect((await products.getDeletedProducts()).single.serverId, 'p-1');
      await products.permanentlyDelete(row.id);
    });

    test('a bill paid during its own upload is uploaded again', () async {
      final bills = BillOfflineController.instance;
      final db = LocalDatabase.instance.db;
      final now = DateTime(2026, 12, 20, 10);
      await db.saveBill(
        BillEntity(
          items: [
            BillItemEmbedded(
              productId: 'p-1',
              productName: 'Dolo',
              quantity: 2,
              sellingPrice: 100,
              subtotal: 200,
            ),
          ],
          totalQuantity: 2,
          totalAmount: 200,
          finalAmount: 200,
          pendingAmount: 200,
          billDate: now,
          createdAt: now,
          updatedAt: now,
        ),
      );
      final sent = (await bills.getUnsyncedBills()).single;
      await bills.updateBill(
        id: sent.id,
        paidAmount: 200,
        pendingAmount: 0,
        paymentStatus: BillPaymentStatus.paid,
      );
      await bills.markAsSynced(sent.id, 'b-1', sent: sent);
      final next = (await bills.getUnsyncedBills()).single;
      expect(next.serverId, 'b-1');
      expect(next.paidAmount, 200);
      expect(next.syncStatus, BillSyncStatus.updated);

      // Unchanged since the upload: done, no second upload.
      await bills.markAsSynced(next.id, 'b-1', sent: next);
      expect(await bills.getUnsyncedCount(), 0);
    });

    test('a ledger row deleted during its upload stays deleted', () async {
      final db = LocalDatabase.instance.db;
      final now = DateTime(2026, 12, 20, 10);
      await db.saveTransaction(
        CustomerTransactionEntity(
          customerId: 'c-9',
          customerName: 'Ravi',
          transactionType: TransactionType.payment,
          amount: 50,
          balanceAfter: 0,
          description: 'Payment',
          transactionDate: now,
          createdAt: now,
          updatedAt: now,
        ),
      );
      final sent = (await ledger.getTransactionsNeedingPush()).single;
      await ledger.deleteTransaction(sent.id);
      await ledger.updateWithServerResponse(sent.id, {'id': 't-9'});
      final row = (await ledger.getTransactionsNeedingPush()).single;
      expect(row.syncStatus, TransactionSyncStatus.deleted);
      expect(row.serverId, 't-9');
      await ledger.permanentlyDelete(row.id);
    });

    test(
      'a record deleted during its first upload is deleted there too',
      () async {
        final bills = BillOfflineController.instance;
        final now = DateTime(2026, 12, 21, 10);
        await LocalDatabase.instance.db.saveBill(
          BillEntity(items: [], billDate: now, createdAt: now, updatedAt: now),
        );
        final sent = (await bills.getUnsyncedBills()).single;
        expect(await bills.deleteBill(sent.id), isTrue);
        final shown = (await bills.getAllBills()).map((b) => b.id);
        expect(shown, isNot(contains(sent.id)));

        // The running create answers after the delete.
        await bills.markAsSynced(sent.id, 'b-2', sent: sent);
        final next = (await bills.getUnsyncedBills()).single;
        expect(next.syncStatus, BillSyncStatus.deleted);
        expect(next.serverId, 'b-2');
        await bills.removeAfterServerDelete(sent.id);

        for (final name in const [
          'billing/offline/controllers/bill',
          'company/offline/controllers/company',
          'customer/offline/controllers/customer',
          'employee/offline/controllers/salary_slip',
          'event_order/offline/controllers/event_order',
          'expense/offline/controllers/expense',
          'inventory_management/offline/controllers/purchase',
          'product/offline/controllers/product',
          'supplier/offline/controllers/supplier',
        ]) {
          final file = File('lib/features/${name}_offline_controller.dart');
          expect(
            file.readAsStringSync(),
            contains('Always kept until the next sync'),
            reason: name,
          );
        }
      },
    );

    test('a ledger delete is only cleaned up by the push that sent it', () {
      for (final name in const ['customer', 'supplier']) {
        final source = File(
          'lib/features/$name/data/services/${name}_transaction_sync_service.dart',
        ).readAsStringSync();
        expect(source, isNot(contains('clearSyncedDeletedRecords')));
        expect(
          source.indexOf('deleteTransaction(transaction.serverId!)'),
          inInclusiveRange(
            1,
            source.indexOf('permanentlyDelete(transaction.id)'),
          ),
        );
      }
    });

    test('a shop change stops the sync before the data is cleared', () {
      final guard = File(
        'lib/core/services/local_user_data_guard.dart',
      ).readAsStringSync();
      expect(
        guard.indexOf('LiveSyncService.instance.stop()'),
        inInclusiveRange(1, guard.indexOf('await clearAllUserData()')),
      );
    });

    test(
      'an order delete that did not reach the server keeps waiting',
      () async {
        final orders = EventOrderOfflineController.instance;
        final db = LocalDatabase.instance.db;
        final now = DateTime(2026, 12, 20, 10);
        for (final id in ['o-1', 'o-2']) {
          await db.saveEventOrder(
            EventOrderEntity(
              serverId: id,
              orderName: id,
              subEvents: [],
              items: [],
              eventDate: now,
              createdAt: now,
              updatedAt: now,
              syncStatus: EventOrderSyncStatus.deleted,
            ),
          );
        }
        final rows = await orders.getRecordsToSync();
        final reached = rows.firstWhere((o) => o.serverId == 'o-1');
        expect(await orders.purgeDeletedRecords({reached.id}), 1);
        expect((await orders.getRecordsToSync()).single.serverId, 'o-2');
      },
    );

    test('every pushed record is compared with what was sent', () {
      // Without it, an edit made during the upload is marked as synced.
      for (final file in Directory('lib/features').listSync(recursive: true)) {
        if (!file.path.endsWith('_sync_service.dart')) continue;
        final source = File(file.path).readAsStringSync();
        final calls = RegExp(
          r'_offlineController\s*\.(?:markAsSynced|updateWithServerResponse)\([^;]*;',
        ).allMatches(source);
        for (final call in calls) {
          // Ledger rows are never edited, only deleted (see above).
          if (file.path.contains('_transaction_sync')) continue;
          expect(
            call[0],
            anyOf(contains('sent:'), contains('stillSent:')),
            reason: file.path,
          );
        }
      }
    });

    test('uploads the customer only when the balance changed', () async {
      final db = LocalDatabase.instance.db;
      Map<String, dynamic> tx(String id, String type, double amount) => {
        'id': id,
        'customerId': 'c-1',
        'customerName': 'Asha',
        'transactionType': type,
        'amount': amount,
        'createdAt': '2026-12-20T10:00:00.000',
      };
      await customers.importFromServer([
        {
          'id': 'c-1',
          'name': 'Asha',
          'mobile': '9000000001',
          'updatedAt': '2026-12-20T09:00:00.000',
        },
      ]);

      await ledger.importFromServer([tx('t-1', 'BILL_GENERATED', 500)]);
      var row = (await customers.getCustomerByServerId('c-1'))!;
      expect(row.currentPendingAmount, 500);
      expect(row.isSynced, isFalse, reason: 'a new balance is uploaded');
      await customers.markAsSynced(row.id);

      // The next pull reads the same row again.
      await ledger.importFromServer([tx('t-1', 'BILL_GENERATED', 500)]);
      row = (await customers.getCustomerByServerId('c-1'))!;
      expect(row.currentPendingAmount, 500);
      expect(row.isSynced, isTrue, reason: 'nothing to upload');

      // Opening the customer's ledger repairs, but uploads nothing either.
      expect(await ledger.repairAndRecomputePending('c-1'), 500);
      expect(await customers.getUnsyncedCount(), 0);

      // A payment from another device still moves the balance.
      await ledger.importFromServer([tx('t-2', 'RECEIVED', 200)]);
      row = (await customers.getCustomerByServerId('c-1'))!;
      expect(row.currentPendingAmount, 300);
      expect(row.isSynced, isFalse);

      // A wrong stored balance is repaired on open.
      row
        ..currentPendingAmount = 999
        ..isSynced = true;
      await db.saveCustomer(row);
      expect(await ledger.repairAndRecomputePending('c-1'), 300);
      row = (await customers.getCustomerByServerId('c-1'))!;
      expect(row.currentPendingAmount, 300);
      expect(row.isSynced, isFalse);
    });
  });
}
