import 'dart:async';
import 'dart:io';

import 'package:c_billing/core/services/phone_login_service.dart';
import 'package:c_billing/features/authentication/presentation/pages/signup.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server extends PhoneLoginService {
  const _Server(this.answer);
  final Object? answer;

  @override
  Future<String?> callServer(Map<String, dynamic> data) async {
    if (answer is String?) return answer as String?;
    throw answer!;
  }
}

FirebaseFunctionsException _error(String code, [String? reason]) =>
    FirebaseFunctionsException(
      code: code,
      message: code,
      details: reason == null ? null : {'reason': reason},
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('contact number sign-in', () {
    test('a number is recognised however it is typed, an email is not', () {
      for (final typed in [
        '9876543210',
        '+91 98765 43210',
        '09876543210',
        '91-9876543210',
      ]) {
        expect(PhoneLoginService.normalize(typed), '9876543210');
      }
      for (final typed in ['', '12345', '1234567890', '9876543210@a.in']) {
        expect(PhoneLoginService.normalize(typed), isNull);
      }
    });

    test('gives the email the server answers', () async {
      expect(
        await const _Server('a@b.in').emailFor('9876543210', 'x'),
        'a@b.in',
      );
    });

    test('every failure has its own clear message', () async {
      final cases = <Object?, PhoneLoginError>{
        _error('permission-denied', 'wrong'): PhoneLoginError.wrong,
        _error('resource-exhausted', 'too-many'): PhoneLoginError.tooMany,
        _error('failed-precondition', 'many'): PhoneLoginError.useEmail,
        _error('not-found'): PhoneLoginError.useEmail, // Not published yet.
        _error('unavailable'): PhoneLoginError.network,
        TimeoutException('slow'): PhoneLoginError.network,
        UnimplementedError(): PhoneLoginError.useEmail, // Windows.
        null: PhoneLoginError.useEmail,
      };
      for (final MapEntry(key: answer, value: error) in cases.entries) {
        await expectLater(
          _Server(answer).emailFor('9876543210', 'x'),
          throwsA(
            isA<PhoneLoginException>().having((e) => e.error, 'error', error),
          ),
          reason: '$answer',
        );
      }
    });

    test('login uses the real email from then on, and all its checks', () {
      final login = File(
        'lib/features/authentication/presentation/pages/login.dart',
      ).readAsStringSync();
      final resolve = login.indexOf('emailOrPhone = await');
      final signIn = login.indexOf('.signInWithEmailAndPassword(');
      final gate = login.indexOf('.gateLogin(');
      expect(resolve, isNonNegative);
      expect(resolve, lessThan(signIn));
      expect(signIn, lessThan(gate));
      expect('signInWithEmailAndPassword('.allMatches(login).length, 1);
      expect('hintText'.allMatches(login), isNotEmpty);
      expect('_localizations.emailOrContact,'.allMatches(login).length, 2);
    });
  });

  group('sign up page', () {
    Finder field(String name) => find.byKey(ValueKey('signup-$name'));

    Future<void> open(
      WidgetTester tester, {
      Future<void> Function()? create,
      Size size = const Size(390, 844),
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SignupPage(createAccount: create),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    Future<void> press(WidgetTester tester, String text) async {
      await tester.ensureVisible(find.text(text));
      await tester.tap(find.text(text));
      await tester.pump(const Duration(milliseconds: 300));
    }

    Future<void> toLoginStep(WidgetTester tester) async {
      await tester.enterText(field('first'), 'Asha');
      await tester.enterText(field('contact'), '+91 98765 43210');
      await press(tester, 'Continue');
    }

    Future<void> fillLogin(WidgetTester tester) async {
      await tester.enterText(field('email'), 'asha@example.com');
      await tester.enterText(field('password'), 'secret1');
      await tester.enterText(field('confirm'), 'secret1');
    }

    testWidgets('step 1 needs a name and a valid number', (tester) async {
      await open(tester);
      await press(tester, 'Continue');
      expect(find.text('First name cannot be empty'), findsOneWidget);
      expect(find.text('Enter a valid 10-digit phone number'), findsOneWidget);
      await toLoginStep(tester);
      expect(field('email'), findsOneWidget);
      expect(find.text('Step 2 of 2'), findsOneWidget);
    });

    testWidgets('step 2 checks email, password and confirmation', (
      tester,
    ) async {
      var calls = 0;
      await open(tester, create: () async => calls++);
      await toLoginStep(tester);
      await tester.enterText(field('email'), 'asha@');
      await tester.enterText(field('password'), '12345');
      await tester.enterText(field('confirm'), '123456');
      await press(tester, 'Create Account');
      expect(find.text('Enter a valid email address'), findsOneWidget);
      expect(
        find.text('Password must be at least 6 characters'),
        findsOneWidget,
      );
      expect(find.text('Passwords do not match'), findsOneWidget);
      expect(calls, 0);
    });

    testWidgets('tapping twice creates one account, and back waits', (
      tester,
    ) async {
      var calls = 0;
      await open(
        tester,
        create: () {
          calls++;
          return Completer<void>().future;
        },
      );
      await toLoginStep(tester);
      await fillLogin(tester);
      await press(tester, 'Create Account');
      await tester.tap(find.byType(ElevatedButton), warnIfMissed: false);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(calls, 1);
      expect(field('email'), findsOneWidget);
    });

    testWidgets('an email in use is said at the field until it is changed', (
      tester,
    ) async {
      const message = 'This email already has an account. Sign in instead.';
      await open(
        tester,
        create: () async =>
            throw FirebaseAuthException(code: 'email-already-in-use'),
      );
      await toLoginStep(tester);
      await fillLogin(tester);
      await press(tester, 'Create Account');
      expect(find.text(message), findsOneWidget);
      await tester.enterText(field('email'), 'new@example.com');
      await tester.pump();
      expect(find.text(message), findsNothing);
    });

    testWidgets('back goes to step 1 with the entries, then leaves', (
      tester,
    ) async {
      await open(tester);
      await toLoginStep(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Asha'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('open'), findsOneWidget);
    });

    testWidgets('fits small phones, landscape, tablets and desktop', (
      tester,
    ) async {
      for (final size in const [
        Size(320, 568),
        Size(740, 360),
        Size(820, 1180),
        Size(1440, 900),
      ]) {
        await open(tester, size: size);
        await toLoginStep(tester);
        await tester.enterText(field('password'), 'Secret-2026');
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '$size');
        expect(find.text('Strong password'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      }
    });

    test('the saved profile and its safety steps are unchanged', () {
      final source = File(
        'lib/features/authentication/presentation/pages/signup.dart',
      ).readAsStringSync();
      for (final line in [
        "'firstName':",
        "'middleName':",
        "'lastName':",
        "'address':",
        "'email': email,",
        "'contact': contact,",
        "'createdAt': FieldValue.serverTimestamp(),",
        "'subscriptionDate': null,",
        "'subscriptionStatus': 'inactive',",
        "'emailVerifiedAtSignup': false,",
        "'employeeLoginLimit': 1,",
      ]) {
        expect(source, contains(line));
      }
      final order = [
        '.createUserWithEmailAndPassword(',
        'AccessControlService.instance.clear()',
        'clearAccessCache()',
        'getIdToken(true)',
        ".collection('users')",
        'cacheTrialStartLocally(',
        '.sendEmailVerification()',
      ].map(source.indexOf).toList();
      expect(order, everyElement(isNonNegative));
      expect(order, orderedEquals([...order]..sort()));
    });
  });
}
