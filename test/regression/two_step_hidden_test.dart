// Two-step verification is not offered in the settings for now, but it keeps
// working for people who already turned it on.
import 'dart:io';

import 'package:c_billing/core/services/two_step_verification_service.dart';
import 'package:c_billing/features/app_tour/tour_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the menu shows it only to people who already use it', () {
    expect(TwoStepVerificationService.offered, isFalse);
    final menu = File(
      'lib/features/dashboard/presentation/pages/flyout_menu.dart',
    ).readAsStringSync();
    expect(
      menu,
      contains('if (TwoStepVerificationService.offered || _twoStepEnabled)'),
    );
  });

  test('no tour talks about it', () {
    for (final tour in TourCatalog.all) {
      for (final desktop in [true, false]) {
        expect(
          tour.stepsFor(desktop: desktop).map((s) => s.title.en),
          isNot(contains('Two-Step Verification')),
        );
      }
    }
  });

  test('login still asks for the code when it is on', () {
    final splash = File('lib/core/ui/splash_page.dart').readAsStringSync();
    expect(splash, contains('_requireLoginOtpIfEnabled(refreshed)'));
    expect(splash, isNot(contains('TwoStepVerificationService.offered')));
  });
}
