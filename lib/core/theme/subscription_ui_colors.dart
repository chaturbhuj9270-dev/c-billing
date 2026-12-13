import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Theme-aware colors for the subscription / premium-plan and payment screens.
///
/// Built from [Brightness] only so contrast rules can be unit-tested without
/// Firebase. Dark mode uses deep charcoal-green surfaces with light text;
/// light mode keeps the polished sage page with dark text. The pricing panel
/// is always a solid deep-green so white on-panel copy stays readable in both
/// themes (avoids light-on-light from translucent washes + dark-theme accents).
class SubscriptionUiColors {
  const SubscriptionUiColors({required this.brightness});

  final Brightness brightness;

  factory SubscriptionUiColors.of(BuildContext context) =>
      SubscriptionUiColors(brightness: Theme.of(context).brightness);

  bool get isDark => brightness == Brightness.dark;

  /// Page backdrop. Dark = near-black charcoal-green; light = soft sage.
  List<Color> get pageGradient => isDark
      ? const [
          Color(0xFF080C0C),
          Color(0xFF0A1210),
          Color(0xFF0E1614),
        ]
      : const [
          Color(0xFFF4F7F4),
          Color(0xFFEAF2EC),
          Color(0xFFF7F8F5),
        ];

  /// Flat fallback when a solid page color is needed (e.g. payment scaffold).
  Color get pageFill => isDark ? AppTheme.darkScaffold : const Color(0xFFEAF2EC);

  Color get title =>
      isDark ? AppTheme.darkTextPrimary : AppTheme.lightText;

  Color get subtitle =>
      isDark ? const Color(0xFFA8B5AE) : AppTheme.grey700;

  Color get body =>
      isDark ? AppTheme.darkTextSecondary : AppTheme.grey700;

  Color get muted =>
      isDark ? AppTheme.darkTextMuted : AppTheme.grey;

  Color get featuresCard =>
      isDark ? AppTheme.darkCard : AppTheme.white.withValues(alpha: 0.92);

  Color get featuresCardBorder => isDark
      ? AppTheme.white.withValues(alpha: 0.12)
      : AppTheme.grey.withValues(alpha: 0.22);

  /// Checkmarks / feature accents — bright enough on white and dark cards.
  Color get featureCheck =>
      isDark ? AppTheme.darkActionBright : AppTheme.greenPrimary;

  Color get featureCheckFill =>
      featureCheck.withValues(alpha: isDark ? 0.22 : 0.14);

  Color get languageChipFill => isDark
      ? AppTheme.white.withValues(alpha: 0.10)
      : AppTheme.white.withValues(alpha: 0.88);

  Color get languageChipBorder => isDark
      ? AppTheme.white.withValues(alpha: 0.22)
      : AppTheme.greenPrimary.withValues(alpha: 0.22);

  Color get languageChipIcon =>
      isDark ? AppTheme.darkTextPrimary : AppTheme.greenPrimaryDark;

  Color get expiryFill =>
      AppTheme.red.withValues(alpha: isDark ? 0.22 : 0.12);

  Color get expiryBorder =>
      AppTheme.red.withValues(alpha: isDark ? 0.55 : 0.30);

  /// Dark mode uses a brighter red so the pill stays readable on charcoal.
  Color get expiryText =>
      isDark ? const Color(0xFFFF8A80) : AppTheme.red700;

  Color get offerFill => isDark
      ? const Color(0xFF5C1A1A).withValues(alpha: 0.85)
      : AppTheme.red.withValues(alpha: 0.12);

  Color get offerBorder =>
      AppTheme.red.withValues(alpha: isDark ? 0.55 : 0.35);

  Color get offerText =>
      isDark ? const Color(0xFFFFAB91) : AppTheme.red700;

  /// Solid deep-green pricing panel (never a translucent wash on sage).
  List<Color> get pricingPanelGradient => isDark
      ? const [
          Color(0xFF1A3A2E),
          Color(0xFF143528),
          Color(0xFF0F2A20),
        ]
      : const [
          Color(0xFF1B4A38),
          Color(0xFF164033),
          Color(0xFF12352B),
        ];

  Color get pricingPanelBorder =>
      AppTheme.white.withValues(alpha: isDark ? 0.16 : 0.14);

  Color get onPricing => AppTheme.white;

  Color get onPricingMuted =>
      AppTheme.white.withValues(alpha: isDark ? 0.78 : 0.72);

  Color get onPricingFaint =>
      AppTheme.white.withValues(alpha: isDark ? 0.55 : 0.45);

  /// CTA sitting on the pricing panel — light fill + deep green text in both
  /// themes so the label stays strong on the solid green card (white-on-#5CAF7F
  /// was only ~2.7:1 and failed readability).
  Color get pricingCtaFill => AppTheme.white;

  Color get pricingCtaText => const Color(0xFF143F30);

  Color get goldOfferFill =>
      const Color(0xFFC9A227).withValues(alpha: isDark ? 0.28 : 0.18);

  Color get goldOfferBorder =>
      const Color(0xFFD4AF37).withValues(alpha: isDark ? 0.65 : 0.45);

  Color get goldOfferText =>
      isDark ? const Color(0xFFF0D78C) : const Color(0xFFE8C96A);

  /// Secondary CTAs (Restore / Call / Email) — opaque fill + strong label so
  /// dark theme never shows faint green on translucent gray wash.
  Color get secondaryButtonFill =>
      isDark ? const Color(0xFF1A2420) : AppTheme.white;

  Color get secondaryButtonBorder => isDark
      ? AppTheme.white.withValues(alpha: 0.28)
      : AppTheme.greenPrimary.withValues(alpha: 0.35);

  Color get secondaryButtonForeground =>
      isDark ? AppTheme.white : AppTheme.greenPrimaryDark;

  /// Relative luminance helper for regression tests (WCAG-style).
  static double relativeLuminance(Color color) {
    double channel(double c) {
      return c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
    }

    return 0.2126 * channel(color.r) +
        0.7152 * channel(color.g) +
        0.0722 * channel(color.b);
  }

  static double contrastRatio(Color foreground, Color background) {
    final l1 = relativeLuminance(foreground);
    final l2 = relativeLuminance(background);
    final lighter = l1 > l2 ? l1 : l2;
    final darker = l1 > l2 ? l2 : l1;
    return (lighter + 0.05) / (darker + 0.05);
  }
}
