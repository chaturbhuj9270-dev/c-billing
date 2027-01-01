// Regression guard: opening the app or a screen must not download collections
// that did not change, and must never miss a record that did.
// Feature: firestore-cost.
import 'dart:io';
import 'dart:math';

import 'package:c_billing/core/services/sync_cursor_store.dart';
import 'package:c_billing/core/services/sync_pull_gate.dart';
import 'package:c_billing/core/services/sync_signal_policy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _shop = 'shop';
const _ledger = 'customer_transactions';
var _time = DateTime(2027, 1, 1, 9);

/// The server: ledger rows and the sync clock.
class _Server {
  final Map<String, ({double amount, DateTime at})> rows = {};
  Map<String, dynamic> clock = {};
  int reads = 0;

  double get total => rows.values.fold(0, (sum, r) => sum + r.amount);

  void bump(String token, Set<String> names, {bool oldVersion = false}) {
    clock = {
      ...clock,
      'revision': (clock['revision'] as int? ?? 0) + 1,
      'writerToken': token,
      'dirtyEntities': names.toList(),
    };
    if (oldVersion) return;
    final counters = Map<String, dynamic>.from(
      clock[SyncSignalPolicy.entityRevisions] as Map? ?? {},
    );
    for (final name in names) {
      counters[name] = (counters[name] as int? ?? 0) + 1;
    }
    clock['counted'] = (clock['counted'] as int? ?? 0) + 1;
    clock[SyncSignalPolicy.entityRevisions] = counters;
  }
}

/// A device that syncs its ledger like CustomerTransactionSyncService.
class _Device {
  _Device(this.token, this.server) {
    open();
  }

  final String token;
  final _Server server;
  final gate = SyncPullGate(now: () => _time);
  final Map<String, double> rows = {};
  DateTime? cursor;

  double get total => rows.values.fold(0, (sum, a) => sum + a);

  /// Every device has its own storage; the tests share one.
  late final String shop = '$_shop-$token';

  void open() => gate.attach(shop);

  Set<String> hearClock() => gate.onServerClock(
    Map.of(server.clock),
    mine: server.clock['writerToken'] == token,
  );

  void save(String id, double amount, {bool oldVersion = false}) {
    rows[id] = amount;
    server.rows[id] = (amount: amount, at: _time);
    server.bump(token, {_ledger}, oldVersion: oldVersion);
  }

  Future<void> sync({bool fails = false}) async {
    final ask = await gate.begin(shop, _ledger, cursor);
    if (!ask.skip) {
      final from = ask.since?.subtract(const Duration(minutes: 5));
      final found = {
        for (final e in server.rows.entries)
          if (from == null || e.value.at.isAfter(from)) e.key: e.value.amount,
      };
      // Two queries; each costs one read also when it finds nothing.
      server.reads += max(2, found.length + 1);
      if (fails) return;
      rows.addAll(found);
      gate.commit(_ledger);
    }
    // The services move their cursor on every sync, also on a skipped one.
    cursor = _time;
  }
}

