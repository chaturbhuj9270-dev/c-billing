import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Sign-in talks to Firebase directly, so these lock the order of its steps:
/// fast (no repeated or needlessly queued calls) and still safe.
void main() {
  final login = File(
    'lib/features/authentication/presentation/pages/login.dart',
  ).readAsStringSync();
  final gate = File(
    'lib/core/services/active_session_service.dart',
  ).readAsStringSync();

  int at(String source, String text, [int from = 0]) {
    final i = source.indexOf(text, from);
    expect(i, isNonNegative, reason: 'missing: $text');
    return i;
  }

  int count(String source, String text) => text.allMatches(source).length;

  test('tenant load and data guard run once per sign-in', () {
    expect(count(login, '.loadForCurrentUser()'), 1);
    expect(count(login, 'LocalUserDataGuard.ensureBoundToCurrentUser()'), 1);
  });

  test('safety steps keep their order before the app opens', () {
    final token = at(login, 'await tokenRefresh;');
    final gateCall = at(login, 'ActiveSessionService.instance.gateLogin');
    final enter = at(login, 'Future<void> _enterApp(');
    final tenant = at(login, '.loadForCurrentUser()', enter);
    final guard = at(login, 'ensureBoundToCurrentUser()', enter);
    final settings = at(login, '_hydrateOwnerSettings(),', enter);
    final paid = at(login, '.isValidFromPendingAccess(earlyAccess)', enter);
    final settingsReady = at(login, 'await settingsReady;', enter);
    final sync = at(login, 'syncAfterLogin()', enter);
    final open = at(login, 'const OptimizedDashboardPage()', enter);

    expect(token, lessThan(gateCall));
    final order = [tenant, guard, settings, paid, settingsReady, sync, open];
    expect(order, orderedEquals([...order]..sort()));
  });

  test('a failed data guard never opens the app', () {
    expect(login.contains('if (!tenantReady) rethrow;'), isTrue);
  });

  test('GST, unit and product settings are awaited, reports are not', () {
    final start = at(login, 'Future<void> _hydrateOwnerSettings()');
    final awaited = at(login, 'await Future.wait([', start);
    final end = at(login, '.timeout(', awaited);
    final block = login.substring(awaited, end);
    expect(block, contains('productColumns'));
    expect(block, contains('UnitCatalogService.instance.reload()'));
    expect(block, contains('GstSettingsService.instance.reload()'));
    expect(block, isNot(contains('ReportSettingsService')));
  });

  test('session slot is claimed only after two-step and slot checks', () {
    final start = at(gate, 'Future<ActiveSessionGateResult> gateLogin');
    final read = at(gate, 'final occupiedRead = _readServerOccupied(uid);');
    final mfa = at(gate, 'await _mfaAllowsClaim(uid)', start);
    final used = at(gate, 'occupied = await occupiedRead;', start);
    final claim = at(gate, 'await _claimSessionTransactional(', start);
    expect(read, lessThan(mfa));
    expect(mfa, lessThan(used));
    expect(used, lessThan(claim));
  });
}
