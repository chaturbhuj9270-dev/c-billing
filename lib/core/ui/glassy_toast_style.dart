import 'package:flutter/material.dart';

/// Toast severity for glass-tinted overlays.
enum GlassyToastKind {
  success,
  error,
  warning,
  primary,
}

/// Pure rules for toast kind resolution and fixed accents.
///
/// [primary] has no fixed accent — the widget uses [AppColors.action].
abstract final class GlassyToastStyle {
  GlassyToastStyle._();

  /// Matches [AppTheme.greenPrimary].
  static const Color successAccent = Color(0xFF17694A);

  /// Matches [AppTheme.toneRose].
  static const Color errorAccent = Color(0xFFE57373);

  /// Matches [AppTheme.toneAmber].
  static const Color warningAccent = Color(0xFFE0A85C);

  /// [kind] wins when set; otherwise [isError] maps to error, else success.
  static GlassyToastKind resolveKind({
    required bool isError,
    GlassyToastKind? kind,
  }) {
    if (kind != null) return kind;
    return isError ? GlassyToastKind.error : GlassyToastKind.success;
  }

  /// Short user-facing text for toasts — first line only, no stack traces.
  static String userFacingMessage(
    Object error, {
    String fallback = 'Something went wrong',
    int maxLength = 160,
  }) {
    final raw = error is String ? error : error.toString();
    var line = raw.split('\n').first.trim();
    if (line.isEmpty) return fallback;
    const prefixes = ['Exception: ', 'Error: ', 'StateError: '];
    for (final p in prefixes) {
      if (line.startsWith(p)) {
        line = line.substring(p.length).trim();
        break;
      }
    }
    if (line.isEmpty) return fallback;
    if (line.length > maxLength) {
      return '${line.substring(0, maxLength - 1)}…';
    }
    return line;
  }

  /// Fixed accent for success / error / warning; null for primary (theme).
  static Color? fixedAccent(GlassyToastKind kind) {
    return switch (kind) {
      GlassyToastKind.success => successAccent,
      GlassyToastKind.error => errorAccent,
      GlassyToastKind.warning => warningAccent,
      GlassyToastKind.primary => null,
    };
  }

  static IconData defaultIcon(GlassyToastKind kind) {
    return switch (kind) {
      GlassyToastKind.success => Icons.check_rounded,
      GlassyToastKind.error => Icons.error_outline_rounded,
      GlassyToastKind.warning => Icons.warning_amber_rounded,
      GlassyToastKind.primary => Icons.info_outline_rounded,
    };
  }
}
