// Pending-amount reminders on WhatsApp. Feature: whatsapp-reminders.
import 'dart:convert';
import 'dart:io';

import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/features/customer/data/services/whatsapp_reminder_service.dart';
import 'package:c_billing/features/customer/presentation/pages/whatsapp_reminders_page.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stands in for the server functions.
class FakeServer {
  final calls = <(String, Map<String, dynamic>)>[];
  bool ready = true;
  bool paused = false;
  bool isOwner = true;
  int used = 0;
  Map<String, dynamic>? schedule;
  final agreed = <String, String>{'asha': '919876543210'};
  Map<String, String> reasons = {};
  final history = <Map<String, dynamic>>[];
  final errors = <String, Object>{};

  late final service = WhatsAppReminderService(call: _call);

  List<Map<String, dynamic>> of(String name) => [
    for (final c in calls)
      if (c.$1 == name) c.$2,
  ];

  Future<Object?> _call(
    String name,
    Map<String, dynamic> data,
    Duration _,
  ) async {
    calls.add((name, data));
    final error = errors[name];
    if (error != null) throw error;
    switch (name) {
      case 'getReminderStatus':
        return {
          'ready': ready,
          'paused': paused,
          'isOwner': isOwner,
          'monthlyLimit': 500,
          'monthCount': used,
          'schedule': schedule,
          'agreed': {...agreed},
          'lastRun': null,
          'history': history,
        };
      case 'saveReminderSettings':
        for (final id in data['agree'] as List? ?? []) {
          agreed['$id'] = mobiles['$id']!;
        }
        (data['disagree'] as List? ?? []).forEach(agreed.remove);
        schedule = data['schedule'] as Map<String, dynamic>? ?? schedule;
        return {
          'agreed': {...agreed},
        };
      default:
        final items = data['items'] as List;
        return {
          'sent': items.length - reasons.length,
          'failed': 0,
          'skipped': <String, int>{},
          'details': reasons,
        };
    }
  }
}

const mobiles = {'asha': '919876543210', 'ravi': '919876543211'};

Map<String, dynamic> row(
  String? id,
  String name,
  String contact,
  double pending, {
  bool synced = true,
}) => {
  'id': id ?? 'local_1',
  'serverId': id,
  'firstName': name,
  'lastName': 'Patil',
  'contact': contact,
  'isSynced': synced,
  'currentPendingAmount': pending,
};

List<Map<String, dynamic>> shopRows() => [
  row('asha', 'Asha', '98765 43210', 125000),
  row('ravi', 'Ravi', '09876543211', 2500.5),
  row('paid', 'Paid', '9876543212', 0),
  row('advance', 'Advance', '9876543213', -500),
  row('landline', 'Landline', '020 1234567', 300),
  row(null, 'Offline', '9876543214', 200, synced: false),
];

