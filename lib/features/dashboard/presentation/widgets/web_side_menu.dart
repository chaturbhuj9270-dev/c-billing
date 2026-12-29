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

/// Floating menu in the theme color on the left of the web and desktop app. Phones never build it.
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
    AppTheme.white.withValues(alpha: 0.26),
    AppTheme.white.withValues(alpha: 0.12),
  ];
  static final Color _line = AppTheme.white.withValues(alpha: 0.28);

  @override
  Widget build(BuildContext context) {
    final groups = sections.where((s) => s.items.isNotEmpty).toList();
    final colors = ShellColors.of(context);
    final width = expanded ? 236.0 : 74.0;
    return AnimatedContainer(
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
            color: AppTheme.black.withValues(alpha: colors.dark ? 0.5 : 0.28),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: _corners,
        border: Border.all(
          color: AppTheme.white.withValues(alpha: colors.dark ? 0.1 : 0.2),
        ),
      ),
      // Rows keep their final width, so nothing wraps while it slides.
      child: OverflowBox(
        alignment: Alignment.centerLeft,
        minWidth: width,
        maxWidth: width,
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
    );
  }

  Widget _brand() {
    final logo = Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppTheme.black.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(9),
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
            icon: Transform.flip(
              flipX: true,
              child: const Icon(
                Icons.view_sidebar_outlined,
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
    BoxShadow shadow(double alpha, double blur) => BoxShadow(
      color: AppTheme.black.withValues(alpha: alpha),
      blurRadius: blur,
      offset: const Offset(0, 2),
    );
    LinearGradient fill(List<Color> shades) => LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: shades,
    );
    final icon = Container(
      width: 27,
      height: 27,
      decoration: BoxDecoration(
        gradient: fill(selected ? colors.selectedTile : _tile),
        borderRadius: BorderRadius.circular(8),
        boxShadow: selected ? [shadow(0.22, 4)] : null,
      ),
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
                boxShadow: [shadow(0.3, 7)],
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
          borderRadius: BorderRadius.circular(12),
          child: Padding(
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
                              maxLines: 1,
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
