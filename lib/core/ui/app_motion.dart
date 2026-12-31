import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import 'pane_visibility.dart';

/// The movement of pages, sheets, drawers and popups, in one place.
///
/// Motion only: nothing here waits for an animation before it does its work,
/// and "Remove animations" of the phone or computer is respected (Flutter
/// shortens route animations itself; the widgets below check it).
abstract final class AppMotion {
  static const Duration page = Duration(milliseconds: 320);
  static const Duration pageBack = Duration(milliseconds: 260);
  static const Duration sheet = Duration(milliseconds: 340);
  static const Duration sheetBack = Duration(milliseconds: 240);
  static const Duration popup = Duration(milliseconds: 240);
  static const Duration pane = Duration(milliseconds: 240);
  static const Duration paper = Duration(milliseconds: 750);

  /// Quick start, soft landing. Played backwards it leaves without a delay.
  static const Curve enter = Curves.easeOutCubic;

  static const AnimationStyle sheetStyle = AnimationStyle(
    duration: sheet,
    reverseDuration: sheetBack,
  );

  static bool still(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  static Animation<double> _curved(Animation<double> animation, Curve curve) =>
      animation.drive(CurveTween(curve: curve));

  /// [showGeneralDialog] transition of a popup in the middle of the screen.
  static Widget popupTransition(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => FadeTransition(
    opacity: _curved(animation, const Interval(0, 0.7, curve: Curves.easeOut)),
    child: _grow(animation, child),
  );

  static Widget _grow(Animation<double> animation, Widget child) =>
      ScaleTransition(
        scale: _curved(animation, enter).drive(Tween(begin: 0.92, end: 1)),
        child: child,
      );

  /// [showGeneralDialog] transition of a panel docked to the right edge.
  static Widget sideDrawerTransition(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => FadeTransition(
    opacity: _curved(animation, const Interval(0, 0.5)),
    child: SlideTransition(
      position: _curved(
        animation,
        enter,
      ).drive(Tween(begin: const Offset(0.3, 0), end: Offset.zero)),
      child: child,
    ),
  );
}

/// [showDialog] whose popup also grows a little while it fades in.
Future<T?> showAppDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  Color? barrierColor,
  bool useRootNavigator = true,
}) => showDialog<T>(
  context: context,
  barrierDismissible: barrierDismissible,
  barrierColor: barrierColor,
  useRootNavigator: useRootNavigator,
  animationStyle: const AnimationStyle(duration: AppMotion.popup),
  builder: (_) => _GrowWithRoute(child: Builder(builder: builder)),
);

class _GrowWithRoute extends StatelessWidget {
  const _GrowWithRoute({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => AppMotion._grow(
    ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation,
    child,
  );
}

/// Pages come in from the right while the page below moves a little to the
/// left; going back plays the same the other way round. Wide windows only
/// lift the page, because a long slide is restless on a large screen.
class AppPageTransitionsBuilder extends PageTransitionsBuilder {
  const AppPageTransitionsBuilder();

  static const theme = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: AppPageTransitionsBuilder(),
      TargetPlatform.fuchsia: AppPageTransitionsBuilder(),
      TargetPlatform.linux: AppPageTransitionsBuilder(),
      TargetPlatform.macOS: AppPageTransitionsBuilder(),
      TargetPlatform.windows: AppPageTransitionsBuilder(),
      // Keeps the swipe from the left edge that goes back.
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    },
  );

  @override
  Duration get transitionDuration => AppMotion.page;

  @override
  Duration get reverseTransitionDuration => AppMotion.pageBack;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final from = wide ? const Offset(0, 0.03) : const Offset(0.3, 0);
    final under = wide ? Offset.zero : const Offset(-0.08, 0);
    return SlideTransition(
      position: AppMotion._curved(
        secondaryAnimation,
        AppMotion.enter,
      ).drive(Tween(begin: Offset.zero, end: under)),
      child: FadeTransition(
        opacity: AppMotion._curved(animation, const Interval(0, 0.6)),
        child: SlideTransition(
          position: AppMotion._curved(
            animation,
            AppMotion.enter,
          ).drive(Tween(begin: from, end: Offset.zero)),
          child: child,
        ),
      ),
    );
  }
}

/// Lets a section of the main screen glide in when it becomes the open one.
///
/// The section itself stays in the tree, so what was typed or scrolled in it
/// is kept. The first section after sign-in is there at once.
class PaneEntrance extends StatefulWidget {
  const PaneEntrance({
    super.key,
    required this.active,
    required this.from,
    required this.child,
  });

  final bool active;

  /// Where it starts, as a part of its own size.
  final Offset from;
  final Widget child;

