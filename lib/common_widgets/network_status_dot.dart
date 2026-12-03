import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Small yellow warning dot for no / poor / lost network (navbar + header).
class NetworkStatusDot extends StatefulWidget {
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
  State<NetworkStatusDot> createState() => _NetworkStatusDotState();
}

class _NetworkStatusDotState extends State<NetworkStatusDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dot = Semantics(
      label: widget.semanticsLabel ?? widget.tooltip,
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, _) {
          final t = Curves.easeInOut.transform(_pulse.value);
          return Container(
            key: NetworkStatusDot.indicatorKey,
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Color.lerp(
                const Color(0xFFFFC107),
                const Color(0xFFFFEB3B),
                t,
              ),
              border: Border.all(
                color: AppTheme.white.withValues(alpha: 0.85),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(
                    0xFFFFC107,
                  ).withValues(alpha: 0.45 + 0.25 * t),
                  blurRadius: 4 + 2 * t,
                  spreadRadius: 0.5,
                ),
              ],
            ),
          );
        },
      ),
    );

    if (widget.tooltip == null || widget.tooltip!.isEmpty) return dot;
    return Tooltip(message: widget.tooltip!, child: dot);
  }
}
