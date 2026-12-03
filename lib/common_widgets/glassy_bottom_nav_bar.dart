import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/localization/app_localizations.dart';
import '../core/services/language_service.dart';
import '../core/services/network_status_policy.dart';
import '../core/services/network_status_service.dart';
import '../core/theme/app_theme.dart';
import 'network_status_dot.dart';

// Item definition for [GlassyBottomNavBar].
class GlassyNavItem {
  final IconData icon;
  final String label;
  final bool isPrimary;

  const GlassyNavItem({
    required this.icon,
    required this.label,
    this.isPrimary = false,
  });
}

// Floating, fully rounded (iOS style) bottom tab bar on frosted glass.
// The selected tab sits in a rimmed pill that slides horizontally between tabs.
class GlassyBottomNavBar extends StatefulWidget {
  final int selectedIndex;
  final ValueChanged<int> onTap;
  final List<GlassyNavItem> items;
  final Color? accentColor;

  const GlassyBottomNavBar({
    super.key,
    required this.selectedIndex,
    required this.onTap,
    required this.items,
    this.accentColor,
  });

  /// Height of the tab row inside the capsule.
  static const double barHeight = 54;

  /// Keys used by tests to find the glass body and the selected pill.
  static const Key bodyKey = ValueKey('glassy_nav_body');
  static const Key pillKey = ValueKey('glassy_nav_pill');

  /// Corner radius of the bar: a rounded rectangle (about a third of the
  /// height), not a full capsule, like the iOS-style reference.
  static const double barRadius = 18;

  /// Corner radius of the selected-tab pill.
  static const double pillRadius = 14;

  @override
  State<GlassyBottomNavBar> createState() => _GlassyBottomNavBarState();
}

