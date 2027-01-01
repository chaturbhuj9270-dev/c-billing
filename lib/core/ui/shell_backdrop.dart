import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Colors of the web and desktop menu bar and the glow behind it, all made from the selected theme color.
class ShellColors {
  final bool dark;

  /// Menu bar from top to bottom.
  final List<Color> menu;

  /// Side of the menu slab: its thickness and the light line next to the face.
  final Color edge;
  final Color edgeLight;
  final Color glowTop;
  final Color glowSide;
  final Color glowBottom;

  /// Selected menu row and its icon tile, from top to bottom.
  final List<Color> selected;
  final List<Color> selectedTile;
  final Color selectedText;

  const ShellColors._({
    required this.dark,
    required this.menu,
    required this.edge,
    required this.edgeLight,
    required this.glowTop,
    required this.glowSide,
    required this.glowBottom,
    required this.selected,
    required this.selectedTile,
    required this.selectedText,
  });

  factory ShellColors.of(BuildContext context) {
    final dark = AppColors.isDark(context);
    final accent = AppColors.brand(context);
    final hsl = HSLColor.fromColor(accent.primary);
    // A gray theme color gets a gray glow.
    final strength = (hsl.saturation / 0.18).clamp(0.0, 1.0);
    Color glow(double turn, double saturation, double lightness) =>
        HSLColor.fromAHSL(
          1,
          (hsl.hue + turn) % 360,
          saturation * strength,
          lightness,
        ).toColor();
    // Green turns to lime. Other colors stay close to themselves.
    final green = hsl.hue > 120 && hsl.hue < 180;
    final top = glow(green ? -75 : -18, 0.60, 0.74);
    final side = glow(-6, 0.32, 0.68);
    final bottom = glow(green ? -20 : 12, 0.42, 0.67);
    if (dark) {
      return ShellColors._(
        dark: true,
        menu: const [
          AppTheme.darkElevated,
          AppTheme.darkSurface,
          AppTheme.darkSurface,
        ],
        edge: Color.lerp(AppTheme.darkElevated, AppTheme.black, 0.45)!,
        edgeLight: Color.lerp(AppTheme.darkElevated, AppTheme.white, 0.16)!,
        glowTop: top.withValues(alpha: 0.16),
        glowSide: side.withValues(alpha: 0.12),
        glowBottom: bottom.withValues(alpha: 0.16),
        selected: [
          Color.lerp(AppTheme.darkAction, AppTheme.white, 0.08)!,
          AppTheme.darkAction,
        ],
        selectedTile: [
          AppTheme.white.withValues(alpha: 0.24),
          AppTheme.white.withValues(alpha: 0.12),
        ],
        selectedText: AppTheme.white,
      );
    }
    // Light theme colors are darkened until white text is easy to read.
    var base = accent.primary;
    while (1.05 / (base.computeLuminance() + 0.05) < 5.4) {
      base = Color.lerp(base, AppTheme.black, 0.05)!;
    }
    Color deep(double amount) => Color.lerp(base, AppTheme.black, amount)!;
    final rowEnd = Color.lerp(accent.container, bottom, 0.3)!;
    var rowText = accent.headerEnd;
    while ((rowEnd.computeLuminance() + 0.05) /
            (rowText.computeLuminance() + 0.05) <
        6) {
      rowText = Color.lerp(rowText, AppTheme.black, 0.08)!;
    }
    return ShellColors._(
      dark: false,
      menu: [
        Color.lerp(base, top, 0.22)!,
        Color.lerp(deep(0.14), top, 0.10)!,
        deep(0.28),
        deep(0.32),
        deep(0.50),
      ],
      edge: deep(0.38),
      edgeLight: Color.lerp(base, AppTheme.white, 0.45)!,
      glowTop: top,
      glowSide: side,
      glowBottom: bottom,
      selected: [
        Color.lerp(accent.container, AppTheme.white, 0.6)!,
        rowEnd,
      ],
      selectedTile: [
        Color.lerp(accent.primary, bottom, 0.18)!,
        Color.lerp(accent.primary, AppTheme.black, 0.22)!,
      ],
      selectedText: rowText,
    );
  }
}

/// Soft glow behind the menu bar of the web and desktop app. It is painted once, without blur, so scrolling stays smooth.
class ShellBackdrop extends StatelessWidget {
  final Widget child;

  const ShellBackdrop({super.key, required this.child});

  /// Page background: clear inside the shell so the glow shows, otherwise the normal one.
  static Color page(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellPageArea>() != null
      ? AppTheme.transparent
      : AppColors.scaffold(context);

  @override
  Widget build(BuildContext context) {
    final colors = ShellColors.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            painter: _GlowPainter(
              colors.glowTop,
              colors.glowSide,
              colors.glowBottom,
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Marks the sections of the web and desktop shell. Pages opened above a section are outside and stay opaque.
class ShellPageArea extends InheritedWidget {
  const ShellPageArea({super.key, required super.child});

  @override
  bool updateShouldNotify(ShellPageArea oldWidget) => false;
}

class _GlowPainter extends CustomPainter {
  final Color top;
  final Color side;
  final Color bottom;

  const _GlowPainter(this.top, this.side, this.bottom);

  @override
  void paint(Canvas canvas, Size size) {
    void glow(Offset center, double radius, Color color) {
      final area = Rect.fromCircle(center: center, radius: radius);
      canvas.drawRect(
        area.intersect(Offset.zero & size),
        Paint()
          ..shader = RadialGradient(
            colors: [
              color,
              color.withValues(alpha: color.a * 0.55),
              color.withValues(alpha: 0),
            ],
            stops: const [0, 0.45, 1],
          ).createShader(area),
      );
    }

    glow(const Offset(20, 30), 400, top);
    glow(Offset(190, size.height * 0.53), 270, side);
    glow(Offset(20, size.height - 50), 360, bottom);
  }

  @override
  bool shouldRepaint(_GlowPainter old) =>
      old.top != top || old.side != side || old.bottom != bottom;
}
