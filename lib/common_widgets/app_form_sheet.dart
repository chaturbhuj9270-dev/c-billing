import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/ui/desktop_canvas.dart';
import '../features/app_tour/app_tour.dart';
import 'desktop_drawer_scope.dart';
import 'glass_bottom_sheet.dart';

/// Header color for form drawers (matches purchase Add Product sheet).
Color appFormSheetHeaderColor(BuildContext context) {
  return AppColors.isDark(context)
      ? AppTheme.headerDarkStart
      : AppColors.action(context);
}

/// Forest-green branded header: icon tile, Poppins title + subtitle, circular X.
///
/// Canonical chrome extracted from the purchase-screen Add New Product sheet.
class AppFormSheetHeader extends StatelessWidget {
  /// Null hides the icon tile and uses the compact title bar.
  final IconData? icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onClose;
  final bool showClose;
  /// Optional chip/badge before the close control (e.g. item count).
  final Widget? trailing;

  const AppFormSheetHeader({
    super.key,
    this.icon,
    required this.title,
    this.subtitle,
    this.onClose,
    this.showClose = true,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final inDrawer = DesktopDrawerScope.maybeOf(context) != null;
    final closeVisible =
        showClose && (inDrawer || !DesktopCanvas.isDesktopPlatform);
    final headerGreen = appFormSheetHeaderColor(context);
    final compact = icon == null;

    final header = Container(
      width: double.infinity,
      padding: compact
          ? const EdgeInsets.fromLTRB(18, 10, 10, 10)
          : const EdgeInsets.fromLTRB(18, 14, 12, 18),
      decoration: BoxDecoration(
        color: headerGreen,
        // The side drawer already clips its own corners.
        borderRadius: inDrawer
            ? null
            : const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            if (!compact) ...[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppTheme.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: AppTheme.white, size: 22),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const AppTextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'Poppins',
                      color: AppTheme.white,
                    ),
                  ),
                  if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: AppTextStyle(
                        fontSize: 13,
                        fontFamily: 'Poppins',
                        color: AppTheme.white.withValues(alpha: 0.78),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              trailing!,
              const SizedBox(width: 4),
            ],
            TourPartButton(
              builder: (explain) => IconButton(
                onPressed: explain,
                visualDensity: VisualDensity.compact,
                icon: Container(
                  padding: EdgeInsets.all(compact ? 9 : 6),
                  decoration: BoxDecoration(
                    color: AppTheme.white.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.question_mark_rounded,
                    size: 18,
                    color: AppTheme.white,
                  ),
                ),
              ),
            ),
            if (closeVisible)
              IconButton(
                onPressed: onClose ?? () => Navigator.of(context).maybePop(),
                icon: Container(
                  padding: EdgeInsets.all(compact ? 9 : 6),
                  decoration: BoxDecoration(
                    color: compact
                        ? AppTheme.white
                        : AppTheme.white.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: compact ? headerGreen : AppTheme.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    return inDrawer && closeVisible
        ? DesktopDrawerHeader(child: header)
        : header;
  }
}

/// Sticky Cancel (outlined) + wider primary action footer.
class AppFormSheetFooter extends StatelessWidget {
  final String cancelLabel;
  final VoidCallback? onCancel;
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final IconData? primaryIcon;
  final bool primaryLoading;
  final Widget? leading;

  const AppFormSheetFooter({
    super.key,
    required this.cancelLabel,
    this.onCancel,
    required this.primaryLabel,
    this.onPrimary,
    this.primaryIcon = Icons.add_rounded,
    this.primaryLoading = false,
    this.leading,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final cardBg = isDark ? AppColors.card(context) : AppTheme.white;
    final enabled = onPrimary != null && !primaryLoading;

    final cancel = Expanded(
      child: OutlinedButton(
        onPressed: onCancel ?? () => Navigator.of(context).maybePop(),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.actionBright(context),
          side: BorderSide(
            color: AppColors.action(context).withValues(alpha: 0.45),
          ),
          backgroundColor: cardBg,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Text(
          cancelLabel,
          style: const AppTextStyle(
            fontWeight: FontWeight.w700,
            fontFamily: 'Poppins',
          ),
        ),
      ),
    );

    final primary = Expanded(
      flex: 2,
      child: ElevatedButton(
        onPressed: enabled ? onPrimary : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: isDark
              ? AppColors.action(context)
              : const Color(0xFFD8F0E3),
          foregroundColor: isDark
              ? AppTheme.white
              : AppColors.action(context),
          disabledBackgroundColor: AppTheme.grey300,
          disabledForegroundColor: AppTheme.grey700,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: primaryLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (primaryIcon != null) ...[
                    Icon(primaryIcon, size: 20),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      primaryLabel,
                      overflow: TextOverflow.ellipsis,
                      style: const AppTextStyle(
                        fontWeight: FontWeight.w800,
                        fontFamily: 'Poppins',
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      decoration: BoxDecoration(
        color: cardBg,
        border: Border(
          top: BorderSide(color: AppColors.border(context)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (leading != null) ...[
              Align(alignment: Alignment.centerLeft, child: leading!),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                cancel,
                const SizedBox(width: 12),
                primary,
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// White card with soft shadow and optional dark-green ALL CAPS section title.
///
/// Pass [title] null/empty when fields should sit as normal form inputs without
/// a separate section label (e.g. product custom fields on Edit Purchase).
class AppFormSectionCard extends StatelessWidget {
  final String? title;
  final List<Widget> children;
  final Color? background;

  const AppFormSectionCard({
    super.key,
    this.title,
    required this.children,
    this.background,
  });

  @override
  Widget build(BuildContext context) {
    final bg = background ??
        (AppColors.isDark(context) ? AppColors.card(context) : AppTheme.white);
    final heading = title?.trim();
    final showTitle = heading != null && heading.isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border(context)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.black.withValues(
              alpha: AppColors.isDark(context) ? 0.25 : 0.04,
            ),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showTitle) ...[
            Text(
              heading.toUpperCase(),
              style: AppTextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                fontFamily: 'Poppins',
                color: AppColors.actionBright(context),
              ),
            ),
            const SizedBox(height: 14),
          ],
          ...children,
        ],
      ),
    );
  }
}

/// Column layout: branded header + scrollable body + sticky footer.
///
/// Use as the child of [GlassDraggableSheet] so form drawers share one look.
class AppFormSheetScaffold extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget body;
  final Widget? footer;
  final ScrollController? scrollController;
  final VoidCallback? onClose;
  final bool showClose;
  final EdgeInsetsGeometry bodyPadding;
  final Color? bodyBackground;

  const AppFormSheetScaffold({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.body,
    this.footer,
    this.scrollController,
    this.onClose,
    this.showClose = true,
    this.bodyPadding = const EdgeInsets.fromLTRB(16, 16, 16, 12),
    this.bodyBackground,
  });

  @override
  Widget build(BuildContext context) {
    final bg = bodyBackground ?? AppColors.scaffold(context);

    return ColoredBox(
      color: bg,
      child: Column(
        children: [
          AppFormSheetHeader(
            icon: icon,
            title: title,
            subtitle: subtitle,
            onClose: onClose,
            showClose: showClose,
          ),
          Expanded(
            child: SingleChildScrollView(
              controller: scrollController,
              padding: bodyPadding,
              child: RepaintBoundary(child: body),
            ),
          ),
          ?footer,
        ],
      ),
    );
  }
}

/// Opens a form drawer with shared chrome. Phone uses [GlassDraggableSheet];
/// desktop uses the existing side drawer from [showAppBottomSheet].
Future<T?> showAppFormSheet<T>({
  required BuildContext context,
  required Widget Function(BuildContext context, ScrollController controller)
      builder,
  double initialChildSize = 0.78,
  double minChildSize = 0.4,
  double maxChildSize = 0.95,
  bool isDismissible = true,
  bool enableDrag = true,
  bool useRootNavigator = false,
}) {
  return showAppBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTheme.transparent,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    useRootNavigator: useRootNavigator,
    builder: (sheetContext) => GlassDraggableSheet(
      initialChildSize: initialChildSize,
      minChildSize: minChildSize,
      maxChildSize: maxChildSize,
      closeOnMinExtent: isDismissible,
      builder: builder,
    ),
  );
}
