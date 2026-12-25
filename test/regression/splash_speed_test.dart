// Fast app start for a returning user. Feature: splash-speed.
import 'dart:async';
import 'dart:io';

import 'package:c_billing/core/services/startup_answer.dart';
// ignore: depend_on_referenced_packages
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

const _budget = Duration(seconds: 2);
Future<T> _after<T>(int ms, T value) =>
    Future.delayed(Duration(milliseconds: ms), () => value);

void main() {
  group('answerWithin', () {
    // Milliseconds until the answer, the answer, and later server answers.
    (int, String, List<String>) run(
      Future<String> Function() server, {
      String? known,
    }) {
      late (int, String, List<String>) result;
      fakeAsync((async) {
        final late = <String>[];
        int? at;
        String? answer;
        answerWithin<String>(
          server(),
          budget: _budget,
          known: () async => known,
          onLate: late.add,
          onLateError: (e) => late.add('$e'),
        ).then((v) => answer = v, onError: (Object e) => answer = 'error $e')
            .whenComplete(() => at = async.elapsed.inMilliseconds);
        async.elapse(const Duration(seconds: 30));
        result = (at!, answer!, late);
      });
      return result;
    }

    test('uses the server when it answers in time', () {
      final (at, answer, late) = run(() => _after(300, 'server'), known: 'old');
      expect((at, answer), (300, 'server'));
      expect(late, isEmpty);
    });

    test('opens from the last answer, and the server still has its say', () {
      final (at, answer, late) = run(
        () => _after(9000, 'server'),
        known: 'old',
      );
      expect((at, answer), (2000, 'old'));
      expect(late, ['server']);
    });

    test('waits for the server when nothing was confirmed before', () {
      final (at, answer, _) = run(() => _after(5000, 'server'));
      expect((at, answer), (5000, 'server'));
    });

    test('errors stop the start in time, and are reported later', () {
      Future<String> fail(int ms) =>
          _after(ms, '').then((_) => throw 'deactivated');
      expect(run(() => fail(300), known: 'old').$2, 'error deactivated');
      expect(run(() => fail(9000), known: 'old').$3, ['deactivated']);
    });
  });

  group('subscription of a device with a paid window', () {
    (int, bool, int) run({
      required Future<bool> Function() full,
      Future<bool> Function()? document,
      bool lastKnown = true,
    }) {
      late (int, bool, int) result;
      fakeAsync((async) {
        var lateDenies = 0;
        int? at;
        bool? answer;
        warmAccessAnswer(
          full: full(),
          documentAllows: (document ?? () => _after(20000, false))(),
          budget: _budget,
          lastKnown: () => _after(50, lastKnown),
          onLateDeny: () => lateDenies++,
        ).then((v) {
          answer = v;
          at = async.elapsed.inMilliseconds;
        });
        async.elapse(const Duration(seconds: 30));
        result = (at!, answer!, lateDenies);
      });
      return result;
    }

    test('a denial in time keeps the app closed', () {
      expect(run(full: () => _after(900, false)), (900, false, 0));
    });

    test('the paid user document opens without waiting for the function', () {
      expect(
        run(full: () => _after(4000, true), document: () => _after(400, true)),
        (400, true, 0),
      );
    });

    test('a denial after opening still locks the app', () {
      expect(
        run(full: () => _after(4000, false), document: () => _after(400, true)),
        (400, true, 1),
      );
      expect(run(full: () => _after(9000, false)), (2050, true, 1));
    });

    test('a denial while the last window is read is not missed', () {
      expect(run(full: () => _after(2020, false)), (2050, false, 0));
    });

    test('no answer never denies a paid window, or opens an ended one', () {
      expect(run(full: () => Completer<bool>().future), (2050, true, 0));
      expect(
        run(full: () => Completer<bool>().future, lastKnown: false),
        (2050, false, 0),
      );
    });
  });

  test('splash asks the server once and keeps the safe order', () {
    final splash = File('lib/core/ui/splash_page.dart').readAsStringSync();
    final start = splash.indexOf('Future<void> _initializeApp()');
    final flow = splash.substring(start, splash.indexOf('_restoredUser() async'));
    expect(
      flow.indexOf('_startServerChecks();'),
      lessThan(flow.indexOf('isEnabledForUid')),
    );
    expect(
      flow.indexOf('_passActiveSessionGate('),
      lessThan(flow.indexOf('_goToDashboard();')),
    );
    final open = splash.substring(
      splash.indexOf('Future<void> _navigateToDashboard()'),
    );
    final order = [
      '_passActiveSessionGate(',
      'await _prepareSession()',
      '.isSubscriptionValidQuick(',
      'syncAfterLogin()',
      'const OptimizedDashboardPage()',
    ].map(open.indexOf).toList();
    expect(order, [...order]..sort());
    expect(order, isNot(contains(-1)));
  });

  test('refreshing the own device slot is not awaited and never takes it', () {
    final service = File(
      'lib/core/services/active_session_service.dart',
    ).readAsStringSync();
    expect(service, contains('unawaited(_refreshOwnSlot(uid, identity));'));
    expect(service, contains('onlyIfHeld: true,'));
  });
}
