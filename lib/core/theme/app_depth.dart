import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Raised and sunken looks of the app, all lit from above. Paint only: nothing here changes a size.
class AppDepth {
  AppDepth._();

  /// Shadow of a card: a thin solid edge below it and a soft shadow on the page.
  static List<BoxShadow> card(BuildContext context) {
    if (AppColors.isDark(context)) {
      return [
        BoxShadow(
          color: AppTheme.black.withValues(alpha: 0.45),
          blurRadius: 16,
          spreadRadius: -4,
          offset: const Offset(0, 8),
        ),
      ];
    }
    final tint = _tint(context);
    return [
      BoxShadow(
        color: tint.withValues(alpha: 0.12),
        offset: const Offset(0, 2),
      ),
      BoxShadow(
        color: tint.withValues(alpha: 0.20),
        blurRadius: 18,
        spreadRadius: -6,
        offset: const Offset(0, 10),
      ),
    ];
  }

  /// Shadow of a small raised button or chip.
  static List<BoxShadow> control(BuildContext context) {
    final dark = AppColors.isDark(context);
    return [
      BoxShadow(
        color: (dark ? AppTheme.black : _tint(context)).withValues(
          alpha: dark ? 0.5 : 0.22,
        ),
        blurRadius: 5,
        offset: const Offset(0, 2),
      ),
    ];
  }

  /// [color] lit from above.
  static LinearGradient face(Color color) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color.lerp(color, AppTheme.white, 0.12)!,
      color,
      Color.lerp(color, AppTheme.black, 0.14)!,
    ],
    stops: const [0, 0.45, 1],
  );

  /// Fill of a sunken area: shaded at the top, where the edge keeps light out.
  static LinearGradient well(BuildContext context) {
    final shade = AppColors.isDark(context) ? AppTheme.black : _tint(context);
    final top = AppColors.isDark(context) ? 0.45 : 0.13;
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        shade.withValues(alpha: top),
        shade.withValues(alpha: top * 0.4),
        shade.withValues(alpha: top * 0.3),
      ],
      stops: const [0, 0.22, 1],
    );
  }

  /// Shadows carry a little of the theme color, so they look less dirty than black.
  static Color _tint(BuildContext context) =>
      Color.lerp(AppColors.headerEnd(context), AppTheme.black, 0.35)!;
}
