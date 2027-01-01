import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/shell_backdrop.dart';

class WebMenuItem {
  final int index;
  final IconData icon;
  final String label;

  const WebMenuItem(this.index, this.icon, this.label);
}

class WebMenuSection {
  /// Empty for the first group, which has no heading.
  final String title;
  final List<WebMenuItem> items;

  const WebMenuSection(this.title, this.items);
}

/// Floating slab of glass in the theme color on the left of the web and desktop app. Phones never build it.
class WebSideMenu extends StatelessWidget {
  final String appName;
  final List<WebMenuSection> sections;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  /// Names are shown; otherwise icons only.
  final bool expanded;

  /// Null in a narrow window, which always shows icons only.
  final VoidCallback? onToggle;
  final String toggleTooltip;
  final String accountName;
  final String accountTooltip;
  final VoidCallback onAccount;

  const WebSideMenu({
    super.key,
    required this.appName,
    required this.sections,
    required this.selectedIndex,
    required this.onSelect,
    required this.expanded,
    required this.onToggle,
    required this.toggleTooltip,
    required this.accountName,
    required this.accountTooltip,
    required this.onAccount,
  });

  static const _corners = BorderRadius.all(Radius.circular(20));
  static const double _fade = 14;
  static const Color _text = AppTheme.white;
  static final Color _muted = AppTheme.white.withValues(alpha: 0.88);
  static final List<Color> _tile = [
    AppTheme.white.withValues(alpha: 0.34),
    AppTheme.white.withValues(alpha: 0.10),
  ];