  @override
  State<PaneEntrance> createState() => _PaneEntranceState();
}

class _PaneEntranceState extends State<PaneEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.pane,
    value: 1,
  );
  Offset _from = Offset.zero;

  @override
  void didUpdateWidget(PaneEntrance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active == widget.active) return;
    if (widget.active && !AppMotion.still(context)) {
      _from = widget.from;
      _controller.forward(from: 0);
    } else {
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _controller,
    child: SlideTransition(
      position: AppMotion._curved(
        _controller,
        AppMotion.enter,
      ).drive(Tween(begin: _from, end: Offset.zero)),
      child: RepaintBoundary(
        child: PaneVisibility(visible: widget.active, child: widget.child),
      ),
    ),
  );
}

/// Feeds [child] once out of a printer slot at the top, like a receipt.
/// Buttons around it work from the first moment.
class PaperFeed extends StatefulWidget {
  const PaperFeed({super.key, required this.child});

  final Widget child;

  @override
  State<PaperFeed> createState() => _PaperFeedState();
}

class _PaperFeedState extends State<PaperFeed>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.paper,
  );
  late final Animation<Offset> _paper = _controller
      .drive(CurveTween(curve: const _FeedCurve()))
      .drive(Tween(begin: const Offset(0, -1), end: Offset.zero));
  late final Animation<double> _slot = _controller
      .drive(CurveTween(curve: const Interval(0.8, 1)))
      .drive(Tween(begin: 1, end: 0));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (AppMotion.still(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      ClipRect(
        child: SlideTransition(position: _paper, child: widget.child),
      ),
      Align(
        alignment: Alignment.topCenter,
        child: IgnorePointer(
          child: FadeTransition(
            opacity: _slot,
            child: Container(
              height: 8,
              margin: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.onSurface,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(8),
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

/// Paper moves line by line: a small pull, a very short stop, the next pull.
class _FeedCurve extends Curve {
  const _FeedCurve();

  static const int _pulls = 5;

  @override
  double transformInternal(double t) {
    final at = t * _pulls;
    final pull = at.floor();
    return (pull + Curves.easeInOut.transform(at - pull)) / _pulls;
  }
}

/// A printer whose sheet keeps coming out while [printing]. It finishes the
/// sheet that is on its way, so even a quick print is seen.
class PrintingIcon extends StatefulWidget {
  const PrintingIcon({
    super.key,
    required this.printing,
    this.size = 22,
    this.color,
  });

  final bool printing;
  final double size;
  final Color? color;

  @override
  State<PrintingIcon> createState() => _PrintingIconState();
}

class _PrintingIconState extends State<PrintingIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..addStatusListener(_next);

  void _next(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    if (widget.printing) {
      _controller.forward(from: 0);
    } else {
      _controller.value = 0;
    }
  }

  void _start() {
    if (widget.printing &&
        !_controller.isAnimating &&
        !AppMotion.still(context)) {
      _controller.forward(from: 0);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _start();
  }

  @override
  void didUpdateWidget(PrintingIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    _start();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? IconTheme.of(context).color!;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        if (_controller.value == 0) {
          return Icon(Icons.print_rounded, size: widget.size, color: color);
        }
        return CustomPaint(
          size: Size.square(widget.size),
          painter: _PrinterPainter(_controller.value, color),
        );
      },
    );
  }
}

class _PrinterPainter extends CustomPainter {
  const _PrinterPainter(this.progress, this.color);

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 24;
    final fill = Paint()..color = color;
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 * u;
    // Paper tray and printer body, in the shape of Icons.print_rounded.
    canvas.drawRect(Rect.fromLTWH(7 * u, 3 * u, 10 * u, 3.4 * u), fill);
    canvas.drawRRect(
      RRect.fromLTRBR(2 * u, 7.6 * u, 22 * u, 14.5 * u, Radius.circular(2 * u)),
      fill,
    );
    // The sheet grows out of the slot and drops away at the end.
    final out = Curves.easeOut.transform((progress / 0.75).clamp(0.0, 1.0));
    final gone = ((progress - 0.75) / 0.25).clamp(0.0, 1.0);
    final top = 15.8 * u + gone * 2 * u;
    final sheet = Paint()
      ..color = color.withValues(alpha: color.a * (1 - gone))
      ..style = PaintingStyle.stroke
      ..strokeWidth = line.strokeWidth;
    canvas.drawRect(
      Rect.fromLTRB(7 * u, top, 17 * u, top + 6 * u * out),
      sheet,
    );
  }

  @override
  bool shouldRepaint(_PrinterPainter old) =>
      old.progress != progress || old.color != color;
}
