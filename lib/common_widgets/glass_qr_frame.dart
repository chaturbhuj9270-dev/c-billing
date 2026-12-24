import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Rounded glass border that slowly turns its colours around a QR code.
///
/// Only the border is repainted. [child] keeps its own layer on plain white
/// with a clear margin, so the code stays sharp and easy to scan. The border
/// stands still when the phone's "remove animations" setting is on.
class GlassQrFrame extends StatefulWidget {
  static const double thickness = 6;
  static const double quietMargin = 16;

  /// Width and height added around [child].
  static const double extent = 2 * (thickness + quietMargin);

  final Color color;
  final Widget child;

  const GlassQrFrame({super.key, required this.color, required this.child});

  @override
  State<GlassQrFrame> createState() => _GlassQrFrameState();
}

class _GlassQrFrameState extends State<GlassQrFrame>
    with SingleTickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _turn.stop();
    } else if (!_turn.isAnimating) {
      _turn.repeat();
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_GlassRingPainter.radius),
        boxShadow: [
          BoxShadow(
            color: widget.color.withValues(alpha: 0.2),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _GlassRingPainter(turn: _turn, color: widget.color),
          child: Padding(
            padding: const EdgeInsets.all(
              GlassQrFrame.thickness + GlassQrFrame.quietMargin,
            ),
            child: RepaintBoundary(child: widget.child),
          ),
        ),
      ),
    );
  }
}

class _GlassRingPainter extends CustomPainter {
  static const double radius = 22;

  final Animation<double> turn;
  final Color color;

  _GlassRingPainter({required this.turn, required this.color})
    : super(repaint: turn);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final outer = RRect.fromRectAndRadius(rect, const Radius.circular(radius));
    final inner = outer.deflate(GlassQrFrame.thickness);
    final light = Color.lerp(color, AppTheme.white, 0.55)!;

    canvas.drawRRect(inner, Paint()..color = AppTheme.white);
    canvas.drawDRRect(
      outer,
      inner,
      Paint()
        ..shader = SweepGradient(
          colors: [
            color, light, AppTheme.white, light, //
            color, light, AppTheme.white, light, color,
          ],
          transform: GradientRotation(turn.value * 2 * math.pi),
        ).createShader(rect),
    );

    // Thin lines along both edges read as light on glass.
    final highlight = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = AppTheme.white.withValues(alpha: 0.55);
    canvas.drawRRect(outer.deflate(1.6), highlight);
    // Keeps the edge visible where the gradient is white.
    canvas.drawRRect(
      outer.deflate(0.4),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = color.withValues(alpha: 0.25),
    );
  }

  @override
  bool shouldRepaint(_GlassRingPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.turn != turn;
}
