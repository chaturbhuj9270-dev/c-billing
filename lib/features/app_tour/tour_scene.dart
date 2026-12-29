import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'tour_models.dart';

/// "How it works" in pictures: a light runs along the row and each picture
/// lights up when it is reached. Still when animations are off.
class TourFlow extends StatefulWidget {
  final List<TourNode> nodes;
  final String language;
  final bool animate;

  const TourFlow({
    super.key,
    required this.nodes,
    required this.language,
    required this.animate,
  });

  @override
  State<TourFlow> createState() => _TourFlowState();
}

class _TourFlowState extends State<TourFlow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _run = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 900 * widget.nodes.length + 700),
    value: 1,
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) _run.repeat();
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.actionBright(context);
    final count = widget.nodes.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 16, 8, 12),
      decoration: BoxDecoration(
        color: AppColors.accentSoft(context, 0.10),
        borderRadius: BorderRadius.circular(16),
      ),
      child: AnimatedBuilder(
        animation: _run,
        builder: (context, _) {
          // The last part of the round stands still with everything lit.
          final reached = math.min(1.0, _run.value * 1.15) * count;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, node) in widget.nodes.indexed)
                Expanded(
                  child: _node(
                    context,
                    node,
                    accent,
                    lit: (reached - i).clamp(0.0, 1.0),
                    before: i == 0 ? null : (reached - i + 0.5).clamp(0.0, 1.0),
                    after: i == count - 1
                        ? null
                        : (reached - i - 0.5).clamp(0.0, 1.0),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _node(
    BuildContext context,
    TourNode node,
    Color accent, {
    required double lit,
    required double? before,
    required double? after,
  }) {
    final pop = lit < 1 ? 1 + 0.16 * math.sin(lit * math.pi) : 1.0;
    Widget line(double? part) => Expanded(
      child: part == null
          ? const SizedBox()
          : Container(
              height: 3,
              alignment: Alignment.centerLeft,
              color: accent.withValues(alpha: 0.18),
              child: FractionallySizedBox(
                widthFactor: part,
                heightFactor: 1,
                child: ColoredBox(color: accent),
              ),
            ),
    );
    return Column(
      children: [
        Row(
          children: [
            line(before),
            Transform.scale(
              scale: pop,
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color.lerp(AppColors.card(context), accent, lit),
                  border: Border.all(color: accent, width: 1.6),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.35 * lit),
                      blurRadius: 12,
                    ),
                  ],
                ),
                child: Icon(
                  node.$1,
                  size: 21,
                  color: Color.lerp(accent, AppTheme.white, lit),
                ),
              ),
            ),
            line(after),
          ],
        ),
        const SizedBox(height: 7),
        Text(
          node.$2.of(widget.language),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyle(
            fontFamily: 'Poppins',
            fontSize: 11.5 / MediaQuery.textScalerOf(context).scale(1),
            height: 1.25,
            fontWeight: FontWeight.w600,
            color: AppColors.primaryText(context),
          ),
        ),
      ],
    );
  }
}

/// Paper bits that fall once when a tour is finished.
class TourConfetti extends StatelessWidget {
  final Animation<double> animation;

  const TourConfetti({super.key, required this.animation});

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: _ConfettiPainter(animation, [
      AppColors.actionBright(context),
      AppTheme.toneAmber,
      AppTheme.toneRose,
      AppTheme.toneBlue,
      AppTheme.toneViolet,
    ]),
  );
}

class _ConfettiPainter extends CustomPainter {
  final Animation<double> animation;
  final List<Color> colors;

  _ConfettiPainter(this.animation, this.colors) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value;
    if (t <= 0 || t >= 1) return;
    final random = math.Random(7);
    final paint = Paint();
    for (var i = 0; i < 70; i++) {
      final x = random.nextDouble() * size.width;
      final speed = 0.7 + random.nextDouble() * 0.7;
      final sway = random.nextDouble() * 26 + 8;
      final turn = random.nextDouble() * 6;
      final y = -30 + t * speed * (size.height + 60);
      paint.color = colors[i % colors.length].withValues(
        alpha: (1 - t).clamp(0.0, 0.35) / 0.35,
      );
      canvas
        ..save()
        ..translate(x + math.sin(t * 7 + turn) * sway, y)
        ..rotate(t * 9 + turn)
        ..drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-4, -6, 8, 12),
            const Radius.circular(2),
          ),
          paint,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => false;
}