FirebaseFunctionsException serverError(String code, [String message = '']) =>
    FirebaseFunctionsException(code: code, message: message);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeServer server;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LanguageService.instance.setLanguage('English');
    server = FakeServer();
  });

  Future<List<Map<String, dynamic>>> open(
    WidgetTester tester, {
    Size size = const Size(400, 860),
    bool dark = false,
    List<Map<String, dynamic>>? rows,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final customers = rows ?? shopRows();
    await tester.pumpWidget(
      MaterialApp(
        theme: dark ? AppTheme.dark : AppTheme.light,
        home: WhatsAppRemindersPage(
          customers: () => customers,
          service: server.service,
          loadShop: () async => ('Shree Store', '9000000001'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return customers;
  }

  // Lets the message at the top close, so that no timer is left.
  Future<void> closeToast(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
  }

  // The message at the top closes by itself, so do not wait for it.
  Future<void> showToast(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Finder inSheet(String text) => find.widgetWithText(ElevatedButton, text);

  group('service', () {
    test('mobile numbers follow the same rule as the server', () {
      for (final raw in [
        '9876543210',
        '+91 98765-43210',
        '09876543210',
        '00919876543210',
      ]) {
        expect(WhatsAppReminderService.mobile(raw), '919876543210');
      }
      for (final raw in ['', '12345', '1234567890', '+14155550100']) {
        expect(WhatsAppReminderService.mobile(raw), '');
      }
    });

    test('server answers become plain problems', () {
      ReminderProblem of(String code, [String? message]) =>
          WhatsAppReminderService.problemOf(code, message);
      expect(of('not-found'), ReminderProblem.notStarted);
      expect(
        of('failed-precondition', 'not_ready'),
        ReminderProblem.notStarted,
      );
      expect(
        of('failed-precondition', 'outside_hours'),
        ReminderProblem.outsideHours,
      );
      expect(
        of('failed-precondition', 'shop_details'),
        ReminderProblem.shopDetails,
      );
      expect(of('unavailable'), ReminderProblem.noInternet);
      expect(of('deadline-exceeded'), ReminderProblem.noAnswer);
      expect(of('permission-denied'), ReminderProblem.noAccess);
    });
  });

  testWidgets('lists only customers who owe, highest amount first', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Asha Patil'), findsOneWidget);
    expect(find.text('₹1,25,000'), findsOneWidget);
    expect(find.text('₹2,500.50'), findsOneWidget);
    expect(find.text('Paid Patil'), findsNothing);
    expect(find.text('Advance Patil'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Asha Patil')).dy,
      lessThan(tester.getTopLeft(find.text('Ravi Patil')).dy),
    );
    expect(find.text('500 messages left this month'), findsOneWidget);
  });

  testWidgets('no mobile or not synced cannot be selected', (tester) async {
    await open(tester);
    expect(find.textContaining('No valid mobile number'), findsOneWidget);
    expect(find.textContaining('Waiting for sync'), findsOneWidget);
    await tester.tap(find.text('Landline Patil'));
    await tester.tap(find.text('Offline Patil'));
    await tester.pumpAndSettle();
    expect(find.text('0 selected'), findsOneWidget);
    await tester.tap(find.text('Select All'));
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);
    expect(find.text('Send to 2 · ₹1,27,500.50'), findsOneWidget);
  });

  testWidgets('sends once, only after the agreement is confirmed', (
    tester,
  ) async {
    final rows = await open(tester);
    final before = jsonEncode(rows);
    await tester.tap(find.text('Select All'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send to 2 · ₹1,27,500.50'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hello Asha Patil, this is'), findsOneWidget);
    expect(find.textContaining('from Shree Store'), findsOneWidget);

    // Not confirmed yet: the button does nothing.
    await tester.tap(inSheet('Send to 2'));
    await tester.pumpAndSettle();
    expect(server.of('sendPendingReminders'), isEmpty);

    await tester.ensureVisible(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.tap(inSheet('Send to 2'));
    await showToast(tester);

    expect(server.of('saveReminderSettings').single, {
      'agree': ['ravi'],
    });
    expect(server.of('sendPendingReminders').single, {
      'items': [
        {'id': 'asha', 'amount': 125000.0},
        {'id': 'ravi', 'amount': 2500.5},
      ],
      'language': 'en',
    });
    expect(find.text('2 reminders sent'), findsOneWidget);
    expect(find.text('0 selected'), findsOneWidget);
    // Amounts are only read.
    expect(jsonEncode(rows), before);
    await closeToast(tester);
  });

  testWidgets('cancel sends nothing', (tester) async {
    await open(tester);
    await tester.tap(find.text('Asha Patil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send to 1 · ₹1,25,000'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(server.of('sendPendingReminders'), isEmpty);
    expect(server.of('saveReminderSettings'), isEmpty);
  });

  testWidgets('says who was left out and why', (tester) async {
    server.reasons = {'asha': 'not_synced'};
    await open(tester);
    await tester.tap(find.text('Asha Patil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send to 1 · ₹1,25,000'));
    await tester.pumpAndSettle();
    await tester.tap(inSheet('Send to 1'));
    await tester.pumpAndSettle();
    expect(find.text('No reminder was sent'), findsOneWidget);
    expect(find.text('Amount not synced yet (1)'), findsOneWidget);
  });

  testWidgets('a lost answer is never sent again by itself', (tester) async {
    server.errors['sendPendingReminders'] = serverError('deadline-exceeded');
    await open(tester);
    await tester.tap(find.text('Asha Patil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send to 1 · ₹1,25,000'));
    await tester.pumpAndSettle();
    await tester.tap(inSheet('Send to 1'));
    await showToast(tester);
    expect(find.textContaining('Some reminders may have been sent'), findsOne);
    await closeToast(tester);
    expect(server.of('sendPendingReminders'), hasLength(1));
  });

  testWidgets('a failed agreement stops the sending', (tester) async {
    server.errors['saveReminderSettings'] = serverError('internal');
    await open(tester);
    await tester.tap(find.text('Ravi Patil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send to 1 · ₹2,500.50'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.tap(inSheet('Send to 1'));
    await showToast(tester);
    expect(find.text('Could not save. Please try again.'), findsOneWidget);
    expect(server.of('sendPendingReminders'), isEmpty);
    await closeToast(tester);
  });

  testWidgets('a changed mobile number needs the agreement again', (
    tester,
  ) async {
    server.agreed['asha'] = '919999999999';
    await open(tester, rows: [row('asha', 'Asha', '9876543210', 100)]);
    expect(find.textContaining('Agreement needed'), findsOneWidget);
  });

  testWidgets('the agreement can be taken back', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Stop reminders'));
    await tester.pumpAndSettle();
    await tester.tap(inSheet('Stop reminders'));
    await tester.pumpAndSettle();
    expect(server.of('saveReminderSettings').single, {
      'disagree': ['asha'],
    });
    expect(find.byTooltip('Stop reminders'), findsNothing);
    await closeToast(tester);
  });

  testWidgets('the owner sets a schedule and turns it off', (tester) async {
    await open(tester);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Every month'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '500');
    await tester.tap(find.text('Save schedule'));
    await tester.pumpAndSettle();
    expect(server.schedule, {
      'enabled': true,
      'frequency': 'monthly',
      'day': 1,
      'hour': 10,
      'minAmount': 500.0,
      'language': 'en',
    });
    await closeToast(tester);
    expect(find.textContaining('Every month, Date 1'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(server.schedule!['enabled'], isFalse);
    expect(server.of('sendPendingReminders'), isEmpty);
    await closeToast(tester);
  });

  testWidgets('staff do not see the schedule', (tester) async {
    server.isOwner = false;
    await open(tester);
    expect(find.byType(Switch), findsNothing);
    expect(find.text('Asha Patil'), findsOneWidget);
  });

  for (final paused in [false, true]) {
    testWidgets('cannot send while off (paused $paused)', (tester) async {
      server
        ..ready = false
        ..paused = paused;
      await open(tester);
      expect(
        find.text(
          paused
              ? 'WhatsApp reminders are paused'
              : 'WhatsApp reminders are not started yet',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Asha Patil'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).enabled,
        false,
      );
    });
  }

  testWidgets('says so when there is no server part or no internet', (
    tester,
  ) async {
    server.errors['getReminderStatus'] = serverError('not-found');
    await open(tester);
    expect(find.text('WhatsApp reminders are not started yet'), findsOneWidget);
    server.errors['getReminderStatus'] = serverError('unavailable');
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('No internet connection'), findsOneWidget);
    server.errors.clear();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Asha Patil'), findsOneWidget);
  });

  testWidgets('history shows what happened to each message', (tester) async {
    for (final status in ['read', 'delivered', 'failed', 'unknown']) {
      server.history.add({
        'customerId': 'asha',
        'name': 'Asha',
        'amount': 100,
        'status': status,
        'at': DateTime(2027, 1, 5, 10).millisecondsSinceEpoch,
      });
    }
    await open(tester);
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    for (final text in ['Read', 'Delivered', 'Failed', 'Not confirmed']) {
      expect(find.text(text), findsOneWidget);
    }
  });

  for (final language in ['English', 'Hindi', 'Marathi']) {
    for (final dark in [false, true]) {
      for (final size in const [Size(320, 640), Size(1280, 800)]) {
        testWidgets('fits $size ($language, dark $dark)', (tester) async {
          await LanguageService.instance.setLanguage(language);
          server.ready = false;
          server.schedule = const ReminderSchedule(
            day: 7,
            hour: 19,
            minAmount: 125000,
          ).toMap();
          await open(tester, size: size, dark: dark);
          expect(tester.takeException(), isNull);
          server.ready = true;
          await open(tester, size: size, dark: dark);
          await tester.tap(find.byIcon(Icons.tune_rounded));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.tapAt(const Offset(10, 10));
          await tester.pumpAndSettle();
        });
      }
    }
  }

  test('the preview is the text that Meta approves', () {
    final guide = File('docs/whatsapp-reminders-setup.md').readAsStringSync();
    for (final language in ['English', 'Hindi', 'Marathi']) {
      final text = AppLocalizations.of(
        language,
      ).waMessagePreview('{{1}}', '{{2}}', '{{3}}', '{{4}}', '{{5}}');
      expect(guide, contains(text), reason: language);
      // The server fills the values in this order.
      final numbers = RegExp(
        r'\{\{(\d)\}\}',
      ).allMatches(text).map((m) => m[1]).join();
      expect(numbers, '12345', reason: language);
    }
  });

  test('the app part cannot write the ledger or queue a message', () {
    for (final path in [
      'lib/features/customer/data/services/whatsapp_reminder_service.dart',
      'lib/features/customer/presentation/pages/whatsapp_reminders_page.dart',
    ]) {
      final source = File(path).readAsStringSync();
      for (final word in [
        'OfflineController',
        'LocalDatabase',
        'FirebaseFirestore',
        'Timer.periodic',
        '.snapshots(',
      ]) {
        expect(source, isNot(contains(word)), reason: '$path: $word');
      }
    }
  });
}
