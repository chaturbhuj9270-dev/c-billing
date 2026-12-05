import 'dart:ui';

import 'package:flutter/material.dart';

import '../core/localization/app_localizations.dart';
import '../core/services/language_service.dart';
import '../core/services/overview_collapse_prefs.dart';
import '../core/theme/app_theme.dart';
import 'collapsible_overview_card.dart';
import 'glass_bevel_frame.dart';

class GlassSummaryStat {
  final String value;
  final String label;

  const GlassSummaryStat({required this.value, required this.label});
}

/// Summary card styled like [AppTopBar] — frosted bar fill, no light reflections.
///
/// When [preferenceKey] is set (list pages only; never Dashboard), the card
/// can collapse to a one-line title + amount bar. Default is expanded.
class GlassSummaryCard extends StatefulWidget {
  final String title;
  final String amount;
  final List<GlassSummaryStat> stats;
  final Widget? trailing;
  final double radius;

  /// [OverviewCollapsePrefs] page id. Null keeps the card always expanded.
  final String? preferenceKey;

  const GlassSummaryCard({
    super.key,
    required this.title,
    required this.amount,
    required this.stats,
    this.trailing,
    this.radius = 22,
    this.preferenceKey,
  });

  @override
  State<GlassSummaryCard> createState() => _GlassSummaryCardState();
}

class _GlassSummaryCardState extends State<GlassSummaryCard> {
  bool _expanded = OverviewCollapsePrefs.defaultExpanded;
  bool _loaded = false;

  bool get _collapsible => widget.preferenceKey != null;

  @override
  void initState() {
    super.initState();
    if (_collapsible) _load();
  }

  @override
  void didUpdateWidget(covariant GlassSummaryCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.preferenceKey != widget.preferenceKey) {
      _loaded = false;
      _expanded = OverviewCollapsePrefs.defaultExpanded;
      if (_collapsible) _load();
    }
  }

  Future<void> _load() async {
    final key = widget.preferenceKey;
    if (key == null) return;
    final expanded = await OverviewCollapsePrefs.isExpanded(key);
    if (!mounted) return;
    setState(() {
      _expanded = expanded;
      _loaded = true;
    });
  }

  Future<void> _toggle() async {
    final key = widget.preferenceKey;
    if (key == null) return;
    final next = !_expanded;
    setState(() => _expanded = next);
    await OverviewCollapsePrefs.setExpanded(key, next);
  }

  @override
  Widget build(BuildContext context) {
    if (_collapsible) {
      final expanded = !_loaded || _expanded;
      if (!expanded) {
        final l10n =
            AppLocalizations.of(LanguageService.instance.currentLanguage);
        return CollapsedOverviewBar(
          title: widget.title,
          value: widget.amount,
          trailing: widget.trailing,
          tooltip: l10n.expandOverview,
          onTap: _toggle,
        );
      }
    }

    return _buildExpanded(context);
  }

  Widget _buildExpanded(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final bar = AppColors.appBar(context);
    final themeColor = Theme.of(context).primaryColor;
    final l10n = AppLocalizations.of(LanguageService.instance.currentLanguage);
    final radius = widget.radius;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(alpha: isDark ? 0.45 : 0.22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: CustomPaint(
            foregroundPainter: GlassBevelBorderPainter(
              isDark: isDark,
              themeColor: themeColor,
              radius: radius,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                // Same vertical fill as the top navbar.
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
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.title.toUpperCase(),
                            style: TextStyle(
                              fontFamily: 'Literata',
                              fontWeight: FontWeight.w600,
                              fontSize: 11,
                              letterSpacing: 0.8,
                              color: AppTheme.white.withValues(alpha: 0.75),
                            ),
                          ),
                        ),
                        if (_collapsible)
                          Tooltip(
                            message: l10n.collapseOverview,
                            child: InkWell(
                              onTap: _toggle,
                              customBorder: const CircleBorder(),
                              child: Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: Icon(
                                  Icons.keyboard_arrow_up_rounded,
                                  size: 22,
                                  color: AppTheme.white.withValues(alpha: 0.95),
                                ),
                              ),
                            ),
                          ),
                        widget.trailing ??
                            Container(
                              width: 34,
                              height: 34,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppTheme.white.withValues(alpha: 0.15),
                                border: Border.all(
                                  color: AppTheme.white.withValues(alpha: 0.2),
                                ),
                              ),
                              child: const Text(
                                '₹',
                                style: TextStyle(
                                  fontFamily: 'Literata',
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: AppTheme.white,
                                ),
                              ),
                            ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.amount,
                      style: const TextStyle(
                        fontFamily: 'Literata',
                        fontWeight: FontWeight.w800,
                        fontSize: 30,
                        color: AppTheme.white,
                        height: 1.1,
                      ),
                    ),
                    if (widget.stats.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Container(
                        height: 1,
                        color: AppTheme.white.withValues(alpha: 0.16),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          for (var i = 0; i < widget.stats.length; i++) ...[
                            if (i > 0) _divider(),
                            Expanded(
                              child: Column(
                                children: [
                                  Text(
                                    widget.stats[i].value,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: 'Literata',
                                      fontWeight: FontWeight.w800,
                                      fontSize: 16,
                                      color: AppTheme.white,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    widget.stats[i].label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Literata',
                                      fontWeight: FontWeight.w500,
                                      fontSize: 11,
                                      color: AppTheme.white.withValues(
                                        alpha: 0.7,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _divider() {
    return Container(
      width: 1,
      height: 28,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      color: AppTheme.white.withValues(alpha: 0.2),
    );
  }
}
