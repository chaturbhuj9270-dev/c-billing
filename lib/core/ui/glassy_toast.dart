import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/common_widgets/glass_bevel_frame.dart';
import 'package:c_billing/core/ui/glassy_toast_style.dart';

export 'glassy_toast_style.dart';

/// Top pill toast: frosted glass (like the bottom tab bar), tinted by severity.
class GlassyToast {
  static OverlayEntry? _currentEntry;

  static void show(
    BuildContext context,
    String message, {
    String? subtitle,
    bool isError = false,
    GlassyToastKind? kind,
    IconData? icon,
    Duration duration = const Duration(milliseconds: 3200),
  }) {
    dismiss();

    final overlay = Overlay.maybeOf(context, rootOverlay: true) ??
        Overlay.maybeOf(context);
    if (overlay == null) {
      debugPrint('[GlassyToast] No Overlay found; message="$message"');
      return;
    }
    final mediaQuery = MediaQuery.maybeOf(context) ??
        MediaQueryData.fromView(
          WidgetsBinding.instance.platformDispatcher.views.first,
        );

    final resolved = GlassyToastStyle.resolveKind(isError: isError, kind: kind);
    final isDark = AppColors.isDark(context);
    final themeAction = AppColors.action(context);
    final accent =
        GlassyToastStyle.fixedAccent(resolved) ?? themeAction;

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _GlassyToastWidget(
        title: message,
        subtitle: subtitle,
        kind: resolved,
        accent: accent,
        isDark: isDark,
        icon: icon,
        duration: duration,
        topPadding: mediaQuery.padding.top,
        onDismiss: () {
          // A newer message has already taken this one away.
          if (_currentEntry != entry) return;
          _currentEntry = null;
          entry.remove();
        },
      ),
    );

    _currentEntry = entry;
    overlay.insert(entry);
  }

  static void success(
    BuildContext context,
    String message, {
    String? subtitle,
    IconData? icon,
    Duration duration = const Duration(milliseconds: 3200),
  }) {
    show(
      context,
      message,
      subtitle: subtitle,
      kind: GlassyToastKind.success,
      icon: icon,
      duration: duration,
    );
  }

  static void error(
    BuildContext context,
    String message, {
    String? subtitle,
    IconData? icon,
    Duration duration = const Duration(milliseconds: 3200),
  }) {
    show(
      context,
      message,
      subtitle: subtitle,
      kind: GlassyToastKind.error,
      icon: icon,
      duration: duration,
    );
  }

  static void warning(
    BuildContext context,
    String message, {
    String? subtitle,
    IconData? icon,
    Duration duration = const Duration(milliseconds: 3200),
  }) {
    show(
      context,
      message,
      subtitle: subtitle,
      kind: GlassyToastKind.warning,
      icon: icon,
      duration: duration,
    );
  }

  static void primary(
    BuildContext context,
    String message, {
    String? subtitle,
    IconData? icon,
    Duration duration = const Duration(milliseconds: 3200),
  }) {
    show(
      context,
      message,
      subtitle: subtitle,
      kind: GlassyToastKind.primary,
      icon: icon,
      duration: duration,
    );
  }

  static void dismiss() {
    _currentEntry?.remove();
    _currentEntry = null;
  }
}

class _GlassyToastWidget extends StatefulWidget {
  final String title;
  final String? subtitle;
  final GlassyToastKind kind;
  final Color accent;
  final bool isDark;
  final IconData? icon;
  final Duration duration;
  final double topPadding;
  final VoidCallback onDismiss;

  const _GlassyToastWidget({
    required this.title,
    this.subtitle,
    required this.kind,
    required this.accent,
    required this.isDark,
    this.icon,
    required this.duration,
    required this.topPadding,
    required this.onDismiss,
  });

  @override
  State<_GlassyToastWidget> createState() => _GlassyToastWidgetState();
}

