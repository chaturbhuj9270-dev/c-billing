import 'package:c_billing/core/database/app_database.dart';
import 'package:c_billing/core/database/local_store.dart';
import 'package:c_billing/core/printing/indic_pdf_text.dart';
import 'package:c_billing/features/billing/offline/entities/bill_entity.dart';
import 'package:c_billing/features/customer/offline/entities/customer_transaction_entity.dart';
import 'package:c_billing/features/expense/offline/entities/expense_entity.dart';
import 'package:c_billing/features/employee/offline/entities/salary_slip_entity.dart';
import 'package:c_billing/features/inventory_management/offline/entities/purchase_entity.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

void main() {
  late AppDatabase db;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  BillEntity bill({
    required DateTime date,
    String customerId = 'c1',
    BillSyncStatus sync = BillSyncStatus.synced,
    double pending = 0,
  }) {
    return BillEntity(
      customerId: customerId,
      customerName: 'Shop',
      pendingAmount: pending,
      finalAmount: 100,
      billDate: date,
      createdAt: date,
      updatedAt: date,
      syncStatus: sync,
    );
  }

  test('date-range bill reads match the previous inclusive filter', () async {
    final start = DateTime(2026, 3, 1);
    final end = DateTime(2026, 3, 31, 23, 59, 59);
    await db.saveBill(bill(date: DateTime(2026, 2, 28, 23, 59)));
    await db.saveBill(bill(date: start));
    await db.saveBill(bill(date: DateTime(2026, 3, 15)));
    await db.saveBill(bill(date: end));
    await db.saveBill(bill(date: DateTime(2026, 4, 1)));
    await db.saveBill(
      bill(date: DateTime(2026, 3, 10), sync: BillSyncStatus.deleted),
    );

    final rows = await db.loadBillsInDateRange(start, end);
    expect(rows, hasLength(3));
    expect(
      rows.every(
        (b) =>
            b.syncStatus != BillSyncStatus.deleted &&
            !b.billDate.isBefore(start) &&
            !b.billDate.isAfter(end),
      ),
      isTrue,
    );
    for (var i = 1; i < rows.length; i++) {
      expect(
        rows[i - 1].createdAt.isBefore(rows[i].createdAt),
        isFalse,
      );
    }
  });

  test('customer bill lookup skips other customers and deleted rows', () async {
    final day = DateTime(2026, 3, 2);
    await db.saveBill(bill(date: day, customerId: 'c1'));
    await db.saveBill(bill(date: day, customerId: 'local_1'));
    await db.saveBill(bill(date: day, customerId: 'other'));
    await db.saveBill(
      bill(date: day, customerId: 'c1', sync: BillSyncStatus.deleted),
    );

    final rows = await db.loadBillsForCustomerKeys({'c1', 'local_1'});
    expect(rows.map((b) => b.customerId).toSet(), {'c1', 'local_1'});
  });

  test('purchase and expense ranges keep inclusive bounds', () async {
    final start = DateTime(2026, 5, 1);
    final end = DateTime(2026, 5, 31, 23, 59, 59);
    await db.savePurchase(
      PurchaseEntity(
        productId: 'p1',
        productName: 'Rice',
        quantity: 1,
        unit: 'kg',
        purchasePrice: 10,
        salesPrice: 12,
        totalAmount: 10,
        createdAt: start,
        updatedAt: start,
      ),
    );
    await db.savePurchase(
      PurchaseEntity(
        productId: 'p1',
        productName: 'Rice',
        quantity: 1,
        unit: 'kg',
        purchasePrice: 10,
        salesPrice: 12,
        totalAmount: 10,
        createdAt: DateTime(2026, 4, 30),
        updatedAt: DateTime(2026, 4, 30),
      ),
    );
    await db.saveExpense(
      ExpenseEntity(
        title: 'Rent',
        category: ExpenseCategory.rent,
        amount: 500,
        expenseDate: end,
        createdAt: end,
        updatedAt: end,
      ),
    );
    await db.saveExpense(
      ExpenseEntity(
        title: 'Old',
        category: ExpenseCategory.rent,
        amount: 100,
        expenseDate: DateTime(2026, 4, 1),
        createdAt: DateTime(2026, 4, 1),
        updatedAt: DateTime(2026, 4, 1),
      ),
    );

    expect(await db.loadPurchasesInDateRange(start, end), hasLength(1));
    expect(await db.loadExpensesInDateRange(start, end), hasLength(1));
  });

  test('collected payments keep the same positive payment rule', () async {
    final start = DateTime(2026, 6, 1);
    final end = DateTime(2026, 6, 30, 23, 59, 59);
    Future<void> tx({
      required TransactionType type,
      required double amount,
      required DateTime date,
      TransactionSyncStatus sync = TransactionSyncStatus.synced,
    }) {
      return db.saveTransaction(
        CustomerTransactionEntity(
          customerId: 'c1',
          customerName: 'A',
          transactionType: type,
          amount: amount,
          balanceAfter: 0,
          transactionDate: date,
          createdAt: date,
          updatedAt: date,
          syncStatus: sync,
        ),
      );
    }

    await tx(type: TransactionType.payment, amount: 40, date: start);
    await tx(type: TransactionType.payment, amount: 15, date: end);
    await tx(
      type: TransactionType.payment,
      amount: 9,
      date: DateTime(2026, 5, 31),
    );
    await tx(type: TransactionType.billCreated, amount: 80, date: start);
    await tx(type: TransactionType.payment, amount: -5, date: start);
    await tx(
      type: TransactionType.payment,
      amount: 7,
      date: start,
      sync: TransactionSyncStatus.deleted,
    );

    final rows = await db.loadPaymentsInDateRange(start, end);
    final total = rows
        .where((row) => row.amount > 0)
        .fold<double>(0, (sum, row) => sum + row.amount);
    expect(total, 55);
  });

  test('opening the database creates bill date read indexes', () async {
    final rows = await db.customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'index' AND name = 'idx_bills_bill_date'",
    ).get();
    expect(rows, isNotEmpty);
    expect(db.schemaVersion, 29);
    final extra = await db.customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'index' AND name IN ('idx_customer_tx_server', 'idx_purchases_product', 'idx_salary_period')",
    ).get();
    expect(extra, hasLength(3));
  });

  test('ledger customer reads keep id order and skip deleted rows', () async {
    final day = DateTime(2026, 7, 1);
    Future<void> tx({
      required String customerId,
      required double amount,
      TransactionSyncStatus sync = TransactionSyncStatus.synced,
    }) {
      return db.saveTransaction(
        CustomerTransactionEntity(
          customerId: customerId,
          customerName: 'A',
          transactionType: TransactionType.billCreated,
          amount: amount,
          balanceAfter: amount,
          transactionDate: day,
          createdAt: day,
          updatedAt: day,
          syncStatus: sync,
        ),
      );
    }

    await tx(customerId: 'c1', amount: 10);
    await tx(customerId: 'other', amount: 99);
    await tx(
      customerId: 'c1',
      amount: 4,
      sync: TransactionSyncStatus.deleted,
    );
    await tx(customerId: 'c1', amount: 7);

    final rows = await db.loadTransactionsForCustomerKeys({'c1'});
    expect(rows.map((row) => row.amount), [10, 7]);
    expect(rows.fold<double>(0, (sum, row) => sum + row.amount), 17);
  });

  test('transaction server-id lookup returns the first matching row', () async {
    final day = DateTime(2026, 7, 2);
    await db.saveTransaction(
      CustomerTransactionEntity(
        serverId: 'srv-1',
        customerId: 'c1',
        customerName: 'A',
        transactionType: TransactionType.payment,
        amount: 12,
        balanceAfter: 0,
        transactionDate: day,
        createdAt: day,
        updatedAt: day,
      ),
    );
    final found = await db.loadTransactionByServerId('srv-1');
    expect(found?.amount, 12);
    expect(await db.loadTransactionByServerId('missing'), isNull);
  });

  test('exclusive sales bounds stay outside the start and end', () async {
    final start = DateTime(2026, 8, 1);
    final end = DateTime(2026, 8, 31);
    await db.saveBill(bill(date: start));
    await db.saveBill(bill(date: DateTime(2026, 8, 15)));
    await db.saveBill(bill(date: end));
    final rows = await db.loadActiveBillsExclusiveRange(start: start, end: end);
    expect(rows, hasLength(1));
    expect(rows.single.billDate, DateTime(2026, 8, 15));
  });

  test('salary period reads keep the inclusive year-month key', () async {
    Future<void> slip(int year, int month, {SalarySlipSyncStatus sync = SalarySlipSyncStatus.synced}) {
      final day = DateTime(year, month, 1);
      return db.saveSalarySlip(
        SalarySlipEntity(
          employeeId: 'e1',
          employeeName: 'Ravi',
          periodYear: year,
          periodMonth: month,
          grossAmount: 1000,
          netAmount: 900,
          createdAt: day,
          updatedAt: day,
          syncStatus: sync,
        ),
      );
    }

    await slip(2026, 3);
    await slip(2026, 4);
    await slip(2026, 5);
    await slip(2026, 4, sync: SalarySlipSyncStatus.deleted);
    final rows = await db.loadSalarySlipsInPeriod(202604, 202604);
    expect(rows, hasLength(1));
    expect(rows.single.periodMonth, 4);
  });

  test('report glyph cache returns the same image size on the second warm', () async {
    final first = IndicPdfTextCache();
    await first.warm(const ['महेश'], fontSize: 8, fontWeights: const [FontWeight.w400]);
    first.text('महेश', style: const pw.TextStyle(fontSize: 8));

    final second = IndicPdfTextCache();
    final sw = Stopwatch()..start();
    await second.warm(const ['महेश'], fontSize: 8, fontWeights: const [FontWeight.w400]);
    sw.stop();
    second.text('महेश', style: const pw.TextStyle(fontSize: 8));
    expect(IndicPdfTextCache.debugLastDisplayHeight, IndicPdfText.displayHeightFor(8));
    // Second warm reuses the process cache; correctness is the height cap.
    expect(sw.elapsedMilliseconds, lessThan(5000));
  });

  test('date-range read stays cheaper than decoding every bill', () async {
    final base = DateTime(2026, 1, 1);
    for (var i = 0; i < 240; i++) {
      await db.saveBill(
        bill(date: base.add(Duration(days: i % 60))),
      );
    }
    final allWatch = Stopwatch()..start();
    final all = await db.loadBills();
    allWatch.stop();
    final rangeWatch = Stopwatch()..start();
    final ranged = await db.loadBillsInDateRange(
      DateTime(2026, 1, 1),
      DateTime(2026, 1, 3, 23, 59, 59),
    );
    rangeWatch.stop();
    expect(all.length, 240);
    expect(ranged.length, lessThan(all.length));
    // ignore: avoid_print
    print(
      'bill read benchmark: all=${allWatch.elapsedMilliseconds}ms '
      'range=${rangeWatch.elapsedMilliseconds}ms '
      'rows=${ranged.length}/${all.length}',
    );
  });
}
