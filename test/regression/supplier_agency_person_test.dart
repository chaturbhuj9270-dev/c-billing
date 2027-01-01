// A supplier has an agency name and a separate supplier person. Names never
// touch the ledger. Feature: supplier.
import 'dart:io';

import 'package:c_billing/core/database/app_database.dart';
import 'package:c_billing/core/database/entity_mappers.dart';
import 'package:c_billing/core/database/local_store.dart';
import 'package:c_billing/core/services/local_database.dart';
import 'package:c_billing/features/inventory_management/presentation/widgets/quick_add_party_sheet.dart';
import 'package:c_billing/features/supplier/offline/controllers/supplier_offline_controller.dart';
import 'package:c_billing/features/supplier/offline/controllers/supplier_transaction_offline_controller.dart';
import 'package:c_billing/features/supplier/offline/entities/supplier_entity.dart';
import 'package:c_billing/features/supplier/presentation/widgets/supplier_filter_widget.dart';
import 'package:c_billing/features/supplier/presentation/widgets/supplier_list_widget.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late final suppliers = SupplierOfflineController.instance;
  late final ledger = SupplierTransactionOfflineController.instance;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('supplier_agency');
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

  test('the supplier person survives the database, sync and the page map', () {
    final s = SupplierEntity.create(
      firstName: 'Shree Medical Agency',
      contactPerson: 'Nagesh Chavan',
      contact: '9000000001',
    );
    expect(s.fullName, 'Shree Medical Agency');
    expect(supplierCompanion(s).contactPerson.value, 'Nagesh Chavan');
    expect(s.toSupplierMap()['contactPerson'], 'Nagesh Chavan');
    final other = SupplierEntity.fromServer({...s.toSyncPayload(), 'id': 'x'});
    expect(other.contactPerson, 'Nagesh Chavan');
    expect(other.copyWith().contactPerson, 'Nagesh Chavan');
    // A supplier uploaded by an older app version has no such field.
    expect(SupplierEntity.fromServer({'id': 'y'}).contactPerson, '');
  });

  test('a v29 database keeps every supplier and its payable', () async {
    final file = File('${dir.path}/v29.sqlite');
    final before = AppDatabase(NativeDatabase(file));
    await before.saveSupplier(
      SupplierEntity.create(
        firstName: 'Nagesh',
        lastName: 'Chavan',
        contact: '9000000002',
        pendingPayable: 1250.5,
      ),
    );
    await before.customStatement(
      'ALTER TABLE suppliers DROP COLUMN contact_person',
    );
    await before.customStatement('PRAGMA user_version = 29');
    await before.close();

    final after = AppDatabase(NativeDatabase(file));
    addTearDown(after.close);
    final s = (await after.loadSuppliers()).single;
    expect(s.fullName, 'Nagesh Chavan');
    expect(s.pendingPayable, 1250.5);
    expect(s.contactPerson, '');
    s.contactPerson = 'Nagesh';
    await after.saveSupplier(s);
    expect((await after.loadSuppliers()).single.contactPerson, 'Nagesh');
  });

  test('renaming to an agency leaves ledger and payable as they were', () async {
    final s = await suppliers.addSupplier(
      firstName: 'Nagesh',
      lastName: 'Chavan',
      supplierCode: 'L1',
      contact: '9000000003',
    );
    final id = 'local_${s.id}';
    await ledger.addPurchaseTransaction(
      supplierId: id,
      supplierName: s.fullName,
      amount: 1000,
      invoiceReferenceId: 'inv-1',
    );
    await ledger.addPaymentTransaction(
      supplierId: id,
      supplierName: s.fullName,
      amount: 300,
    );
    expect(await ledger.getPendingPayable(id), 700);

    final renamed = (await suppliers.updateSupplier(
      id: s.id,
      firstName: 'Shree Medical Agency',
      middleName: '',
      lastName: '',
      contactPerson: 'Nagesh Chavan',
    ))!;
    expect(renamed.fullName, 'Shree Medical Agency');
    expect(renamed.pendingPayable, 700);
    expect(await ledger.getPendingPayable(id), 700);
    expect(await ledger.recomputePendingPayable(id), 700);
    expect(await ledger.getTransactionsBySupplierId(id), hasLength(2));

    await ledger.addPaymentTransaction(
      supplierId: id,
      supplierName: renamed.fullName,
      amount: 200,
    );
    expect(await ledger.getPendingPayable(id), 500);

    expect((await suppliers.searchByName('nagesh')).single.id, s.id);
    expect((await suppliers.searchByName('shree')).single.id, s.id);
  });

  testWidgets('the list shows and finds the supplier person', (tester) async {
    Widget list(String query) => MaterialApp(
      home: Scaffold(
        body: SupplierListWidget(
          suppliers: const [
            {
              'id': '1',
              'firstName': 'Shree Medical Agency',
              'contactPerson': 'Nagesh Chavan',
              'contact': '9000000001',
            },
            {'id': '2', 'firstName': 'Om', 'lastName': 'Traders'},
          ],
          isLoading: false,
          searchQuery: query,
          sortField: SupplierSortField.name,
          sortAscending: true,
          onRefresh: () async {},
          onSupplierTap: (_) {},
        ),
      ),
    );
    await tester.pumpWidget(list(''));
    expect(find.text('Shree Medical Agency'), findsOneWidget);
    expect(find.text('Nagesh Chavan'), findsOneWidget);
    expect(find.text('Om Traders'), findsOneWidget);
    await tester.pumpWidget(list('nagesh'));
    expect(find.text('Shree Medical Agency'), findsOneWidget);
    expect(find.text('Om Traders'), findsNothing);
  });

  testWidgets('quick add asks for the agency; the person is optional', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => QuickAddPartySheet.supplier(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Agency Name'), findsOneWidget);
    expect(find.textContaining('Supplier Person'), findsOneWidget);
    expect(find.text('Last Name'), findsNothing);
  });

  testWidgets('quick add finds an older supplier by its whole name', (
    tester,
  ) async {
    await tester.runAsync(
      () => suppliers.addSupplier(
        firstName: 'Om',
        middleName: 'Sai',
        lastName: 'Traders',
        supplierCode: 'L2',
        contact: '9000000004',
      ),
    );
    final before = (await tester.runAsync(suppliers.getAllSuppliers))!.length;
    QuickAddPartyResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  result = await QuickAddPartySheet.supplier(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'om sai traders');
    await tester.pump();
    await tester.tap(find.text('Add Supplier'));
    for (var i = 0; i < 20 && result == null; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(result?.alreadyExisted, isTrue);
    expect(
      (await tester.runAsync(suppliers.getAllSuppliers))!.length,
      before,
    );
    await tester.pump(const Duration(seconds: 10));
  });
}
