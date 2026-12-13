import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/theme/subscription_ui_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SubscriptionUiColors contrast', () {
    const dark = SubscriptionUiColors(brightness: Brightness.dark);
    const light = SubscriptionUiColors(brightness: Brightness.light);

    test('dark page is deep charcoal, not light sage', () {
      for (final c in dark.pageGradient) {
        expect(
          SubscriptionUiColors.relativeLuminance(c),
          lessThan(0.08),
          reason: 'dark page color $c must stay near-black',
        );
      }
      expect(dark.pageFill, AppTheme.darkScaffold);
      // Regression: never ship the old hardcoded light sage page in dark mode.
      expect(dark.pageFill, isNot(const Color(0xFFE8E8E4)));
      expect(dark.pageFill, isNot(AppTheme.paletteFFE8E8E4));
    });

    test('title/subtitle stay readable on the page in both themes', () {
      final darkPage = dark.pageGradient.first;
      final lightPage = light.pageGradient.first;

      expect(
        SubscriptionUiColors.contrastRatio(dark.title, darkPage),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        SubscriptionUiColors.contrastRatio(dark.subtitle, darkPage),
        greaterThanOrEqualTo(3.0),
      );
      expect(
        SubscriptionUiColors.contrastRatio(light.title, lightPage),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        SubscriptionUiColors.contrastRatio(light.subtitle, lightPage),
        greaterThanOrEqualTo(3.0),
      );
    });

    test('pricing panel is solid deep green with light on-panel text', () {
      for (final theme in [dark, light]) {
        for (final c in theme.pricingPanelGradient) {
          expect(
            SubscriptionUiColors.relativeLuminance(c),
            lessThan(0.12),
            reason: 'pricing panel must not be a translucent light wash',
          );
          expect(
            SubscriptionUiColors.contrastRatio(theme.onPricing, c),
            greaterThanOrEqualTo(4.5),
          );
        }
        expect(
          SubscriptionUiColors.contrastRatio(
            theme.pricingCtaText,
            theme.pricingCtaFill,
          ),
          greaterThanOrEqualTo(3.0),
        );
      }
    });

    test('feature checkmarks contrast against the features card', () {
      final darkCard = dark.featuresCard.withValues(alpha: 1);
      final lightCard = light.featuresCard.withValues(alpha: 1);
      expect(
        SubscriptionUiColors.contrastRatio(dark.featureCheck, darkCard),
        greaterThanOrEqualTo(2.5),
        reason: 'checkmarks must not be faint wash-outs',
      );
      expect(
        SubscriptionUiColors.contrastRatio(light.featureCheck, lightCard),
        greaterThanOrEqualTo(2.5),
        reason: 'checkmarks must not be faint wash-outs',
      );
    });

    test('expiry and offer text stay readable on the page in both themes', () {
      // Pills are translucent; assert text vs page (what the eye composites).
      expect(
        SubscriptionUiColors.contrastRatio(
          dark.expiryText,
          dark.pageGradient.first,
        ),
        greaterThanOrEqualTo(3.0),
      );
      expect(
        SubscriptionUiColors.contrastRatio(
          light.expiryText,
          light.pageGradient.first,
        ),
        greaterThanOrEqualTo(3.0),
      );
      expect(
        SubscriptionUiColors.contrastRatio(
          dark.offerText,
          dark.pageGradient.first,
        ),
        greaterThanOrEqualTo(3.0),
      );
      expect(
        SubscriptionUiColors.contrastRatio(
          light.offerText,
          light.pageGradient.first,
        ),
        greaterThanOrEqualTo(3.0),
      );
    });

    test('language chip icon contrasts with page in both themes', () {
      expect(
        SubscriptionUiColors.contrastRatio(
          dark.languageChipIcon,
          dark.pageGradient.first,
        ),
        greaterThanOrEqualTo(3.0),
      );
      expect(
        SubscriptionUiColors.contrastRatio(
          light.languageChipIcon,
          light.pageGradient.first,
        ),
        greaterThanOrEqualTo(3.0),
      );
    });

    test('secondary payment buttons stay readable in both themes', () {
      // Regression: translucent white fill + soft green text washed out in dark.
      expect(
        SubscriptionUiColors.contrastRatio(
          dark.secondaryButtonForeground,
          dark.secondaryButtonFill,
        ),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        SubscriptionUiColors.contrastRatio(
          light.secondaryButtonForeground,
          light.secondaryButtonFill,
        ),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        dark.secondaryButtonFill.a,
        greaterThanOrEqualTo(0.95),
        reason: 'dark secondary fill must be opaque, not a gray wash',
      );
    });
  });
}
