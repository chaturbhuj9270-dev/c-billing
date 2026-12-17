import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Small yellow warning dot for no / poor / lost network (navbar + header).
///
/// Steady (not pulsing) so a long-lived offline/poor state does not look like
/// an endless "cloud sync" animation.
class NetworkStatusDot extends StatelessWidget {
  final String? tooltip;
  final String? semanticsLabel;
  final double size;

  const NetworkStatusDot({
    super.key,
    this.tooltip,
    this.semanticsLabel,
    this.size = 9,
  });

  static const Key indicatorKey = ValueKey('network_status_dot');

  @override
  Widget build(BuildContext context) {
    final dot = Semantics(
      label: semanticsLabel ?? tooltip,
      child: Container(
        key: indicatorKey,
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFFFFC107),
          border: Border.all(
            color: AppTheme.white.withValues(alpha: 0.85),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFFC107).withValues(alpha: 0.45),
              blurRadius: 4,
              spreadRadius: 0.5,
            ),
          ],
        ),
      ),
    );

    if (tooltip == null || tooltip!.isEmpty) return dot;
    return Tooltip(message: tooltip!, child: dot);
  }
}