class _GlassyToastWidgetState extends State<_GlassyToastWidget>
    with TickerProviderStateMixin {
  late final AnimationController _enter;
  late final AnimationController _life;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;
  late final Animation<double> _scale;

  bool _dismissed = false;

  static const double _radius = 28;

  @override
  void initState() {
    super.initState();

    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
      reverseDuration: const Duration(milliseconds: 240),
    );
    _life = AnimationController(vsync: this, duration: widget.duration);

    final curve = CurvedAnimation(
      parent: _enter,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    _slide = Tween<Offset>(
      begin: const Offset(0, -0.35),
      end: Offset.zero,
    ).animate(curve);
    _fade = Tween<double>(begin: 0, end: 1).animate(curve);
    _scale = Tween<double>(begin: 0.94, end: 1).animate(curve);

    _enter.forward();
    _life.forward().whenComplete(_autoDismiss);
  }

  void _autoDismiss() {
    if (_dismissed || !mounted) return;
    _dismissed = true;
    _life.stop();
    _enter.reverse().then((_) {
      if (mounted) widget.onDismiss();
    });
  }

  @override
  void dispose() {
    _enter.dispose();
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.accent;
    final isDark = widget.isDark;
    final iconBg = accent.withValues(alpha: isDark ? 0.28 : 0.16);
    final iconData = widget.icon ?? GlassyToastStyle.defaultIcon(widget.kind);
    final screenW = MediaQuery.sizeOf(context).width;
    final toastW = (screenW - 32).clamp(280.0, 420.0);
    final textColor = isDark ? AppTheme.darkTextPrimary : AppColors.primaryText(context);
    final mutedColor =
        isDark ? AppTheme.darkTextMuted : AppTheme.black.withValues(alpha: 0.55);

    final card = AnimatedBuilder(
      animation: Listenable.merge([_enter, _life]),
      builder: (context, _) {
        final life = 1.0 - _life.value;
        return FadeTransition(
          opacity: _fade,
          child: ScaleTransition(
            scale: _scale,
            child: Material(
              color: AppTheme.transparent,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(_radius),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: isDark ? 0.32 : 0.18),
                      blurRadius: 22,
                      offset: const Offset(0, 8),
                    ),
                    BoxShadow(
                      color: AppTheme.black.withValues(
                        alpha: isDark ? 0.40 : 0.10,
                      ),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(_radius),
                  child: BackdropFilter(
                    filter: ImageFilter.compose(
                      outer: const ColorFilter.matrix(<double>[
                        1.25, -0.12, -0.12, 0, 0, //
                        -0.12, 1.25, -0.12, 0, 0, //
                        -0.12, -0.12, 1.25, 0, 0, //
                        0, 0, 0, 1, 0,
                      ]),
                      inner: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                    ),
                    child: CustomPaint(
                      foregroundPainter: GlassBevelBorderPainter(
                        isDark: isDark,
                        themeColor: accent,
                        radius: _radius,
                        strokeWidth: 1.1,
                      ),
                      child: SizedBox(
                        width: toastW,
                        child: Stack(
                          children: [
                            // Kind-tinted glass fill (nav-bar style).
                            Positioned.fill(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color.lerp(
                                        AppTheme.white,
                                        accent,
                                        isDark ? 0.22 : 0.10,
                                      )!.withValues(
                                        alpha: isDark ? 0.28 : 0.55,
                                      ),
                                      accent.withValues(
                                        alpha: isDark ? 0.18 : 0.20,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            // Glossy upper sheen.
                            Positioned(
                              left: 0,
                              right: 0,
                              top: 0,
                              height: 36,
                              child: IgnorePointer(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        AppTheme.white.withValues(
                                          alpha: isDark ? 0.28 : 0.72,
                                        ),
                                        AppTheme.white.withValues(alpha: 0),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 12, 8, 14),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: iconBg,
                                      border: Border.all(
                                        color: accent.withValues(
                                          alpha: isDark ? 0.45 : 0.35,
                                        ),
                                      ),
                                    ),
                                    child: Icon(
                                      iconData,
                                      color: accent,
                                      size: 22,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          widget.title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTextStyle(
                                            fontFamily: 'Poppins',
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            height: 1.2,
                                            color: textColor,
                                            decoration: TextDecoration.none,
                                          ),
                                        ),
                                        if (widget.subtitle != null &&
                                            widget.subtitle!
                                                .trim()
                                                .isNotEmpty) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            widget.subtitle!,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTextStyle(
                                              fontFamily: 'Poppins',
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w500,
                                              height: 1.25,
                                              color: mutedColor,
                                              decoration: TextDecoration.none,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: _autoDismiss,
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 36,
                                      minHeight: 36,
                                    ),
                                    icon: Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: mutedColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Positioned(
                              left: 14,
                              right: 14,
                              bottom: 0,
                              child: IgnorePointer(
                                child: SizedBox(
                                  height: 3,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(99),
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: FractionallySizedBox(
                                        widthFactor: life.clamp(0.0, 1.0),
                                        child: ColoredBox(color: accent),
                                      ),
                                    ),
                                  ),
                                ),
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
          ),
        );
      },
    );

    return Positioned(
      top: widget.topPadding + 12,
      left: 0,
      right: 0,
      child: Align(
        alignment: Alignment.topCenter,
        child: SlideTransition(
          position: _slide,
          child: GestureDetector(
            onVerticalDragUpdate: (d) {
              if ((d.primaryDelta ?? 0) < -8) _autoDismiss();
            },
            child: card,
          ),
        ),
      ),
    );
  }
}