void _wait(Duration d) => _time = _time.add(d);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _time = DateTime(2027, 1, 1, 9);
  });

  Future<(_Server, _Device, _Device)> twoDevices() async {
    final server = _Server();
    final a = _Device('a', server)..hearClock();
    final b = _Device('b', server)..hearClock();
    a.save('t-0', 100);
    a.hearClock();
    b.hearClock();
    await a.sync();
    await b.sync();
    server.reads = 0;
    return (server, a, b);
  }

  test('opening screens without a change reads nothing', () async {
    final (server, _, b) = await twoDevices();
    for (var i = 0; i < 50; i++) {
      _wait(const Duration(minutes: 1));
      await b.sync();
    }
    expect(server.reads, 0);
  });

  test('a record of another device arrives after many skipped syncs', () async {
    final (server, a, b) = await twoDevices();
    for (var i = 0; i < 30; i++) {
      _wait(const Duration(minutes: 1));
      await b.sync();
    }
    // Saved long before device B hears about it: its own cursor is past it.
    a.save('t-1', 40);
    for (var i = 0; i < 20; i++) {
      _wait(const Duration(minutes: 1));
      await b.sync();
    }
    expect(b.total, 100);
    expect(b.hearClock(), {_ledger});
    await b.sync();
    expect(b.total, server.total);
  });

  test('a failed download does not count as done', () async {
    final (server, a, b) = await twoDevices();
    a.save('t-1', 40);
    b.hearClock();
    await b.sync(fails: true);
    expect(b.total, 100);
    await b.sync();
    expect(b.total, server.total);
  });

  test('a change during a download is downloaded too', () async {
    final (server, a, b) = await twoDevices();
    a.save('t-1', 40);
    b.hearClock();
    final ask = await b.gate.begin(b.shop, _ledger, b.cursor);
    expect(ask.skip, isFalse);
    a.save('t-2', 5);
    b
      ..hearClock()
      ..gate.commit(_ledger);
    await b.sync();
    expect(b.total, server.total);
  });

  test('several bumps heard as one still name every collection', () async {
    final (server, a, b) = await twoDevices();
    a.save('t-1', 40);
    // The last bump names only another collection.
    server.bump('a', {'products'});
    expect(b.hearClock(), {_ledger, 'products'});
    await b.sync();
    expect(b.total, server.total);
  });

  test('a device on an older app version is noticed', () async {
    final (server, a, b) = await twoDevices();
    a.save('t-1', 40, oldVersion: true);
    b.hearClock();
    await b.sync();
    expect(b.total, server.total);
  });

  test('own uploads are read back at most every five minutes', () async {
    final (server, a, _) = await twoDevices();
    for (var i = 0; i < 60; i++) {
      _wait(const Duration(seconds: 10));
      a.save('own-$i', 1);
      expect(a.hearClock(), isEmpty);
      final before = server.reads;
      await a.sync();
      if (i < 28) expect(server.reads, before, reason: '$i');
    }
    expect(server.reads, greaterThan(0));
  });

  test(
    'a change of another device between own uploads is not hidden',
    () async {
      final (server, a, b) = await twoDevices();
      a.save('own-1', 1);
      b.save('other', 7);
      a.save('own-2', 1);
      // Only the last bump, written by A itself, is heard.
      expect(a.hearClock(), {_ledger});
      await a.sync();
      expect(a.total, server.total);
    },
  );

  test('without the server clock every sync downloads', () async {
    final (server, a, b) = await twoDevices();
    b.gate.onClockLost();
    a.save('t-1', 40);
    await b.sync();
    expect(b.total, server.total);
    final before = server.reads;
    await b.sync();
    expect(server.reads, greaterThan(before));
  });

  test('a record without a signal is found within an hour', () async {
    final (server, _, b) = await twoDevices();
    server.rows['silent'] = (amount: 9, at: _time);
    for (var i = 0; i < 61; i++) {
      _wait(const Duration(minutes: 1));
      await b.sync();
    }
    expect(b.total, server.total);
  });

  test('pull to refresh always asks the server', () async {
    final (server, _, b) = await twoDevices();
    server.rows['silent'] = (amount: 9, at: _time);
    await b.sync();
    expect(b.total, 100);
    b.gate.forget(const [_ledger]);
    await b.sync();
    expect(b.total, server.total);
  });

  test('after a restart an unchanged shop is not downloaded again', () async {
    final (server, a, b) = await twoDevices();
    await Future<void>.delayed(Duration.zero);
    _wait(const Duration(minutes: 20));
    b
      ..open()
      ..hearClock();
    await b.sync();
    expect(server.reads, 0);

    a.save('t-1', 40);
    b
      ..open()
      ..hearClock();
    await b.sync();
    expect(b.total, server.total);
  });

  test('a cleared device or another shop downloads everything', () async {
    final (_, _, b) = await twoDevices();
    expect((await b.gate.begin(b.shop, _ledger, null)).skip, isFalse);
    b.gate.commit(_ledger);
    expect((await b.gate.begin('other', _ledger, _time)).skip, isFalse);
    b.gate.clear();
    expect((await b.gate.begin(b.shop, _ledger, _time)).skip, isFalse);
  });

  test('random use: every device ends with the ledger of the server', () async {
    for (var seed = 0; seed < 300; seed++) {
      final random = Random(seed);
      final server = _Server();
      final devices = [
        for (final t in 'abc'.split('')) _Device(t, server)..hearClock(),
      ];
      for (var step = 0; step < 120; step++) {
        final i = random.nextInt(3);
        final d = devices[i];
        switch (random.nextInt(12)) {
          case 0 || 1 || 2:
            // Device C runs an older version.
            d.save(
              '${d.token}-${random.nextInt(15)}',
              random.nextInt(900) + 1,
              oldVersion: i == 2,
            );
          case 3 || 4 || 5:
            d.hearClock();
          case 6:
            d.gate.onStoredClock();
            d.gate.onClockLost();
          case 7:
            await d.sync(fails: true);
          case 8:
            await Future<void>.delayed(Duration.zero);
            d
              ..open()
              ..hearClock();
          default:
            await d.sync();
        }
        _wait(Duration(seconds: random.nextInt(240)));
      }
      for (final d in devices) {
        d.hearClock();
        // Own records may wait for the five minutes; they are here already.
        await d.sync();
        expect(d.rows.length, server.rows.length, reason: 'seed $seed');
        expect(d.total, server.total, reason: 'seed $seed ${d.token}');
      }
    }
  });

  test('the same unexplained gap downloads everything once a day', () async {
    Future<bool> ask(int server, int local, Duration later) =>
        SyncCursorStore.isNewCountGap(
          _shop,
          'bills',
          serverCount: server,
          localCount: local,
          now: _time.add(later),
        );
    expect(await ask(10, 9, Duration.zero), isTrue);
    expect(await ask(10, 9, const Duration(hours: 2)), isFalse);
    expect(await ask(11, 9, const Duration(hours: 2)), isTrue);
    expect(await ask(11, 9, const Duration(hours: 27)), isTrue);
    await SyncCursorStore.clearCountGap(_shop, 'bills');
    expect(await ask(11, 9, const Duration(hours: 28)), isTrue);
  });

  group('wiring', () {
    String read(String path) => File('lib/$path').readAsStringSync();

    test('every sync service confirms only what it saved', () {
      const names = {
        'customer/data/services/customer': 'customers',
        'customer/data/services/customer_transaction': 'customer_transactions',
        'supplier/data/services/supplier': 'suppliers',
        'supplier/data/services/supplier_transaction': 'supplier_transactions',
        'company/data/services/company': 'companies',
        'product/data/services/product': 'products',
        'inventory_management/data/services/purchase': 'purchases',
        'inventory_management/data/services/purchase_batch': 'purchaseBatches',
        'billing/data/services/bill': 'bills',
        'event_order/data/services/event_order': 'eventOrders',
        'expense/data/services/expense': 'expenses',
        'employee/data/services/salary_slip': 'salary_slips',
      };
      names.forEach((file, name) {
        final source = read('features/${file}_sync_service.dart');
        final commits = RegExp(
          r"SyncPullGate\.instance\.commit\('(\w+)'\)",
        ).allMatches(source).map((m) => m[1]).toSet();
        expect(commits, {name}, reason: file);
        // Another device must hear about an upload also when the download
        // after it fails.
        final download = source.indexOf('= await _pullServerChanges()');
        if (download > 0) {
          final signal = name == 'bills' ? '_signalUpload(' : '.bump(';
          expect(source.indexOf(signal), lessThan(download), reason: file);
        }
      });
    });

    test('a new bill also signals the stock it lowers on the server', () {
      final source = read(
        'features/billing/data/services/bill_sync_service.dart',
      );
      expect(source, contains("{'bills', if (created > 0) 'products'}"));
      expect(source, contains("forget(const ['products'])"));
    });

    test('Billing reads the customers of this device', () {
      final source = read(
        'features/billing/presentation/pages/billing_page.dart',
      );
      final cloud = source.indexOf(".collection('customers')");
      expect(
        source.indexOf('if (localCustomers.isNotEmpty) return;'),
        inInclusiveRange(1, cloud),
      );
    });

    test('a customer without entries does not reload the whole ledger', () {
      final source = read(
        'features/customer/presentation/pages/customer_transactions_page.dart',
      );
      expect(
        source.indexOf('mayLoadFullLedger()'),
        inInclusiveRange(1, source.indexOf('.forceFullRefresh()')),
      );
    });

    test('pulling down a ledger or My GST asks the server', () {
      for (final (file, call) in const [
        (
          'customer/presentation/pages/customer_transactions_page.dart',
          'onRefresh: () => _syncAndLoadTransactions(force: true)',
        ),
        (
          'supplier/presentation/pages/supplier_transactions_page.dart',
          'onRefresh: () => _syncAndLoad(force: true)',
        ),
        ('gst/presentation/pages/gst_module_page.dart', 'force: true'),
      ]) {
        expect(read('features/$file'), contains(call));
      }
    });

    test('a signal that failed is kept and sent again', () {
      final source = read('core/services/sync_signal_service.dart');
      final failed = source.substring(source.indexOf('bump failed'));
      expect(failed, contains('_pendingDirty.addAll(dirtyEntities)'));
      expect(failed, contains('Timer(_retryDelay'));
      // What is being sent stays saved on the device too.
      expect(source, contains('{..._pendingDirty, ..._sending}'));
    });

    test('the cursors are back before a screen can ask for data', () {
      final source = read('core/services/sync_bootstrap.dart');
      expect(
        source.indexOf('await _restorePersistedCursors()'),
        inInclusiveRange(1, source.indexOf('LiveSyncService.instance.start()')),
      );
    });
  });
}
