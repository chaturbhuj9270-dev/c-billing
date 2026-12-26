import 'dart:async';
import 'dart:io';

import 'package:c_billing/core/ui/owner_settings_gate.dart';
import 'package:c_billing/features/authentication/presentation/widgets/landing_preview.dart';
import 'package:flutter/material.dart';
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
    final gateCall = at(login, 'ActiveSessionService.instance.gateLogin');
    final enter = at(login, 'Future<void> _enterApp(');
    final tenant = at(login, 'await tenantLoad;', enter);
    final guard = at(login, 'ensureBoundToCurrentUser()', enter);
    final settings = at(login, '_hydrateOwnerSettings());', enter);
    final paid = at(login, '.isValidFromPendingAccess(', enter);
    final open = at(login, 'pushReplacement(_landing())', enter);

    expect(gateCall, lessThan(enter));
    final order = [tenant, guard, settings, paid, open];
    expect(order, orderedEquals([...order]..sort()));
  });

  test('questions that do not depend on each other are asked together', () {
    final first = at(login, 'TwoStepVerificationService.instance.readEnabled(');
    for (final question in [
      'subscription.fetchAccessFromApi(force: true)',
      'subscription.readAccessDoc()',
      'ActiveSessionService.instance.readSlots(uid)',
      '.loadForCurrentUser()',
    ]) {
      expect(at(login, question), lessThan(first), reason: question);
    }
  });

  test('the sync waits for the paid answer and the settings', () {
    final wait = at(
      login,
      'Future.wait<void>([earlyAccess, settingsReady]).then(',
    );
    expect(at(login, 'await syncAfterLogin();'), greaterThan(wait));
    expect(count(login, 'syncAfterLogin()'), 1);
  });

  test('an unknown two-step setting is checked again by the gate', () {
    expect(login, contains('twoStepOff: twoStep == false,'));
    expect(gate, contains('twoStepOff || await _mfaAllowsClaim(uid)'));
  });

  test('a refused sign-in leaves no shop behind', () {
    expect(count(login, 'AccessControlService.instance.clear();'), 2);
  });

  test('a late claim is atomic, and sign-out waits for it', () {
    final claim = at(gate, 'Future<void> _claimFreeSlot(');
    final refresh = at(gate, 'Future<void> _refreshOwnSlot(');
    expect(
      gate.substring(claim, refresh),
      contains('await _claimSessionTransactional('),
    );
    final clear = at(gate, 'Future<bool> clearIfOwned(');
    expect(
      at(gate, 'await _pendingClaim?.timeout(', clear),
      lessThan(at(gate, '_db.runTransaction(', clear)),
    );
  });

  testWidgets('pages that calculate wait for the settings', (tester) async {
    final settings = Completer<void>();
    OwnerSettingsGate.waitFor(settings.future);
    const page = MaterialApp(home: OwnerSettingsGate(child: Text('Bill')));
    await tester.pumpWidget(page);
    expect(find.text('Bill'), findsNothing);
    settings.completeError('no internet');
    await tester.pump();
    await tester.pump();
    expect(find.text('Bill'), findsOneWidget);

    // Loaded: the next page opens without a loader.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(page);
    expect(find.text('Bill'), findsOneWidget);
  });

  testWidgets('the landing preview fits and takes no taps', (tester) async {
    addTearDown(tester.view.reset);
    for (final size in const [
      Size(320, 568),
      Size(412, 915),
      Size(1400, 900),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Stack(
            children: [
              Positioned.fill(child: GestureDetector(onTap: () => taps++)),
              const Positioned.fill(child: LandingPreview(label: 'Opening')),
            ],
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      await tester.tapAt(size.center(Offset.zero));
      expect(taps, 0);
    }
  });

  test('the landing preview shows from the tap, over the kept form', () {
    final build = login.substring(at(login, 'Widget build(BuildContext'));
    expect(
      at(build, '_buildLogin(context),'),
      lessThan(at(build, 'if (_loading)')),
    );
    expect(
      build,
      contains('LandingPreview(label: _localizations.openingYourShop)'),
    );
  });

  test('every page but the first two is behind the settings gate', () {
    final dashboard = File(
      'lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart',
    ).readAsStringSync();
    expect('??= _gatedPane('.allMatches(dashboard), hasLength(2));
    // Billing opens first and loads its own GST setting.
    expect(
      dashboard,
      contains(
        'index == WebShell.billing\n'
        '      ? _createWebPane(index)\n'
        '      : OwnerSettingsGate(child: _createWebPane(index));',
      ),
    );
    final billing = File(
      'lib/features/billing/presentation/pages/billing_page.dart',
    ).readAsStringSync();
    expect(billing, contains('await GstSettingsService.instance.init();'));
    expect(billing, isNot(contains('UnitCatalogService')));
    expect(billing, isNot(contains('ProductSettingsService')));
    expect(dashboard, isNot(contains('??= _createWebPane(')));
    // Phones also open these pages from Quick Actions and the side menu.
    expect(
      File('lib/common_widgets/quick_actions_overlay.dart').readAsStringSync(),
      contains('showAppPage(context, OwnerSettingsGate(child: page));'),
    );
    final menu = File(
      'lib/features/dashboard/presentation/pages/flyout_menu.dart',
    ).readAsStringSync();
    for (final page in ['UnifiedReportsPage', 'GstModulePage']) {
      expect(menu, contains('OwnerSettingsGate(child: $page())'));
    }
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
    final read = at(
      gate,
      'final occupiedRead = slots ?? _readServerOccupied(uid);',
    );
    final mfa = at(gate, 'await _mfaAllowsClaim(uid)', start);
    final used = at(gate, 'occupied = await occupiedRead;', start);
    final claim = at(gate, 'await _claimSessionTransactional(', start);
    expect(read, lessThan(mfa));
    expect(mfa, lessThan(used));
    expect(used, lessThan(claim));
  });
}
