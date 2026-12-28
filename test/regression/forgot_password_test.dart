import 'dart:async';
import 'dart:io';

import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/services/password_reset_service.dart';
import 'package:c_billing/features/authentication/presentation/pages/forgot_password_page.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server extends PasswordResetService {
  _Server({this.serverError, this.linkError});

  Object? serverError;
  Object? linkError;
  final calls = <String>[];

  @override
  Future<void> callServer(String name, Map<String, dynamic> data) async {
    calls.add('$name $data');
    if (serverError != null) throw serverError!;
  }

  @override
  Future<void> sendFirebaseLink(String email, String languageCode) async {
    calls.add('link $email $languageCode');
    if (linkError != null) throw linkError!;
  }

  @override
  Future<void> updateRemembered(String email, String password) async =>
      calls.add('remember $email');
}

FirebaseFunctionsException _error(String code, [String? reason]) =>
    FirebaseFunctionsException(
      code: code,
      message: code,
      details: reason == null ? null : {'reason': reason},
    );

Matcher _throws(PasswordResetError error) => throwsA(
  isA<PasswordResetException>().having((e) => e.error, 'error', error),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('service', () {
    test('uses the code when the server sends it', () async {
      final server = _Server();
      expect(
        await server.request('a@b.in', 'English'),
        PasswordResetStep.enterCode,
      );
      expect(server.calls.where((c) => c.startsWith('link')), isEmpty);
    });

    test('uses the link when no code can be sent', () async {
      for (final error in <Object>[
        _error('not-found'), // Server part not published yet.
        _error('failed-precondition', 'no-mail'),
        UnimplementedError(), // Windows.
      ]) {
        final server = _Server(serverError: error);
        expect(
          await server.request('a@b.in', 'Marathi'),
          PasswordResetStep.openLink,
        );
        expect(server.calls.last, 'link a@b.in mr');
      }
    });

    test('the link comes from the server, else from Firebase', () async {
      final server = _Server();
      await server.sendLink('a@b.in', 'Hindi');
      expect(server.calls, hasLength(1));
      expect(server.calls.single, contains('link: true'));

      server.serverError = _error('failed-precondition', 'no-mail');
      await server.sendLink('a@b.in', 'Hindi');
      expect(server.calls.last, 'link a@b.in hi');

      server.calls.clear();
      server.serverError = TimeoutException('slow');
      await expectLater(
        server.sendLink('a@b.in', 'Hindi'),
        _throws(PasswordResetError.network),
      );
      expect(server.calls, hasLength(1));
    });

    test('a slow server does not also send a link', () async {
      final server = _Server(serverError: TimeoutException('slow'));
      await expectLater(
        server.request('a@b.in', 'English'),
        _throws(PasswordResetError.network),
      );
      expect(server.calls, hasLength(1));
    });

    test('never tells that an account does not exist', () async {
      final server = _Server(
        serverError: _error('not-found'),
        linkError: FirebaseAuthException(code: 'user-not-found'),
      );
      expect(
        await server.request('a@b.in', 'English'),
        PasswordResetStep.openLink,
      );
    });

    test('a wrong code keeps the remembered password', () async {
      final server = _Server(serverError: _error('permission-denied', 'code'));
      await expectLater(
        server.confirm(email: 'a@b.in', code: '123456', newPassword: 'secret'),
        _throws(PasswordResetError.code),
      );
      expect(server.calls, hasLength(1));
      server.serverError = null;
      await server.confirm(
        email: 'a@b.in',
        code: '123456',
        newPassword: 'secret',
      );
      expect(server.calls.last, 'remember a@b.in');
    });
  });

  String? result;
  Future<void> open(WidgetTester tester, _Server server, {String email = ''}) async {
    result = null;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await Navigator.of(context)
                .push<String>(
                  MaterialPageRoute(
                    builder: (_) =>
                        ForgotPasswordPage(email: email, service: server),
                  ),
                ),
            child: const Text('login'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('login'));
    await tester.pumpAndSettle();
  }

  Finder field(String name) => find.byKey(ValueKey('reset-$name'));
  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.tap(find.text(text));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets('email, code, new password, back to sign in', (tester) async {
    final server = _Server();
    await open(tester, server);
    await tapText(tester, 'Send code');
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(server.calls, isEmpty);

    await tester.enterText(field('email'), ' owner@shop.in ');
    await tapText(tester, 'Send code');
    expect(server.calls.single, contains('email: owner@shop.in,'));
    expect(find.text('owner@shop.in'), findsOneWidget);
    expect(find.textContaining('Resend in'), findsOneWidget);

    await tester.enterText(field('code'), '123456');
    await tester.enterText(field('password'), 'secret1');
    await tester.enterText(field('confirm'), 'secret2');
    await tapText(tester, 'Reset password');
    expect(find.text('Passwords do not match'), findsOneWidget);
    expect(server.calls, hasLength(1));

    server.serverError = _error('permission-denied', 'code');
    await tester.enterText(field('confirm'), 'secret1');
    await tapText(tester, 'Reset password');
    expect(find.textContaining('wrong or has expired'), findsOneWidget);

    server.serverError = null;
    await tester.enterText(field('code'), '654321');
    await tapText(tester, 'Reset password');
    await tester.pump(const Duration(seconds: 1));
    expect(server.calls[2], contains('otp: 654321, newPassword: secret1'));
    expect(result, 'owner@shop.in');
    await close(tester);
  });

  testWidgets('without email codes the user gets the link steps', (
    tester,
  ) async {
    await open(
      tester,
      _Server(serverError: _error('not-found')),
      email: 'owner@shop.in',
    );
    await tapText(tester, 'Send code');
    expect(find.text('Check your email'), findsOneWidget);
    expect(field('code'), findsNothing);
    await tapText(tester, 'Back to login');
    await tester.pump(const Duration(seconds: 1));
    expect(result, 'owner@shop.in');
    await close(tester);
  });

  testWidgets('sending again waits one minute', (tester) async {
    final server = _Server();
    await open(tester, server, email: 'owner@shop.in');
    await tapText(tester, 'Send code');
    expect(find.text('Send again'), findsNothing);
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tapText(tester, 'Send again');
    expect(server.calls, hasLength(2));
    await close(tester);
  });

  for (final language in ['English', 'Hindi', 'Marathi']) {
    for (final (size, dark) in [
      (const Size(320, 568), false),
      (const Size(390, 844), true),
      (const Size(1280, 720), false),
    ]) {
      testWidgets('fits $language $size dark=$dark', (tester) async {
        await LanguageService.instance.setLanguage(language);
        addTearDown(() => LanguageService.instance.setLanguage('English'));
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final l10n = AppLocalizations(language);
        final server = _Server();
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              brightness: dark ? Brightness.dark : Brightness.light,
            ),
            home: ForgotPasswordPage(email: 'owner@shop.in', service: server),
          ),
        );
        await tapText(tester, l10n.resetSendCode);
        expect(find.text(l10n.resetPasswordAction), findsOneWidget);
        expect(tester.takeException(), isNull);
        await close(tester);
      });
    }
  }

  test('the login page opens the reset, not the change password page', () {
    final login = File(
      'lib/features/authentication/presentation/pages/login.dart',
    ).readAsStringSync();
    expect(login, contains('ForgotPasswordPage(email:'));
    expect(login, isNot(contains('ChangePasswordPage')));
  });
}
