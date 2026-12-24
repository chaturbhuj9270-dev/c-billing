import 'dart:io';

import 'package:c_billing/core/database/import_index.dart';
import 'package:c_billing/core/database/local_store.dart';
import 'package:c_billing/core/services/local_database.dart';
import 'package:c_billing/features/customer/offline/controllers/customer_offline_controller.dart';
import 'package:c_billing/features/inventory_management/offline/controllers/purchase_batch_offline_controller.dart';
import 'package:c_billing/features/product/offline/controllers/product_offline_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Imports read each table once and lookups use SQL. These tests pin the
/// matching rules the old whole-table scans had.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late final products = ProductOfflineController.instance;
  late final customers = CustomerOfflineController.instance;
  late final batches = PurchaseBatchOfflineController.instance;
  late final db = LocalDatabase.instance.db;
  const old = '2026-01-01T10:00:00.000';
  const newer = '2026-02-01T10:00:00.000';

  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('fast_lookup');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => dir.path,
        );
    await LocalDatabase.instance.initialize();
  });
  tearDownAll(() async {
    await LocalDatabase.instance.close();
    await dir.delete(recursive: true);
  });
  setUp(() async {
    for (final table in ['products', 'customers', 'purchase_batches']) {
      await db.customStatement('DELETE FROM $table');
    }
  });

  Map<String, dynamic> product(String id, String name, {String at = old}) => {
    'id': id,
    'name': name,
    'companyName': 'Co',
    'purchasePrice': 10,
    'salesPrice': 20,
    'createdAt': at,
    'updatedAt': at,
  };

  test('ImportIndex returns the first table row and follows key changes', () {
    final index = ImportIndex<(int, String)>(
      [(1, 'a'), (2, 'b'), (3, 'a')],
      idOf: (r) => r.$1,
      keysOf: (r) => [r.$2],
    );
    expect(index.first(0, 'a'), (1, 'a'));
    index.put((1, 'b'));
    expect(index.first(0, 'a'), (3, 'a'));
    expect(index.all(0, 'b'), [(1, 'b'), (2, 'b')]);
    expect(index.first(0, 'missing'), isNull);
  });

  test(
    'updating a row keeps its own id, so a second save hits the same row',
    () async {
      final first = await products.addProduct(
        name: 'First',
        companyName: 'Co',
        purchasePrice: 1,
        salesPrice: 2,
      );
      final second = await products.addProduct(
        name: 'Second',
        companyName: 'Co',
        purchasePrice: 1,
        salesPrice: 2,
      );
      final row = (await db.loadProductById(first.id))!..salesPrice = 5;
      await db.saveProduct(row);
      expect(row.id, first.id);
      row.salesPrice = 6;
      await db.saveProduct(row);
      expect((await db.loadProductById(first.id))!.salesPrice, 6);
      expect((await db.loadProductById(second.id))!.name, 'Second');
    },
  );

  test('one import links, updates and adds without duplicates', () async {
    final local = await products.addProduct(
      name: 'Rice',
      companyName: 'Co',
      purchasePrice: 1,
      salesPrice: 2,
    );
    await products.importFromServer([
      product('server-rice-1', 'RICE'), // links the local row by name+company
      product('server-soap-1', 'Soap'),
      product('server-soap-1', 'Soap bar', at: newer), // same id, newer
    ]);
    expect(
      (await products.getProductByServerId('server-rice-1'))!.id,
      local.id,
    );
    expect(
      (await products.getProductByServerId('server-soap-1'))!.name,
      'Soap bar',
    );
    expect(await products.getTotalCount(), 2);
  });

  test('customer import keeps local edits and the pending amount', () async {
    Map<String, dynamic> customer(String id, String name, String at) => {
      'id': id,
      'firstName': name,
      'contact': '90000000$id',
      'createdAt': at,
      'updatedAt': at,
    };
    await customers.importFromServer([
      customer('01', 'Asha', old),
      customer('02', 'Ravi', old),
    ]);
    await db.customStatement(
      "UPDATE customers SET current_pending_amount = 250",
    );
    await db.customStatement(
      "UPDATE customers SET is_synced = 0 WHERE server_id = '02'",
    );
    final ravi = (await customers.getCustomerByServerId('02'))!.name;
    await customers.importFromServer([
      customer('01', 'Asha New', newer),
      customer('02', 'Overwrite', newer),
    ]);
    final asha = (await customers.getCustomerByServerId('01'))!;
    expect(asha.name, contains('Asha New'));
    expect(asha.currentPendingAmount, 250);
    expect((await customers.getCustomerByServerId('02'))!.name, ravi);
    expect(await customers.getUnsyncedCount(), 1);
  });

  test(
    'batch lookup still matches id forms and names, not lookalikes',
    () async {
      await products.importFromServer([product('server-rice-1', 'Rice')]);
      final id = (await products.getProductByServerId('server-rice-1'))!.id;
      Map<String, dynamic> batch(String bid, String pid, String name) => {
        'id': bid,
        'productId': pid,
        'productName': name,
        'companyName': 'Co',
        'purchasePrice': 10,
        'sellingPrice': 20,
        'quantityPurchased': 5,
        'quantityRemaining': 5,
        'purchaseDate': old,
        'createdAt': old,
        'updatedAt': old,
      };
      await batches.importFromServer([
        batch('by-server-id', 'server-rice-1', 'Rice'),
        batch('by-local-id', 'local_$id', ''),
        batch('by-name', 'some-older-id', ' RICE '),
        batch('lookalike', 'other-id', 'Rice Bran'),
        batch('reused-id', '$id', 'Soap'),
      ]);
      final found = await batches.getBatchesByProductId('server-rice-1');
      expect(found.map((b) => b.serverId).toSet(), {
        'by-server-id',
        'by-local-id',
        'by-name',
      });
    },
  );

  test('lookups use an index instead of reading the whole table', () async {
    for (final table in [
      'products',
      'customers',
      'purchase_batches',
      'stock_ledger',
      'suppliers',
      'companies',
      'event_orders',
      'supplier_transactions',
    ]) {
      final plan = await db
          .customSelect(
            "EXPLAIN QUERY PLAN SELECT * FROM $table WHERE server_id = 'x'",
          )
          .get();
      expect(
        plan.map((r) => r.data['detail']).join(),
        contains('USING INDEX'),
        reason: table,
      );
    }
    final mode = await db.customSelect('PRAGMA journal_mode').getSingle();
    expect(mode.data.values.first, 'wal');
    final sync = await db.customSelect('PRAGMA synchronous').getSingle();
    expect(sync.data.values.first, 2, reason: 'FULL: no lost bills');
  });
}
