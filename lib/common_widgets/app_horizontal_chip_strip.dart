import 'package:flutter/material.dart';

import '../core/localization/app_localizations.dart';
import '../core/services/language_service.dart';
import '../core/theme/app_depth.dart';
import '../core/theme/app_theme.dart';

/// Horizontal page tabs/chips in a rounded bar, with circular left/right arrows
/// when the row overflows.
///
/// Arrows sit inside the bar and do not cover the chips. Tapping an arrow
/// scrolls the row. Filter and sort callbacks stay on the chips themselves.
class AppHorizontalChipStrip extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final ScrollPhysics? physics;

  /// When false, arrows still appear on overflow but the outer rounded bar is
  /// omitted. Use this when the parent already draws the bar, or when the row
  /// holds tall summary cards rather than tabs.
  final bool framed;

  const AppHorizontalChipStrip({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.physics,
    this.framed = true,
  });

  @override
  State<AppHorizontalChipStrip> createState() => _AppHorizontalChipStripState();
}

class _AppHorizontalChipStripState extends State<AppHorizontalChipStrip> {
  final ScrollController _controller = ScrollController();
  bool _overflow = false;
  bool _canScrollLeft = false;
  bool _canScrollRight = false;
  bool _syncScheduled = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_syncScrollState);
    _scheduleScrollSync();
  }

  @override
  void didUpdateWidget(covariant AppHorizontalChipStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    _scheduleScrollSync();
  }

  void _scheduleScrollSync() {
    if (_syncScheduled) return;
    _syncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;
      _syncScrollState();
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_syncScrollState);
    _controller.dispose();
    super.dispose();
  }

  void _syncScrollState() {
    if (!mounted || !_controller.hasClients) return;
    final position = _controller.position;
    final overflow = position.maxScrollExtent > 0.5;
    final canLeft = overflow && position.pixels > 0.5;
    final canRight =
        overflow && position.pixels < position.maxScrollExtent - 0.5;
    if (overflow == _overflow &&
        canLeft == _canScrollLeft &&
        canRight == _canScrollRight) {
      return;
    }
    setState(() {
      _overflow = overflow;
      _canScrollLeft = canLeft;
      _canScrollRight = canRight;
    });
  }

  Future<void> _nudge({required bool forward}) async {
    if (!_controller.hasClients) return;
    final position = _controller.position;
    final delta = position.viewportDimension * 0.72;
    final target = (position.pixels + (forward ? delta : -delta)).clamp(
      0.0,
      position.maxScrollExtent,
    );
    await _controller.animateTo(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations(LanguageService.instance.currentLanguage);
    final scroll = NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) {
        _scheduleScrollSync();
        return false;
      },
      child: SingleChildScrollView(
        controller: _controller,
        scrollDirection: Axis.horizontal,
        padding: widget.framed
            ? const EdgeInsets.symmetric(horizontal: 4)
            : EdgeInsets.zero,
        physics: widget.physics,
        child: widget.child,
      ),
    );

    final row = Row(
      children: [
        if (_overflow) ...[
          _ArrowButton(
            icon: Icons.chevron_left_rounded,
            tooltip: l.scrollTabsLeft,
            enabled: _canScrollLeft,
            onTap: () => _nudge(forward: false),
          ),
          const SizedBox(width: 6),
        ],
        Expanded(child: scroll),
        if (_overflow) ...[
          const SizedBox(width: 6),
          _ArrowButton(
            icon: Icons.chevron_right_rounded,
            tooltip: l.scrollTabsRight,
            enabled: _canScrollRight,
            onTap: () => _nudge(forward: true),
          ),
        ],
      ],
    );

    final content = widget.framed
        ? Container(
            key: const ValueKey('app-horizontal-chip-strip-bar'),
            padding: const EdgeInsets.fromLTRB(6, 5, 6, 5),
            decoration: BoxDecoration(
              color: AppColors.card(context),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.border(context)),
              boxShadow: AppDepth.card(context),
            ),
            child: row,
          )
        : row;

    return Padding(padding: widget.padding, child: content);
  }
}

class _ArrowButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool enabled;
  final VoidCallback onTap;

  const _ArrowButton({
    required this.icon,
    required this.tooltip,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final iconColor = enabled
        ? AppColors.primaryText(context)
        : AppColors.mutedText(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.isDark(context)
            ? AppTheme.darkScaffold
            : AppColors.chipFill(context),
        shape: CircleBorder(
          side: BorderSide(color: AppColors.border(context)),
        ),
        child: InkWell(
          onTap: enabled ? onTap : null,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(icon, size: 20, color: iconColor),
          ),
        ),
      ),
    );
  }
}
