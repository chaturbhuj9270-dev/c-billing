import 'dart:io';

import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/localization/english.dart';
import 'package:c_billing/core/localization/hindi.dart';
import 'package:c_billing/core/localization/marathi.dart';
import 'package:c_billing/core/services/active_session_policy.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/active_session_prompts.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sign-in session copy exists in English, Hindi, and Marathi', () {
    expect(EnglishLocalization.alreadyLoggedInTitle, isNotEmpty);
    expect(HindiLocalization.alreadyLoggedInTitle, isNotEmpty);
    expect(MarathiLocalization.alreadyLoggedInTitle, isNotEmpty);
    expect(EnglishLocalization.signOutOtherDeviceAndContinue, isNotEmpty);
    expect(HindiLocalization.signOutOtherDeviceAndContinue, isNotEmpty);
    expect(MarathiLocalization.signOutOtherDeviceAndContinue, isNotEmpty);
    expect(EnglishLocalization.cancel, isNotEmpty);
    expect(HindiLocalization.cancel, isNotEmpty);
    expect(MarathiLocalization.cancel, isNotEmpty);
  });

  test('blocked sign-in drawer uses shared form-sheet chrome', () {
    final src = File(
      'lib/core/ui/active_session_prompts.dart',
    ).readAsStringSync();
    expect(src.contains('showAppFormSheet'), isTrue);
    expect(src.contains('AppFormSheetScaffold'), isTrue);
    expect(src.contains('AppFormSheetHeader'), isFalse);
    expect(src.contains('AppFormSheetFooter'), isTrue);
    expect(src.contains('AppFormSectionCard'), isTrue);
    expect(src.contains('isDismissible: false'), isTrue);
    expect(src.contains('enableDrag: false'), isTrue);
    expect(src.contains('claimReplacingOtherDevice'), isTrue);
    expect(src.contains('replaceDeviceId: chosen'), isTrue);
    expect(src.contains('Navigator.of(context).pop(false)'), isTrue);
    expect(src.contains('GlassSheetHandle'), isFalse);
    expect(src.contains('GlassFixedSheet'), isFalse);
    expect(src.contains('0xFFB85A28'), isFalse);
    expect(src.contains('AlertDialog('), isFalse);
    expect(src.contains('CustomerTransactionOfflineController'), isFalse);
    expect(src.contains('Timer.periodic'), isFalse);
    expect(src.contains('.snapshots()'), isFalse);
  });

  testWidgets('blocked sign-in drawer matches other drawers in light and dark', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Future<void> openSheet(ThemeData theme) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: TextButton(
                  onPressed: () {
                    ActiveSessionPrompts.showBlockedDialog(
                      context: context,
                      localizations: AppLocalizations('English'),
                      deviceName: 'Pixel 8',
                      uid: 'uid-1',
                      devices: const [
                        ActiveSessionSnapshot(
                          deviceId: 'phone-a',
                          deviceName: 'Pixel 8',
                          platform: 'android',
                        ),
                        ActiveSessionSnapshot(
                          deviceId: 'phone-b',
                          deviceName: 'iPhone 15',
                          platform: 'ios',
                        ),
                      ],
                    );
                  },
                  child: const Text('open'),
                ),
              );
            },
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    for (final theme in [AppTheme.light, AppTheme.dark]) {
      await openSheet(theme);
      expect(find.byType(AppFormSheetScaffold), findsOneWidget);
      expect(find.byType(AppFormSheetHeader), findsOneWidget);
      expect(find.byType(AppFormSheetFooter), findsOneWidget);
      expect(find.byType(AppFormSectionCard), findsOneWidget);
      expect(find.byType(GlassSheetHandle), findsNothing);
      expect(find.text("You're signed in on two devices"), findsOneWidget);
      expect(find.text('Pixel 8'), findsOneWidget);
      expect(find.text('iPhone 15'), findsOneWidget);
      expect(find.text(EnglishLocalization.cancel), findsOneWidget);
      expect(
        find.text(EnglishLocalization.signOutOtherDeviceAndContinue),
        findsOneWidget,
      );

      await tester.tap(find.text('iPhone 15'));
      await tester.pump();
      await tester.tap(find.text(EnglishLocalization.cancel));
      await tester.pumpAndSettle();
      expect(find.byType(AppFormSheetScaffold), findsNothing);
    }
  });

  testWidgets('phone drawer shows sign-in time and an untruncated action', (
    tester,
  ) async {
    final poppins = FontLoader('Poppins');
    for (final weight in ['Regular', 'Medium', 'Bold', 'ExtraBold']) {
      poppins.addFont(
        rootBundle.load('assets/fonts/poppins/poppins/Poppins-$weight.ttf'),
      );
    }
    await poppins.load();
    tester.view.physicalSize = const Size(358, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    for (final language in ['English', 'Hindi', 'Marathi']) {
      final localizations = AppLocalizations(language);
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(language),
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: AppTheme.uiTextScaler(TextScaler.noScaling),
            ),
            child: child!,
          ),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => ActiveSessionPrompts.showBlockedDialog(
                context: context,
                localizations: localizations,
                deviceName: '',
                uid: 'uid-1',
                devices: [
                  ActiveSessionSnapshot(
                    deviceId: 'a',
                    deviceName: 'motorola edge 60 pro',
                    platform: 'android',
                    loggedInAt: DateTime(2026, 12, 23, 20, 25),
                  ),
                  const ActiveSessionSnapshot(
                    deviceId: 'b',
                    deviceName: 'MacBook Pro',
                    platform: 'macos',
                  ),
                ],
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.textContaining('23 Dec, 8:25 PM'), findsOneWidget);
      expect(find.text(localizations.signedInToThisAccount), findsOneWidget);
      expect(find.byIcon(Icons.computer_rounded), findsOneWidget);

      ElevatedButton action() =>
          tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(action().onPressed, isNull);
      await tester.tap(find.text('MacBook Pro'));
      await tester.pump();
      expect(action().onPressed, isNotNull);

      final label = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byType(ElevatedButton),
          matching: find.byType(RichText),
        ),
      );
      expect(
        label.getMaxIntrinsicWidth(double.infinity),
        lessThanOrEqualTo(label.size.width + 0.5),
        reason: '$language action label is truncated',
      );
    }
  });
}
