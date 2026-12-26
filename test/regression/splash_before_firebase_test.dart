// The splash page is the first screen and is built before Firebase is ready.
// Anything that needs Firebase there throws: the debugger pauses at every
// start, and a release build shows an error box. Feature: splash-speed.
import 'package:c_billing/core/ui/splash_page.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('opens while Firebase has not started', (tester) async {
    SharedPreferences.setMockInitialValues({});
    expect(Firebase.apps, isEmpty);
    await tester.pumpWidget(const MaterialApp(home: SplashPage()));
    expect(tester.takeException(), isNull);
    expect(find.byType(SplashPage), findsOneWidget);
    expect(find.byType(ErrorWidget), findsNothing);

    // Leave before its startup work continues.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  });
}