  /// Small raised square behind an icon. Drawn only around it, so the glass stays clear.
  static BoxDecoration _raised(List<Color> shades) => BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: shades,
    ),
    borderRadius: BorderRadius.circular(9),
    border: Border.all(color: AppTheme.white.withValues(alpha: 0.30)),
    boxShadow: [
      BoxShadow(
        color: AppTheme.black.withValues(alpha: 0.34),
        blurRadius: 5,
        offset: const Offset(1, 3),
        blurStyle: BlurStyle.outer,
      ),
    ],
  );
  static final Color _line = AppTheme.white.withValues(alpha: 0.28);

  @override
  Widget build(BuildContext context) {
    final groups = sections.where((s) => s.items.isNotEmpty).toList();
    final colors = ShellColors.of(context);
    final width = expanded ? 236.0 : 74.0;
    final slab = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      width: width,
      margin: const EdgeInsets.fromLTRB(14, 14, 0, 14),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors.menu,
        ),
        borderRadius: _corners,
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: colors.dark ? 0.5 : 0.30),
            blurRadius: 26,
            offset: const Offset(4, 12),
          ),
          // Side of the slab: a light edge, then its thickness.
          BoxShadow(color: colors.edge, offset: const Offset(3, 4)),
          BoxShadow(color: colors.edgeLight, offset: const Offset(1.2, 1.6)),
        ],
      ),
      // Rows keep their final width, so nothing wraps while it slides.
      child: OverflowBox(
        alignment: Alignment.centerLeft,
        minWidth: width,
        maxWidth: width,
        child: CustomPaint(
          painter: _GlassPainter(colors),
          foregroundPainter: _RimPainter(colors.dark),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              children: [
                _brand(),
                Expanded(
                  // Rows fade out above the account tile, never behind it.
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (area) => LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: const [AppTheme.black, AppTheme.transparent],
                      stops: [
                        (1 - _fade / area.height).clamp(0.0, 1.0).toDouble(),
                        1,
                      ],
                    ).createShader(area),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(10, 0, 10, _fade),
                      children: [
                        for (final (i, group) in groups.indexed) ...[
                          if (i > 0) _sectionStart(group.title),
                          for (final item in group.items) _row(colors, item),
                        ],
                      ],
                    ),
                  ),
                ),
                _account(context),
              ],
            ),
          ),
        ),
      ),
    );
    // Two balls of the glow look out from behind the slab.
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (final (top, color) in [
          (0.19, colors.glowSide),
          (0.80, colors.glowBottom),
        ])
          Positioned.fill(
            right: -12,
            child: IgnorePointer(
              child: Align(
                alignment: Alignment(1, top * 2 - 1),
                child: _Ball(color),
              ),
            ),
          ),
        slab,
      ],
    );
  }

  Widget _brand() {
    final logo = Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppTheme.black.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: 0.38),
            blurRadius: 7,
            offset: const Offset(1, 4),
          ),
        ],
      ),
      child: Image.asset(
        'assets/images/app_logo.png',
        width: 38,
        height: 38,
        errorBuilder: (_, _, _) => const Icon(
          Icons.storefront_outlined,
          color: AppTheme.white,
          size: 28,
        ),
      ),
    );
    final toggle = onToggle == null
        ? null
        : IconButton(
            onPressed: onToggle,
            tooltip: toggleTooltip,
            icon: Container(
              width: 29,
              height: 29,
              decoration: _raised(_tile),
              // Points to where the menu will move.
              child: Icon(
                expanded
                    ? Icons.keyboard_double_arrow_left_rounded
                    : Icons.keyboard_double_arrow_right_rounded,
                size: 18,
                color: _text,
              ),
            ),
          );
    if (!expanded) {
      return Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Column(children: [logo, ?toggle]),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 10, 8),
      child: Row(
        children: [
          logo,
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              appName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const AppTextStyle(
                color: AppTheme.white,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                fontFamily: 'Poppins',
                letterSpacing: -0.2,
              ),
            ),
          ),
          ?toggle,
        ],
      ),
    );
  }

  Widget _sectionStart(String title) {
    if (!expanded) return Divider(height: 17, thickness: 1, color: _line);
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 4),
      child: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyle(
          color: _muted,
          fontSize: 13,
          fontWeight: FontWeight.w500,
          fontFamily: 'Poppins',
        ),
      ),
    );
  }

  Widget _row(ShellColors colors, WebMenuItem item) {
    final selected = item.index == selectedIndex;
    final color = selected ? colors.selectedText : _text;
    BoxShadow shadow(double alpha, double blur, double down) => BoxShadow(
      color: AppTheme.black.withValues(alpha: alpha),
      blurRadius: blur,
      offset: Offset(0, down),
    );
    LinearGradient fill(List<Color> shades) => LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: shades,
    );
    final icon = Container(
      width: 27,
      height: 27,
      decoration: _raised(selected ? colors.selectedTile : _tile),
      child: Icon(item.icon, size: 16, color: AppTheme.white),
    );
    // Its own Material: Ink paints there, so the list clips it when scrolled.
    final row = Material(
      type: MaterialType.transparency,
      child: Ink(
        height: 35,
        decoration: !selected
            ? null
            : BoxDecoration(
                gradient: fill(colors.selected),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: AppTheme.white.withValues(
                    alpha: colors.dark ? 0.22 : 0.9,
                  ),
                ),
                boxShadow: [
                  shadow(0.34, 10, 5),
                  // Lower edge of the raised row.
                  shadow(0.30, 0, 2),
                ],
              ),
        child: InkWell(
          onTap: () => onSelect(item.index),
          hoverColor: AppTheme.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(11),
          child: !expanded
              ? Center(child: icon)
              : Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    children: [
                      icon,
                      const SizedBox(width: 11),
                      Expanded(
                        child: Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyle(
                            color: color,
                            fontSize: 15,
                            fontWeight: selected
                                ? FontWeight.w600
                                : FontWeight.w500,
                            fontFamily: 'Poppins',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
    return Semantics(
      selected: selected,
      child: expanded ? row : Tooltip(message: item.label, child: row),
    );
  }

  /// Signed-in user. Opens profile, theme, language and logout.
  Widget _account(BuildContext context) {
    final avatar = CircleAvatar(
      radius: 18,
      backgroundColor: AppColors.isDark(context)
          ? AppTheme.darkAction
          : AppColors.accentContainer(context),
      child: Text(
        accountName.characters.first.toUpperCase(),
        style: AppTextStyle(
          color: AppColors.isDark(context)
              ? AppTheme.white
              : AppColors.headerEnd(context),
          fontSize: 14,
          fontWeight: FontWeight.w700,
          fontFamily: 'Poppins',
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 12),
      child: Tooltip(
        message: accountTooltip,
        child: InkWell(
          key: const ValueKey('web-account-menu'),
          onTap: onAccount,
          hoverColor: AppTheme.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          // Pressed into the slab: dark at the top, light on the lower edge.
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppTheme.black.withValues(alpha: 0.42),
                  AppTheme.black.withValues(alpha: 0.24),
                  AppTheme.black.withValues(alpha: 0.18),
                ],
                stops: const [0, 0.2, 1],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.white.withValues(alpha: 0.14)),
            ),
            padding: const EdgeInsets.all(8),
            child: !expanded
                ? Center(child: avatar)
                : Row(
                    children: [
                      avatar,
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              accountName,
                              // First, middle and last name may each need a line.
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const AppTextStyle(
                                color: AppTheme.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                fontFamily: 'Poppins',
                              ),
                            ),
                            Text(
                              accountTooltip,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyle(
                                color: _muted,
                                fontSize: 13,
                                fontFamily: 'Poppins',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Glow and shine inside the glass, below the rows. Kept faint so white text stays readable.
class _GlassPainter extends CustomPainter {
  final ShellColors colors;

  const _GlassPainter(this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    void glow(Offset center, double radius, Color color, double alpha) {
      final circle = Rect.fromCircle(center: center, radius: radius);
      canvas.drawRect(
        circle.intersect(area),
        Paint()
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: alpha),
              color.withValues(alpha: 0),
            ],
          ).createShader(circle),
      );
    }

    glow(Offset(size.width, size.height * 0.19), 110, colors.glowSide, 0.12);
    glow(Offset(0, size.height * 0.52), 130, colors.glowTop, 0.12);
    glow(Offset(size.width, size.height * 0.82), 150, colors.glowBottom, 0.16);

    // Light falls across the slab from the top left and ends in a clear line.
    final shine = Path()
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * 0.16)
      ..lineTo(0, size.height * 0.16 + size.width * 1.5)
      ..close();
    canvas.drawPath(
      shine,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppTheme.white.withValues(alpha: colors.dark ? 0.07 : 0.06),
            AppTheme.white.withValues(alpha: 0.03),
          ],
        ).createShader(shine.getBounds()),
    );
  }

  @override
  bool shouldRepaint(_GlassPainter old) =>
      old.colors.glowTop != colors.glowTop || old.colors.dark != colors.dark;
}

/// Polished edge of the slab, bright where the light comes from.
class _RimPainter extends CustomPainter {
  final bool dark;

  const _RimPainter(this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    final strength = dark ? 0.5 : 1.0;
    Color white(double alpha) =>
        AppTheme.white.withValues(alpha: alpha * strength);
    final area = Offset.zero & size;
    canvas.drawRRect(
      WebSideMenu._corners.toRRect(area).deflate(0.8),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [white(0.75), white(0.22), white(0.14), white(0.5)],
          stops: const [0, 0.3, 0.7, 1],
        ).createShader(area),
    );
  }

  @override
  bool shouldRepaint(_RimPainter old) => old.dark != dark;
}

class _Ball extends StatelessWidget {
  final Color color;

  const _Ball(this.color);

  @override
  Widget build(BuildContext context) => Container(
    // Narrower than the icon-only menu, so it never shows on the left.
    width: 84,
    height: 84,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(
        center: const Alignment(-0.1, -0.5),
        radius: 0.9,
        colors: [
          Color.lerp(color, AppTheme.white, 0.25)!,
          color,
          Color.lerp(color, AppTheme.black, 0.3)!,
        ],
      ),
    ),
  );
}
