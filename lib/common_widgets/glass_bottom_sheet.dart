import 'dart:ui';

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/ui/desktop_canvas.dart';
import '../features/app_tour/app_tour.dart';
import 'desktop_drawer_scope.dart';
import 'glass_bevel_frame.dart';

// Side drawers fill the panel. Phone sheets keep their shorter height.
double drawerSheetSize(double mobile) =>
    DesktopCanvas.isDesktopPlatform ? 1 : mobile;

const BorderRadius kGlassSheetRadius = BorderRadius.vertical(
  top: Radius.circular(28),
);

/// Drag handle used at the top of mobile drawers.
class GlassSheetHandle extends StatelessWidget {
  const GlassSheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 10),
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.mutedText(context).withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
      ],
    );
  }
}

// Bottom drawer card with a raised green 3D glass rim (shared by all sheets).
class GlassSheetCard extends StatelessWidget {
  final Widget child;
  final bool showClose;
  final VoidCallback? onClose;

  const GlassSheetCard({
    super.key,
    required this.child,
    this.showClose = false,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final green = AppColors.actionBright(context);
    final card = AppColors.card(context);
    final tintedTop = Color.lerp(card, green, isDark ? 0.14 : 0.07)!;
    final tintedBottom = Color.lerp(card, green, isDark ? 0.06 : 0.03)!;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: kGlassSheetRadius,
        boxShadow: [
          BoxShadow(
            color: green.withValues(alpha: isDark ? 0.22 : 0.14),
            blurRadius: 22,
            offset: const Offset(0, -4),
          ),
          BoxShadow(
            color: AppTheme.black.withValues(alpha: isDark ? 0.4 : 0.12),
            blurRadius: 28,
            offset: const Offset(0, -10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: kGlassSheetRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: CustomPaint(
            foregroundPainter: GlassBevelBorderPainter(
              isDark: isDark,
              themeColor: green,
              radius: 28,
              borderRadius: kGlassSheetRadius,
              strokeWidth: 1.7,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color.lerp(AppTheme.white, tintedTop, isDark ? 0.85 : 0.55)!
                        .withValues(alpha: isDark ? 0.72 : 0.88),
                    tintedTop.withValues(alpha: isDark ? 0.78 : 0.92),
                    tintedBottom.withValues(alpha: isDark ? 0.9 : 0.96),
                  ],
                  stops: const [0.0, 0.35, 1.0],
                ),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: Stack(
                  children: [
                    child,
                    if (showClose)
                      Positioned(
                        top: 4,
                        right: 4,
                        child: IconButton(
                          onPressed:
                              onClose ?? () => Navigator.of(context).maybePop(),
                          icon: Icon(
                            Icons.close_rounded,
                            color: AppColors.secondaryText(context),
                            size: 22,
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
    );
  }
}

/// True bottom drawer: sizes to [initialChildSize] of the screen (not full page).
/// Put this as the root returned from [showAppBottomSheet] builders on mobile.
class GlassDraggableSheet extends StatefulWidget {
  final ScrollableWidgetBuilder builder;
  final double initialChildSize;
  final double minChildSize;
  final double maxChildSize;
  final bool showClose;
  final VoidCallback? onClose;

  /// False keeps the sheet open when it is dragged down to [minChildSize].
  final bool closeOnMinExtent;

  const GlassDraggableSheet({
    super.key,
    required this.builder,
    this.initialChildSize = 0.58,
    this.minChildSize = 0.38,
    this.maxChildSize = 0.92,
    this.showClose = false,
    this.onClose,
    this.closeOnMinExtent = true,
  });

  @override
  State<GlassDraggableSheet> createState() => _GlassDraggableSheetState();
}

class _GlassDraggableSheetState extends State<GlassDraggableSheet> {
  ScrollController? _desktopScroll;

  @override
  void initState() {
    super.initState();
    if (DesktopCanvas.isDesktopPlatform) {
      _desktopScroll = ScrollController();
    }
  }

  @override
  void dispose() {
    _desktopScroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Side drawer already provides the panel chrome — fill it.
    if (DesktopCanvas.isDesktopPlatform) {
      return widget.builder(context, _desktopScroll!);
    }

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: widget.initialChildSize,
      minChildSize: widget.minChildSize,
      maxChildSize: widget.maxChildSize,
      shouldCloseOnMinExtent: widget.closeOnMinExtent,
      builder: (context, controller) {
        return GlassSheetCard(
          showClose: widget.showClose,
          onClose: widget.onClose,
          child: SafeArea(
            top: false,
            child: widget.builder(context, controller),
          ),
        );
      },
    );
  }
}

/// Fixed-height glass drawer anchored to the bottom (non-draggable).
class GlassFixedSheet extends StatelessWidget {
  final Widget child;
  final double heightFactor;
  final bool showClose;
  final VoidCallback? onClose;

  const GlassFixedSheet({
    super.key,
    required this.child,
    this.heightFactor = 0.62,
    this.showClose = false,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    if (DesktopCanvas.isDesktopPlatform) return child;
    final h = MediaQuery.sizeOf(context).height * heightFactor;
    return Align(
      alignment: Alignment.bottomCenter,
      child: GlassSheetCard(
        showClose: showClose,
        onClose: onClose,
        child: SizedBox(
          height: h,
          child: SafeArea(top: false, child: child),
        ),
      ),
    );
  }
}

/// Backward-compatible helper for [GlassFixedSheet].
Widget glassFixedSheet({
  required BuildContext context,
  required Widget child,
  double heightFactor = 0.62,
  bool showClose = false,
  VoidCallback? onClose,
}) {
  return GlassFixedSheet(
    heightFactor: heightFactor,
    showClose: showClose,
    onClose: onClose,
    child: child,
  );
}

bool _isGlassDrawerRoot(Widget content) =>
    content is GlassDraggableSheet || content is GlassFixedSheet;

// Modal bottom sheet. Prefer returning [GlassDraggableSheet] /
// [GlassFixedSheet] from scroll-controlled builders so the panel is a
// bottom drawer, not a full-page sheet.
Future<T?> showAppBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  Color? backgroundColor,
  bool useSafeArea = false,
  bool isDismissible = true,
  bool enableDrag = true,
  bool useRootNavigator = false,
  bool showClose = false,
  VoidCallback? onClose,
}) {
  if (DesktopCanvas.isDesktopPlatform) {
    return _showDesktopSideDrawer<T>(
      context: context,
      builder: builder,
      isDismissible: isDismissible,
      useRootNavigator: useRootNavigator,
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: useSafeArea,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    useRootNavigator: useRootNavigator,
    backgroundColor: AppTheme.transparent,
    barrierColor: AppTheme.black.withValues(alpha: 0.45),
    elevation: 0,
    // No shape/clip on the modal itself — glass card owns the radius.
    builder: (sheetContext) {
      final bottomInset = MediaQuery.viewInsetsOf(sheetContext).bottom;
      final content = builder(sheetContext);
      final Widget sheet;
      if (!isScrollControlled) {
        sheet = GlassSheetCard(
          showClose: showClose,
          onClose: onClose,
          child: SafeArea(top: false, child: content),
        );
      } else if (_isGlassDrawerRoot(content)) {
        sheet = content;
      } else {
        // Legacy builders: wrap as a bottom-anchored glass drawer so they
        // don't expand into a full-page panel.
        sheet = Align(
          alignment: Alignment.bottomCenter,
          child: GlassSheetCard(
            showClose: showClose,
            onClose: onClose,
            child: SafeArea(top: false, child: content),
          ),
        );
      }
      return Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: sheet,
      );
    },
  );
}

// Panel docked to the right edge. The page behind stays visible and dimmed.
Future<T?> _showDesktopSideDrawer<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  required bool isDismissible,
  required bool useRootNavigator,
  bool wide = false,
}) {
  final headers = ValueNotifier<int>(0);
  return showGeneralDialog<T>(
    context: context,
    useRootNavigator: useRootNavigator,
    barrierDismissible: isDismissible,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: AppTheme.black.withValues(
      alpha: AppColors.isDark(context) ? 0.56 : 0.32,
    ),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (dialogContext, animation, secondaryAnimation) {
      final media = MediaQuery.of(dialogContext);
      final fraction = wide ? 0.5 : 0.34;
      final minWidth = wide ? 520.0 : 380.0;
      final maxWidth = wide ? 760.0 : 460.0;
      final panelWidth = (media.size.width * fraction).clamp(minWidth, maxWidth);
      final width = panelWidth > media.size.width - 24
          ? media.size.width - 24
          : panelWidth;
      final height =
          media.size.height - media.padding.vertical - media.viewInsets.bottom;
      const radius = BorderRadius.horizontal(left: Radius.circular(20));
      return Padding(
        padding: EdgeInsets.only(
          top: media.padding.top,
          bottom: media.padding.bottom + media.viewInsets.bottom,
        ),
        child: Align(
          alignment: Alignment.centerRight,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: [
                BoxShadow(
                  color: AppTheme.black.withValues(alpha: 0.18),
                  blurRadius: 32,
                  offset: const Offset(-8, 0),
                ),
              ],
            ),
            child: Material(
              color: AppColors.card(dialogContext),
              borderRadius: radius,
              clipBehavior: Clip.antiAlias,
              child: SizedBox(
                width: width,
                height: height < 240 ? 240 : height,
                child: DesktopDrawerScope(
                  headers: headers,
                  child: Column(
                    children: [
                      ValueListenableBuilder<int>(
                        valueListenable: headers,
                        builder: (context, count, _) => count > 0
                            ? const SizedBox.shrink()
                            : Padding(
                                padding: const EdgeInsets.all(8),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    TourPartButton(
                                      builder: (explain) => IconButton(
                                        onPressed: explain,
                                        icon: Icon(
                                          Icons.question_mark_rounded,
                                          size: 20,
                                          color: AppColors.secondaryText(
                                            context,
                                          ),
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: isDismissible
                                          ? () => Navigator.of(
                                              dialogContext,
                                            ).maybePop()
                                          : null,
                                      tooltip: MaterialLocalizations.of(
                                        context,
                                      ).closeButtonTooltip,
                                      icon: Icon(
                                        Icons.close_rounded,
                                        size: 20,
                                        color: AppColors.secondaryText(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                      ),
                      Expanded(child: builder(dialogContext)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final slide = Tween<Offset>(
        begin: const Offset(0.12, 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic));
      return FadeTransition(
        opacity: animation,
        child: SlideTransition(position: slide, child: child),
      );
    },
  );
}

// Opens a full page. Phones push a route. Web, Windows, and macOS use the same right-hand drawer as the customer sheet, without a top navigation bar.
Future<T?> showAppPage<T>(BuildContext context, Widget page) {
  if (!DesktopCanvas.isDesktopPlatform) {
    return Navigator.of(context).push<T>(
      MaterialPageRoute<T>(builder: (_) => page),
    );
  }
  return _showDesktopSideDrawer<T>(
    context: context,
    builder: (_) => page,
    isDismissible: true,
    useRootNavigator: true,
    wide: true,
  );
}
