import 'dart:ui';

import 'package:flutter/material.dart';

import '../core/localization/app_localizations.dart';
import '../core/services/language_service.dart';
import '../core/services/overview_collapse_prefs.dart';
import '../core/theme/app_theme.dart';
import 'glass_bevel_frame.dart';

/// Wraps a list-page overview/summary card so it can collapse to one line.
///
/// Default is expanded. Preference is stored per [preferenceKey] page id.
/// Dashboard must not use this widget.
class CollapsibleOverviewCard extends StatefulWidget {
  /// [OverviewCollapsePrefs] page id (e.g. [OverviewCollapsePrefs.pageCustomers]).
  final String preferenceKey;
  final String collapsedTitle;
  final String collapsedValue;
  final Widget child;
  final Widget? collapsedTrailing;

  /// Chevron / toggle chrome on the expanded card (white on green gradients).
  final Color expandedToggleColor;

  const CollapsibleOverviewCard({
    super.key,
    required this.preferenceKey,
    required this.collapsedTitle,
    required this.collapsedValue,
    required this.child,
    this.collapsedTrailing,
    this.expandedToggleColor = AppTheme.white,
  });

  @override
  State<CollapsibleOverviewCard> createState() =>
      _CollapsibleOverviewCardState();
}

class _CollapsibleOverviewCardState extends State<CollapsibleOverviewCard> {
  bool _expanded = OverviewCollapsePrefs.defaultExpanded;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant CollapsibleOverviewCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.preferenceKey != widget.preferenceKey) {
      _loaded = false;
      _expanded = OverviewCollapsePrefs.defaultExpanded;
      _load();
    }
  }

  Future<void> _load() async {
    final expanded =
        await OverviewCollapsePrefs.isExpanded(widget.preferenceKey);
    if (!mounted) return;
    setState(() {
      _expanded = expanded;
      _loaded = true;
    });
  }

  Future<void> _toggle() async {
    final next = !_expanded;
    setState(() => _expanded = next);
    await OverviewCollapsePrefs.setExpanded(widget.preferenceKey, next);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(LanguageService.instance.currentLanguage);
    // Until prefs load, show expanded (current behaviour).
    final expanded = !_loaded || _expanded;

    if (!expanded) {
      return _CollapsedOverviewBar(
        title: widget.collapsedTitle,
        value: widget.collapsedValue,
        trailing: widget.collapsedTrailing,
        tooltip: l10n.expandOverview,
        onTap: _toggle,
      );
    }

    final toggle = widget.expandedToggleColor;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        widget.child,
        Positioned(
          top: 6,
          right: 6,
          child: Material(
            color: AppTheme.transparent,
            child: Tooltip(
              message: l10n.collapseOverview,
              child: InkWell(
                onTap: _toggle,
                customBorder: const CircleBorder(),
                child: Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: toggle.withValues(alpha: 0.14),
                    border: Border.all(
                      color: toggle.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Icon(
                    Icons.keyboard_arrow_up_rounded,
                    size: 22,
                    color: toggle,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Compact one-line overview used when [CollapsibleOverviewCard] is collapsed
/// and by [GlassSummaryCard] in collapsed mode.
class CollapsedOverviewBar extends StatelessWidget {
  final String title;
  final String value;
  final Widget? trailing;
  final String? tooltip;
  final VoidCallback onTap;

  const CollapsedOverviewBar({
    super.key,
    required this.title,
    required this.value,
    required this.onTap,
    this.trailing,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    return _CollapsedOverviewBar(
      title: title,
      value: value,
      trailing: trailing,
      tooltip: tooltip,
      onTap: onTap,
    );
  }
}

class _CollapsedOverviewBar extends StatelessWidget {
  final String title;
  final String value;
  final Widget? trailing;
  final String? tooltip;
  final VoidCallback onTap;

  const _CollapsedOverviewBar({
    required this.title,
    required this.value,
    required this.onTap,
    this.trailing,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final bar = AppColors.appBar(context);
    final themeColor = Theme.of(context).primaryColor;
    const radius = 16.0;

    final content = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: isDark ? 0.4 : 0.18),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: CustomPaint(
            foregroundPainter: GlassBevelBorderPainter(
              isDark: isDark,
              themeColor: themeColor,
              radius: radius,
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
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            title.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Literata',
                              fontWeight: FontWeight.w600,
                              fontSize: 10,
                              letterSpacing: 0.7,
                              color: AppTheme.white.withValues(alpha: 0.75),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            value,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Literata',
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                              color: AppTheme.white,
                              height: 1.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (trailing != null) ...[
                      const SizedBox(width: 8),
                      trailing!,
                    ],
                    const SizedBox(width: 4),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 24,
                      color: AppTheme.white.withValues(alpha: 0.95),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return Material(
      color: AppTheme.transparent,
      child: Tooltip(
        message: tooltip ?? '',
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radius),
          child: content,
        ),
      ),
    );
  }
}
