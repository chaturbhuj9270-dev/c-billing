import 'package:flutter/material.dart';

import '../core/theme/app_depth.dart';
import '../core/theme/app_theme.dart';
import '../core/ui/desktop_canvas.dart';
import 'glass_bevel_frame.dart';
import '../core/ui/app_motion.dart';

// Green pill used by the billing Print button.
class AppPillButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool loading;

  // Stretches across the row when this is the only button.
  final bool expanded;

  const AppPillButton({
    super.key,
    required this.label,
    required this.icon,
    this.onPressed,
    this.loading = false,
    this.expanded = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final action = AppColors.action(context);
    final enabled = onPressed != null && !loading;
    if (DesktopCanvas.isDesktopPlatform) return _desktopButton(action, enabled);
    final pill = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: action.withValues(alpha: enabled ? 0.28 : 0.1),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: CustomPaint(
          foregroundPainter: GlassBevelBorderPainter(
            isDark: isDark,
            themeColor: action,
            radius: 28,
            strokeWidth: 1.4,
          ),
          child: Material(
            color: AppTheme.transparent,
            child: InkWell(
              onTap: enabled ? onPressed : null,
              child: Ink(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color.lerp(AppTheme.white, action, isDark ? 0.72 : 0.55)!,
                      action,
                      Color.lerp(action, AppTheme.black, isDark ? 0.28 : 0.18)!,
                    ],
                  ),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: expanded ? 14 : 22,
                    vertical: 14,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize:
                        expanded ? MainAxisSize.max : MainAxisSize.min,
                    children: loading
                        ? [
                            if (icon == Icons.print_rounded)
                              const PrintingIcon(
                                printing: true,
                                size: 20,
                                color: AppTheme.white,
                              )
                            else
                              const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.4,
                                  valueColor: AlwaysStoppedAnimation(
                                    AppTheme.white,
                                  ),
                                ),
                              ),
                            const SizedBox(width: 10),
                            _pillLabel(
                              'Please wait…',
                              expanded: expanded,
                            ),
                          ]
                        : [
                            Icon(icon, size: 18, color: AppTheme.white),
                            const SizedBox(width: 8),
                            _pillLabel(label, expanded: expanded),
                          ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (!expanded) return pill;
    return SizedBox(width: double.infinity, child: pill);
  }

  /// Desktop / web: a raised button with hover and keyboard focus.
  Widget _desktopButton(Color action, bool enabled) => SizedBox(
    width: expanded ? double.infinity : null,
    child: FilledButton.icon(
      onPressed: enabled ? onPressed : null,
      style: FilledButton.styleFrom(
        backgroundColor: action,
        foregroundColor: AppTheme.white,
        elevation: 4,
        shadowColor: action,
        // Lies under the hover and focus colors.
        backgroundBuilder: (_, states, child) =>
            states.contains(WidgetState.disabled)
            ? child!
            : DecoratedBox(
                decoration: BoxDecoration(
                  gradient: AppDepth.face(action),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: child,
              ),
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const AppTextStyle(
          fontFamily: 'Poppins',
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      icon: loading
          ? const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2.2),
            )
          : Icon(icon, size: 18),
      label: Text(
        loading ? 'Please wait…' : label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    ),
  );

  /// Expanded pills sit in tight [Expanded] rows — shrink label instead of
  /// overflowing. Intrinsic (non-expanded) pills keep full-width text.
  static Widget _pillLabel(String text, {required bool expanded}) {
    final style = const AppTextStyle(
      fontFamily: 'Poppins',
      fontSize: 15,
      fontWeight: FontWeight.w800,
      color: AppTheme.white,
    );
    final label = Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: style,
    );
    if (!expanded) return label;
    return Flexible(child: label);
  }
}

// Pins [action] to the bottom-right of a drawer, matching the billing bar.
class DrawerBottomBar extends StatelessWidget {
  final Widget? leading;
  final Widget action;

  /// When true the bar has no background panel or top border; only the
  /// action itself is drawn. Default false keeps the original look.
  final bool plain;

  const DrawerBottomBar({
    super.key,
    this.leading,
    required this.action,
    this.plain = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: plain
          ? null
          : BoxDecoration(
              color: AppTheme.transparent,
              border: Border(
                top: BorderSide(
                  color: AppColors.action(context).withValues(alpha: 0.18),
                ),
              ),
            ),
      child: leading == null
          ? action
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: leading!),
                const SizedBox(width: 12),
                action,
              ],
            ),
    );
  }
}

// On desktop the action stays at the bottom of the panel. On a phone the sheet keeps its own height and the action sits under the fields.
Widget dockDrawerAction({
  required BuildContext context,
  required Widget body,
  required Widget action,
  BoxDecoration? phoneDecoration,
  EdgeInsets padding = const EdgeInsets.fromLTRB(20, 16, 20, 8),
}) {
  if (DesktopCanvas.isDesktopPlatform) {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(padding: padding, child: RepaintBoundary(child: body)),
        ),
        action,
      ],
    );
  }
  return Container(
    decoration: phoneDecoration,
    child: SingleChildScrollView(
      padding: padding.copyWith(
        bottom: padding.bottom + MediaQuery.viewInsetsOf(context).bottom + 12,
      ),
      child: RepaintBoundary(child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [body, action],
      )),
    ),
  );
}
