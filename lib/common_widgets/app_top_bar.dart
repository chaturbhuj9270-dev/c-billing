import 'package:flutter/material.dart';

import '../core/theme/app_depth.dart';
import '../core/theme/app_theme.dart';
import '../core/ui/desktop_canvas.dart';
import '../features/app_tour/app_tour.dart';
import 'desktop_drawer_scope.dart';
import 'glass_bevel_frame.dart';

// Top bar used on the availability tab and every other screen.
class AppTopBar extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? leading;
  final List<Widget> actions;
  final bool showBack;
  final VoidCallback? onBack;
  final VoidCallback? onTitleTap;

  const AppTopBar({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.actions = const [],
    this.showBack = true,
    this.onBack,
    this.onTitleTap,
  });

  static Widget action({
    required IconData icon,
    required VoidCallback? onTap,
    bool isLoading = false,
  }) {
    return Builder(
      builder: (context) {
        return Material(
          color: AppTheme.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            splashColor: AppTheme.white.withValues(alpha: 0.15),
            highlightColor: AppTheme.white.withValues(alpha: 0.08),
            child: actionFace(context, icon: icon, isLoading: isLoading),
          ),
        );
      },
    );
  }

  /// Look of an [action]. At the end of the phone bar it is a small plain
  /// icon, so that a row of them stays light; elsewhere it is a boxed button.
  static Widget actionFace(
    BuildContext context, {
    required IconData icon,
    bool isLoading = false,
  }) {
    final plain =
        context.dependOnInheritedWidgetOfExactType<_PhoneBarEnd>() != null;
    final color = onBar(context);
    return Container(
      width: plain ? 34 : 40,
      height: 40,
      alignment: Alignment.center,
      decoration: plain
          ? null
          : BoxDecoration(
              color: DesktopCanvas.isDesktopPlatform
                  ? AppColors.card(context)
                  : chipFill(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: chipBorder(context)),
              boxShadow: DesktopCanvas.isDesktopPlatform
                  ? AppDepth.control(context)
                  : null,
            ),
      child: isLoading
          ? SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: color),
            )
          : Icon(icon, color: color, size: plain ? 21 : 22),
    );
  }

  // Foreground used by chips that sit in the page heading.
  static Color onBar(BuildContext context) =>
      DesktopCanvas.isDesktopPlatform
      ? AppColors.primaryText(context)
      : AppTheme.white;

  // Chip fill used by badges that sit in the page heading.
  static Color chipFill(BuildContext context) =>
      DesktopCanvas.isDesktopPlatform
      ? AppColors.accentSoft(context, 0.12)
      : AppTheme.white.withValues(alpha: 0.15);

  static Color chipBorder(BuildContext context) =>
      DesktopCanvas.isDesktopPlatform
      ? AppColors.border(context)
      : AppTheme.white.withValues(alpha: 0.2);

  /// "?" of the bar: the whole tour on a module page, and only this page on
  /// all others. The main screen has its own.
  static Widget? _help(BuildContext context) {
    final tour = TourPage.idOf(context);
    if (tour != null) return TourHelpButton(tour);
    final route = ModalRoute.of(context);
    if (route == null || (route.isFirst && AppTour.instance.hasHost)) {
      return null;
    }
    return const TourPartButton();
  }

  @override
  Widget build(BuildContext context) {
    if (DesktopCanvas.isDesktopPlatform) {
      return _buildDesktopBar(context);
    }
    final isDark = AppColors.isDark(context);
    final bar = AppColors.appBar(context);
    final actions = [
      ...this.actions,
      ?_help(context),
    ];
    const headerRadius = BorderRadius.vertical(bottom: Radius.circular(24));
    final leadingWidget = leading ??
        (showBack
            ? AppTopBar.action(
                icon: Icons.arrow_back_rounded,
                onTap: onBack ?? () => Navigator.maybePop(context),
              )
            : null);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: headerRadius,
          boxShadow: [
            BoxShadow(
              color: AppTheme.black.withValues(alpha: isDark ? 0.45 : 0.22),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: headerRadius,
          child: CustomPaint(
              foregroundPainter: GlassBevelBorderPainter(
                isDark: isDark,
                themeColor: Theme.of(context).primaryColor,
                radius: 24,
                borderRadius: headerRadius,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color.lerp(AppTheme.white, bar, isDark ? 0.78 : 0.55)!,
                      bar,
                      Color.lerp(bar, AppTheme.black, isDark ? 0.34 : 0.2)!,
                    ],
                    stops: const [0.0, 0.46, 1.0],
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 10, 12),
                    child: Row(
                      children: [
                        if (leadingWidget != null) ...[
                          leadingWidget,
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: GestureDetector(
                            onTap: onTitleTap,
                            behavior: HitTestBehavior.opaque,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  softWrap: true,
                                  style: const AppTextStyle(
                                    color: AppTheme.white,
                                    fontSize: 18,
                                    height: 1.15,
                                    fontWeight: FontWeight.w700,
                                    fontFamily: 'Poppins',
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                if (subtitle != null && subtitle!.isNotEmpty)
                                  Text(
                                    subtitle!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyle(
                                      color: AppTheme.white.withValues(
                                        alpha: 0.7,
                                      ),
                                      fontSize: 11,
                                      height: 1.2,
                                      fontFamily: 'Poppins',
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        if (actions.isEmpty) const SizedBox(width: 6),
                        for (final action in actions) ...[
                          const SizedBox(width: 4),
                          _PhoneBarEnd(child: action),
                        ],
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

  /// Desktop / web: back + title on the left, actions on the right.
  /// Back only appears when [showBack] is true and the route can pop (or [onBack] is set).
  Widget _buildDesktopBar(BuildContext context) {
    final canPop = Navigator.maybeOf(context)?.canPop() ?? false;
    final shouldShowBack = showBack && (onBack != null || canPop);
    // A side drawer is closed with one X on the right instead of a back arrow.
    final closesDrawer =
        shouldShowBack &&
        leading == null &&
        DesktopDrawerScope.maybeOf(context) != null;
    final leadingWidget = leading ??
        (shouldShowBack && !closesDrawer
            ? AppTopBar.action(
                icon: Icons.arrow_back_rounded,
                onTap: onBack ?? () => Navigator.maybePop(context),
              )
            : null);

    if (!closesDrawer && leadingWidget == null && actions.isEmpty && title.trim().isEmpty) {
      return const SizedBox.shrink();
    }

    final bar = Padding(
      padding: closesDrawer
          ? const EdgeInsets.fromLTRB(20, 14, 16, 14)
          : const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          if (leadingWidget != null) ...[
            leadingWidget,
            const SizedBox(width: 12),
          ],
          Expanded(
            child: GestureDetector(
              onTap: onTitleTap,
              behavior: HitTestBehavior.opaque,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title.trim().isNotEmpty)
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle(
                        color: AppColors.primaryText(context),
                        fontSize: 18,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        fontFamily: 'Poppins',
                        letterSpacing: -0.3,
                      ),
                    ),
                  if (subtitle != null && subtitle!.isNotEmpty)
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle(
                        color: AppColors.mutedText(context),
                        fontSize: 12,
                        height: 1.2,
                        fontFamily: 'Poppins',
                      ),
                    ),
                ],
              ),
            ),
          ),
          for (var i = 0; i < actions.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            actions[i],
          ],
          if (_help(context) case final help?) ...[
            const SizedBox(width: 8),
            help,
          ],
          if (closesDrawer) ...[
            const SizedBox(width: 8),
            Tooltip(
              message: MaterialLocalizations.of(context).closeButtonTooltip,
              child: AppTopBar.action(
                icon: Icons.close_rounded,
                onTap: onBack ?? () => Navigator.maybePop(context),
              ),
            ),
          ],
        ],
      ),
    );
    if (!closesDrawer) return bar;
    return DesktopDrawerHeader(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.card(context),
          border: Border(bottom: BorderSide(color: AppColors.border(context))),
        ),
        child: bar,
      ),
    );
  }
}

/// Marks the buttons at the end of the phone bar.
class _PhoneBarEnd extends InheritedWidget {
  const _PhoneBarEnd({required super.child});

  @override
  bool updateShouldNotify(_PhoneBarEnd old) => false;
}
