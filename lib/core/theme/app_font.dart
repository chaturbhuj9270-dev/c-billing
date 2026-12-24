import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

/// Fonts the user can pick in the Theme drawer. All are bundled, so they work
/// offline, and all contain the ₹ sign.
enum AppFont {
  poppins('Poppins'),
  inter('Inter'),
  dmSans('DM Sans', 'DMSans'),
  plusJakartaSans('Plus Jakarta', 'PlusJakartaSans'),
  manrope('Manrope'),
  figtree('Figtree'),
  nunitoSans('Nunito Sans', 'NunitoSans'),
  rubik('Rubik');

  const AppFont(this.label, [String? family]) : family = family ?? label;

  /// Name shown to the user.
  final String label;

  /// Family name in pubspec.yaml.
  final String family;

  /// The selected font. Only ThemeService changes it.
  static AppFont current = AppFont.poppins;

  static AppFont fromStorage(String? value) =>
      values.asNameMap()[value] ?? AppFont.poppins;

  /// Open Font License texts for the app's licence page.
  static void registerLicenses() {
    LicenseRegistry.addLicense(() async* {
      for (final font in values) {
        if (font == AppFont.poppins) continue;
        final text = await rootBundle.loadString(
          'assets/fonts/ui/${font.family}/OFL.txt',
        );
        yield LicenseEntryWithLineBreaks([font.label], text);
      }
      yield LicenseEntryWithLineBreaks(
        const ['IBM Plex Sans Condensed'],
        await rootBundle.loadString('assets/fonts/receipt/OFL.txt'),
      );
    });
  }
}

/// [TextStyle] for app text. Screens write `fontFamily: 'Poppins'` as the
/// default app font and get the font selected in the Theme drawer. The value is
/// read when text is drawn, so styles can stay `const`.
///
/// Poppins stays the fallback because it also has the Hindi and Marathi
/// letters, which the other fonts do not.
class AppTextStyle extends TextStyle {
  const AppTextStyle({
    super.inherit,
    super.color,
    super.backgroundColor,
    super.fontSize,
    super.fontWeight,
    super.fontStyle,
    super.letterSpacing,
    super.wordSpacing,
    super.textBaseline,
    super.height,
    super.leadingDistribution,
    super.locale,
    super.foreground,
    super.background,
    super.shadows,
    super.fontFeatures,
    super.fontVariations,
    super.decoration,
    super.decorationColor,
    super.decorationStyle,
    super.decorationThickness,
    super.debugLabel,
    super.fontFamily,
    super.overflow,
  }) : super(fontFamilyFallback: const ['Poppins']);

  @override
  String? get fontFamily {
    final family = super.fontFamily;
    return family == 'Poppins' ? AppFont.current.family : family;
  }
}