class _GlassyBottomNavBarState extends State<GlassyBottomNavBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _slide;
  late double _fromIndex;
  late double _toIndex;

  @override
  void initState() {
    super.initState();
    NetworkStatusService.instance.ensureStarted();
    _fromIndex = widget.selectedIndex.toDouble();
    _toIndex = widget.selectedIndex.toDouble();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _slide = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    _controller.value = 1;
  }

  @override
  void didUpdateWidget(GlassyBottomNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex == widget.selectedIndex) return;

    // Continue from wherever the pill currently is (smooth mid-swipe redirects).
    final current = lerpDouble(_fromIndex, _toIndex, _slide.value) ?? _toIndex;
    _fromIndex = current;
    _toIndex = widget.selectedIndex.toDouble();
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _chipLeft(double index, double slot, double chipWidth, double width) {
    const inset = 3.0;
    final ideal = (index * slot) + (slot - chipWidth) / 2;
    return ideal.clamp(inset, math.max(inset, width - chipWidth - inset));
  }

  // Glass pill behind the selected tab: frosted fill, glossy top, accent rim.
  Widget _selectedPill({
    required double left,
    required double top,
    required double width,
    required double height,
    required bool isDark,
    required Color themeColor,
  }) {
    const radius = GlassyBottomNavBar.pillRadius;
    return Positioned(
      left: left,
      top: top,
      width: width,
      height: height,
      child: IgnorePointer(
        child: DecoratedBox(
          key: GlassyBottomNavBar.pillKey,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            boxShadow: [
              BoxShadow(
                color: themeColor.withValues(alpha: isDark ? 0.30 : 0.18),
                blurRadius: 14,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: CustomPaint(
              foregroundPainter: _GlassRimPainter(
                radius: radius,
                strokeWidth: 1.3,
                topColor: AppTheme.white.withValues(alpha: isDark ? 0.85 : 1),
                bottomColor: themeColor.withValues(alpha: isDark ? 0.75 : 0.6),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color.lerp(
                        AppTheme.white,
                        themeColor,
                        isDark ? 0.55 : 0.12,
                      )!.withValues(alpha: isDark ? 0.38 : 0.92),
                      themeColor.withValues(alpha: isDark ? 0.16 : 0.12),
                    ],
                  ),
                ),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: FractionallySizedBox(
                    heightFactor: 0.5,
                    widthFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            AppTheme.white.withValues(
                              alpha: isDark ? 0.30 : 0.7,
                            ),
                            AppTheme.white.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _slidingPill(
    double width,
    double height,
    bool isDark,
    Color themeColor,
  ) {
    final count = widget.items.length;
    if (count == 0 || width <= 0 || height <= 0) {
      return const SizedBox.shrink();
    }
    const inset = 3.0;
    final slot = width / count;
    final chipWidth = math.max(0.0, slot - inset * 2);
    final chipHeight = math.max(0.0, height - inset * 2);

    return AnimatedBuilder(
      animation: _slide,
      builder: (context, _) {
        final index =
            lerpDouble(_fromIndex, _toIndex, _slide.value) ?? _toIndex;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            _selectedPill(
              left: _chipLeft(index, slot, chipWidth, width),
              top: inset,
              width: chipWidth,
              height: chipHeight,
              isDark: isDark,
              themeColor: themeColor,
            ),
          ],
        );
      },
    );
  }

  void _onItemTap(int index) {
    if (index != widget.selectedIndex) {
      HapticFeedback.lightImpact();
    }
    // Always forward the tap so callers can keep side-effects (e.g. session reset).
    widget.onTap(index);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final isDark = AppColors.isDark(context);
    final themeColor = widget.accentColor ?? AppColors.action(context);

    const barRadius = GlassyBottomNavBar.barRadius;
    return Material(
      type: MaterialType.transparency,
      child: Padding(
        // Floats above the bottom edge with space on both sides.
        padding: EdgeInsets.fromLTRB(16, 6, 16, math.max(bottomInset, 10)),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(barRadius),
            boxShadow: [
              BoxShadow(
                color: AppTheme.black.withValues(alpha: isDark ? 0.45 : 0.14),
                blurRadius: 26,
                offset: const Offset(0, 10),
              ),
              BoxShadow(
                color: AppTheme.black.withValues(alpha: isDark ? 0.25 : 0.06),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(barRadius),
            child: BackdropFilter(
              // Blur + a saturation lift so whatever is behind reads as glass.
              filter: ImageFilter.compose(
                outer: const ColorFilter.matrix(<double>[
                  1.25, -0.12, -0.12, 0, 0, //
                  -0.12, 1.25, -0.12, 0, 0, //
                  -0.12, -0.12, 1.25, 0, 0, //
                  0, 0, 0, 1, 0,
                ]),
                inner: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
              ),
              child: CustomPaint(
                foregroundPainter: _GlassRimPainter(
                  radius: barRadius,
                  strokeWidth: 1.2,
                  topColor: AppTheme.white.withValues(alpha: isDark ? 0.55 : 1),
                  bottomColor: isDark
                      ? themeColor.withValues(alpha: 0.35)
                      : AppTheme.black.withValues(alpha: 0.10),
                ),
                child: Container(
                  key: GlassyBottomNavBar.bodyKey,
                  height: GlassyBottomNavBar.barHeight,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      // Clear, accent-tinted glass: light at the top edge, a
                      // faint accent haze lower down. Very low opacity so the
                      // backdrop shows through.
                      colors: [
                        Color.lerp(
                          AppTheme.white,
                          themeColor,
                          isDark ? 0.18 : 0.06,
                        )!.withValues(alpha: isDark ? 0.22 : 0.40),
                        themeColor.withValues(alpha: isDark ? 0.14 : 0.12),
                      ],
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Glossy sheen across the upper half of the glass.
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 0,
                        height: GlassyBottomNavBar.barHeight * 0.5,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  AppTheme.white.withValues(
                                    alpha: isDark ? 0.26 : 0.7,
                                  ),
                                  AppTheme.white.withValues(alpha: 0),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: IgnorePointer(
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              return _slidingPill(
                                constraints.maxWidth,
                                constraints.maxHeight,
                                isDark,
                                themeColor,
                              );
                            },
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          for (var i = 0; i < widget.items.length; i++)
                            Expanded(
                              child: _GlassyNavItemButton(
                                item: widget.items[i],
                                selected: widget.selectedIndex == i,
                                accent: themeColor,
                                onTap: () => _onItemTap(i),
                              ),
                            ),
                        ],
                      ),
                      // Yellow network warning — top-right of the capsule.
                      Positioned(
                        top: 6,
                        right: 8,
                        child: ListenableBuilder(
                          listenable: NetworkStatusService.instance,
                          builder: (context, _) {
                            final level = NetworkStatusService.instance.level;
                            if (!NetworkStatusPolicy.showYellowDot(level)) {
                              return const SizedBox.shrink();
                            }
                            final t = AppLocalizations.of(
                              LanguageService.instance.currentLanguage,
                            );
                            final tip = level == NetworkIndicatorLevel.offline
                                ? t.networkLost
                                : t.poorNetwork;
                            return NetworkStatusDot(
                              tooltip: tip,
                              semanticsLabel: tip,
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Gradient hairline rim: bright at the top edge, fading to [bottomColor].
class _GlassRimPainter extends CustomPainter {
  final double radius;
  final double strokeWidth;
  final Color topColor;
  final Color bottomColor;

  const _GlassRimPainter({
    required this.radius,
    required this.strokeWidth,
    required this.topColor,
    required this.bottomColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final rect = RRect.fromRectAndRadius(
      bounds.deflate(strokeWidth / 2),
      Radius.circular(radius - strokeWidth / 2),
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          topColor,
          bottomColor.withValues(alpha: bottomColor.a * 0.9),
        ],
      ).createShader(bounds);
    canvas.drawRRect(rect, paint);
  }

  @override
  bool shouldRepaint(_GlassRimPainter old) =>
      old.radius != radius ||
      old.strokeWidth != strokeWidth ||
      old.topColor != topColor ||
      old.bottomColor != bottomColor;
}

class _GlassyNavItemButton extends StatelessWidget {
  final GlassyNavItem item;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _GlassyNavItemButton({
    required this.item,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final color = selected
        ? (isDark ? AppTheme.white : accent)
        : AppColors.mutedText(context);

    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: selected ? 1.1 : 1.0,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                child: Icon(item.icon, color: color, size: 22),
              ),
              const SizedBox(height: 2),
              // Shrinks long labels (e.g. "Dashboard") to stay inside the pill.
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    item.label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: TextStyle(
                      color: color,
                      fontSize: 10,
                      letterSpacing: 0.3,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      fontFamily: 'Literata',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
