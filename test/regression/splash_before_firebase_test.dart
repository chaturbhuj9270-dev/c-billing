// The splash page is the first screen and is built before Firebase is ready.
// Anything that needs Firebase there throws: the debugger pauses at every
// start, and a release build shows an error box. Feature: splash-speed.
import 'package:c_billing/core/ui/splash_page.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    // The wide default test font would overflow rows that fit in the app.
    final poppins = FontLoader('Poppins');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      poppins.addFont(
        rootBundle.load('assets/fonts/poppins/poppins/Poppins-$weight.ttf'),
      );
    }
    await poppins.load();
  });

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

  for (final size in const [Size(320, 568), Size(390, 844), Size(1280, 720)]) {
    testWidgets('ends with the company name, not a version, at $size', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const MaterialApp(home: SplashPage()));
      // After the footer has slid in.
      await tester.pump(const Duration(milliseconds: 1600));
      expect(tester.takeException(), isNull);
      final company = find.text('Chaturbhuj Solutions');
      final poweredBy = find.text('Powered by');
      expect(tester.widget<Text>(poweredBy).style!.fontSize, lessThan(9));
      expect(
        tester.getRect(poweredBy).bottom,
        lessThanOrEqualTo(tester.getRect(company).top),
      );
      expect(tester.getRect(company).bottom, lessThanOrEqualTo(size.height));
      expect(find.textContaining('ersion'), findsNothing);

      // Leave before its startup work continues.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 30));
    });
  }
}
