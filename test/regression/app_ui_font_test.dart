import 'dart:io';

import 'package:c_billing/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const poppinsAssets = <String>[
    'assets/fonts/poppins/poppins/Poppins-Thin.ttf',
    'assets/fonts/poppins/poppins/Poppins-ThinItalic.ttf',
    'assets/fonts/poppins/poppins/Poppins-ExtraLight.ttf',
    'assets/fonts/poppins/poppins/Poppins-ExtraLightItalic.ttf',
    'assets/fonts/poppins/poppins/Poppins-Light.ttf',
    'assets/fonts/poppins/poppins/Poppins-LightItalic.ttf',
    'assets/fonts/poppins/poppins/Poppins-Regular.ttf',
    'assets/fonts/poppins/poppins/Poppins-Italic.ttf',
    'assets/fonts/poppins/poppins/Poppins-Medium.ttf',
    'assets/fonts/poppins/poppins/Poppins-MediumItalic.ttf',
    'assets/fonts/poppins/poppins/Poppins-SemiBold.ttf',
    'assets/fonts/poppins/poppins/Poppins-SemiBoldItalic.ttf',
    'assets/fonts/poppins/poppins/Poppins-Bold.ttf',
    'assets/fonts/poppins/poppins/Poppins-BoldItalic.ttf',
    'assets/fonts/poppins/poppins/Poppins-ExtraBold.ttf',
    'assets/fonts/poppins/poppins/Poppins-ExtraBoldItalic.ttf',
    'assets/fonts/poppins/poppins/Poppins-Black.ttf',
    'assets/fonts/poppins/poppins/Poppins-BlackItalic.ttf',
  ];

  test('pubspec registers the full Poppins family and no UI Literata', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('family: Poppins'));
    expect(pubspec, isNot(contains('family: Literata')));
    for (final asset in poppinsAssets) {
      expect(File(asset).existsSync(), isTrue, reason: asset);
      expect(pubspec, contains('asset: $asset'));
    }
    expect(pubspec, contains('weight: 100'));
    expect(pubspec, contains('weight: 400'));
    expect(pubspec, contains('weight: 500'));
    expect(pubspec, contains('weight: 600'));
    expect(pubspec, contains('weight: 700'));
    expect(pubspec, contains('weight: 800'));
    expect(pubspec, contains('weight: 900'));
    expect(pubspec, contains('style: italic'));
  });

  test('app theme and splash slogan use Poppins', () {
    final theme = File('lib/core/theme/app_theme.dart').readAsStringSync();
    expect(theme, contains("fontFamily: 'Poppins'"));
    expect(theme, isNot(contains("fontFamily: 'Literata'")));

    final splash = File('lib/core/ui/splash_page.dart').readAsStringSync();
    expect(splash, contains("fontFamily: 'Poppins'"));
    expect(splash, contains('fontStyle: FontStyle.italic'));

    final login = File(
      'lib/features/authentication/presentation/pages/login.dart',
    ).readAsStringSync();
    expect(login, contains("fontFamily: 'Poppins'"));
    expect(login, contains('fontStyle: FontStyle.italic'));
  });

  test('UI screens no longer hardcode the previous font family', () {
    final previousFamily = "fontFamily: '${'Liter'}${'ata'}'";
    final leftovers = <String>[];
    for (final root in [Directory('lib')]) {
      for (final entity in root.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final text = entity.readAsStringSync();
        if (text.contains(previousFamily)) leftovers.add(entity.path);
      }
    }
    expect(leftovers, isEmpty);
  });

  test('Poppins UI text uses one app-wide optical scale', () {
    expect(AppTheme.uiTextScale, 0.90);

    const system = TextScaler.linear(1.25);
    final scaled = AppTheme.uiTextScaler(system);
    expect(scaled.scale(14), closeTo(14 * 1.25 * AppTheme.uiTextScale, 0.001));
    // Headings shrink more than body text; small labels never drop below 10.
    expect(scaled.scale(20), closeTo((12.6 + 6 * 0.7) * 1.25, 0.001));
    expect(scaled.scale(11), closeTo(10 * 1.25, 0.001));
    expect(scaled.scale(8), closeTo(8 * 1.25, 0.001));
    for (var size = 6.0; size < 48; size++) {
      expect(
        AppTheme.uiFontSize(size + 1),
        greaterThanOrEqualTo(AppTheme.uiFontSize(size)),
      );
    }

    final preview = AppTheme.printPreviewTextScaler(scaled);
    expect(preview.scale(20), closeTo(20 * 1.25, 0.001));

    final main = File('lib/main.dart').readAsStringSync();
    expect(main, contains('AppTheme.uiTextScaler(media.textScaler)'));

    final previewSource = File(
      'lib/features/inventory_management/presentation/widgets/barcode_label_preview.dart',
    ).readAsStringSync();
    expect(previewSource, contains('AppTheme.printPreviewTextScaler'));
  });

  test('GST rupee PDF font and barcode sticker Roboto stay specialized', () {
    final gst = File(
      'lib/features/gst/presentation/gst_export_actions.dart',
    ).readAsStringSync();
    expect(gst, contains('assets/fonts/poppins/poppins/Poppins-Regular.ttf'));

    final barcode = File(
      'lib/features/inventory_management/presentation/widgets/barcode_label_preview.dart',
    ).readAsStringSync();
    expect(barcode, contains("fontFamily: 'Roboto'"));
  });
}
