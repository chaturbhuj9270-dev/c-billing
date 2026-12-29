import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../common_widgets/glass_bottom_sheet.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/services/language_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/desktop_canvas.dart';
import '../dashboard/presentation/pages/flyout_menu.dart';
import 'tour_finder.dart';
import 'tour_guide.dart';
import 'tour_models.dart';
import 'tour_press.dart';
import 'tour_scene.dart';
import 'tour_words.dart';

enum TourEnd { finished, next, stopped }

/// Runs one tour above the real pages. The page below cannot be pressed while
/// it runs, so a tour never saves or changes anything.
class TourPlayer extends StatefulWidget {
  final TourModule tour;

  /// Set when only this open page, drawer or popup is explained.
  final TourPart? part;

  /// The open page of the module.
  final BuildContext? Function() page;
  final NavigatorState navigator;
  final Future<void> Function() openMenu;
  final TourModule? next;
  final ValueChanged<TourEnd> onEnd;

  const TourPlayer({
    super.key,
    required this.tour,
    this.part,
    required this.page,
    required this.navigator,
    required this.openMenu,
    required this.next,
    required this.onEnd,
  });

  @override
  State<TourPlayer> createState() => _TourPlayerState();
}

class _TourPlayerState extends State<TourPlayer> with TickerProviderStateMixin {
  late final AnimationController _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
    value: 1,
  );
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..addStatusListener(_onPulse);
  late final AnimationController _party = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  final FocusNode _focus = FocusNode(debugLabel: 'App tour');
  final _CardSpot _cardSpot = _CardSpot();

  late final List<TourPlay> _plays = [
    for (final step in widget.tour.stepsFor(
      desktop: DesktopCanvas.isDesktopPlatform,
    ))
      TourPlay(step),
  ];
  late final int _authored = _plays.length;

  /// Language stays the same while a tour runs.
  late final TourGuide _guide = TourGuide(_language);

  /// Framed so far on each page, so that nothing is explained twice.
  final Map<String, List<Element>> _shown = {};

  /// Page below the drawer that the tour opened.
  Route<dynamic>? _below;
  bool _busy = false;
  int _index = 0;

  /// The card is hidden while a page opens or scrolls.
  bool _ready = false;
  int _run = 0;
  Element? _target;
  Rect? _from;
  Rect? _to;
  bool _animate = true;
  bool _started = false;
  bool _ended = false;

  TourPlace _open = TourPlace.module;
  GlobalKey? _openKey;
  bool _closingPage = false;

  TourPlay get _play => _plays[_index];

  /// Nothing follows, not even a drawer or the rest of the page.
  bool get _last => _index == _plays.length - 1 && !_opensNow && !_restNow;

  /// Card of the module tour that the current one belongs to.
  TourPlay get _owner {
    for (var i = _index; i >= 0; i--) {
      if (_plays[i].part == null) return _plays[i];
    }
    return _play;
  }

  bool get _opensNow =>
      _play.part == null &&
      !_play.opened &&
      _play.step.opensWhen(desktop: DesktopCanvas.isDesktopPlatform);

  /// True after the last card of a page whose other buttons are still unseen.
  bool get _restNow {
    final owner = _owner;
    if (owner.restShown || widget.tour.module == null) return false;
    if (_play.part != null && !_play.part!.opened) return false;
    final place = owner.step.place;
    if (place == TourPlace.menu) return false;
    final last = _plays.lastWhere(
      (p) =>
          p.part == null &&
          p.step.place.id == place.id &&
          p.step.spots.isNotEmpty,
      orElse: () => owner,
    );
    return identical(last, owner) && owner.step.spots.isNotEmpty;
  }

  String get _language => LanguageService.instance.currentLanguage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _animate = !MediaQuery.disableAnimationsOf(context);
    MediaQuery.sizeOf(context);
    if (!_started) {
      _started = true;
      if (_animate) _pulse.repeat(reverse: true);
      WidgetsBinding.instance.addPostFrameCallback((_) => _begin());
    } else {
      // The window was resized or the phone was turned.
      WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    }
  }

  @override
  void dispose() {
    _run++;
    _move.dispose();
    _pulse.dispose();
    _party.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onPulse(AnimationStatus status) {
    // Cards of a page may move when its data arrives.
    if (status == AnimationStatus.dismissed) _measure();
  }

  Future<void> _begin() async {
    final part = widget.part;
    if (part != null) {
      _plays.addAll(
        await _guide.read(part, MediaQuery.sizeOf(context), popup: true),
      );
      if (!mounted || _ended) return;
      if (_plays.isEmpty) return _end(TourEnd.stopped);
    }
    await _show(0);
  }

  Element? _root(TourPlace place) {
    if (place == TourPlace.menu) {
      return TourFinder.findType(
        widget.navigator.context as Element,
        FlyoutMenu,
      );
    }
    final context = place.page != null
        ? _openKey?.currentContext
        : widget.page();
    return context != null && context.mounted ? context as Element : null;
  }

  Future<void> _show(int index) async {
    if (_ended) return;
    final run = ++_run;
    final play = _plays[index];
    final step = play.step;
    setState(() => _ready = false);
    await _goTo(step.place);
    if (!mounted || run != _run || _ended) return;
    Element? found;
    final part = play.part;
    final root = part != null ? part.root() : _root(step.place);
    final spot = play.spot;
    if (root != null && spot != null) {
      try {
        found = await spot.locate(
          root,
          MediaQuery.sizeOf(context),
          animate: _animate,
        );
      } catch (e) {
        debugPrint('[AppTour] item not found: $e');
      }
    } else if (root != null && step.spots.isNotEmpty) {
      try {
        found = await TourFinder(AppLocalizations.of(_language)).locate(
          root,
          step.spots,
          MediaQuery.sizeOf(context),
          animate: _animate,
          wholeSection: step.place != TourPlace.module,
        );
      } catch (e) {
        // Without a frame the card still explains the step.
        debugPrint('[AppTour] spot not found: $e');
      }
    }
    if (!mounted || run != _run || _ended) return;
    if (found != null) {
      await _standStill(found);
      if (!mounted || run != _run || _ended) return;
    }
    if (found != null && part == null) {
      (_shown[step.place.id] ??= []).add(found);
    }
    final now = _hole;
    final area = found == null
        ? null
        : TourFinder.areaOf(found, MediaQuery.sizeOf(context));
    setState(() {
      _index = index;
      _target = found;
      _from = now;
      _to = area?.inflate(6);
      _ready = true;
    });
    _cardSpot.leave();
    if (_animate) {
      _move.forward(from: 0);
      if (_last && widget.part == null) _party.forward(from: 0);
    } else {
      _move.value = 1;
    }
    _focus.requestFocus();
  }

  /// Waits while the page still slides in.
  Future<void> _standStill(Element target) async {
    final screen = MediaQuery.sizeOf(context);
    var last = TourFinder.areaOf(target, screen);
    for (var i = 0; i < 8; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      final area = TourFinder.areaOf(target, screen);
      if (area == last) return;
      last = area;
    }
  }

  /// Follows the framed widget when the page or the window changes.
  void _measure() {
    final target = _target;
    if (!mounted || !_ready || _ended || _move.isAnimating) return;
    if (target == null) return;
    final area = TourFinder.areaOf(target, MediaQuery.sizeOf(context));
    if (area == null) {
      // The page was drawn again or the widget left the screen.
      _show(_index);
      return;
    }
    final next = area.inflate(6);
    if (next == _to) return;
    _cardSpot.leave();
    setState(() {
      _from = _hole;
      _to = next;
    });
    _animate ? _move.forward(from: 0) : _move.value = 1;
  }

  Rect? get _hole {
    final from = _from, to = _to;
    final t = Curves.easeInOutCubic.transform(_move.value);
    if (from == null && to == null) return null;
    if (to == null) {
      return t >= 1 ? null : Rect.lerp(from, _dot(from!), t);
    }
    return Rect.lerp(from ?? to.inflate(70), to, t);
  }

  static Rect _dot(Rect r) =>
      Rect.fromCenter(center: r.center, width: 0, height: 0);

  Future<void> _goTo(TourPlace place) async {
    if (place.id == _open.id) return;
    await _leavePage();
    if (!mounted || _ended || place == TourPlace.module) return;
    _open = place;
    final page = place.page;
    final Future<Object?> shown;
    if (page != null) {
      final key = _openKey = GlobalKey();
      shown = showAppPage<Object?>(
        widget.navigator.context,
        KeyedSubtree(key: key, child: page()),
      );
    } else {
      shown = widget.openMenu();
    }
    unawaited(
      shown.whenComplete(() {
        // Closed with the Back button of the phone or Escape: stop the tour.
        if (!_closingPage && _open.id == place.id) {
          _open = TourPlace.module;
          _end(TourEnd.stopped);
        }
      }),
    );
    await Future<void>.delayed(
      Duration(milliseconds: page != null ? 460 : 900),
    );
  }

  Future<void> _leavePage() async {
    if (_open == TourPlace.module) return;
    _closingPage = true;
    _open = TourPlace.module;
    widget.navigator.pop();
    await Future<void>.delayed(const Duration(milliseconds: 360));
    _closingPage = false;
  }

  /// Presses the framed button and reads the drawer that opens.
  Future<List<TourPlay>> _openDrawer(TourPlay owner) async {
    owner.opened = true;
    final target = _target;
    final press = target == null || !target.mounted
        ? null
        : TourPress.of(target);
    if (press == null) return const [];
    final navigator = widget.navigator;
    final below = TourPress.top(navigator);
    try {
      press();
    } catch (e) {
      debugPrint('[AppTour] drawer did not open: $e');
      return const [];
    }
    Route<dynamic>? route;
    for (var i = 0; i < 25 && route == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      if (!mounted || _ended) return const [];
      final top = TourPress.top(navigator);
      if (top != below) route = top;
    }
    if (route is! ModalRoute) return const [];
    _below = below;
    unawaited(
      route.popped.whenComplete(() {
        // Closed by the person, not by the tour.
        if (_below != null && _below == below) {
          _below = null;
          _end(TourEnd.stopped);
        }
      }),
    );
    // It slides in and draws its first content.
    await Future<void>.delayed(const Duration(milliseconds: 460));
    if (!mounted || _ended) return const [];
    final opened = route;
    final plays = await _guide.read(
      TourPart(
        name: owner.step.title,
        root: () => opened.subtreeContext as Element?,
        opened: true,
      ),
      MediaQuery.sizeOf(context),
      place: owner.step.place,
      popup: true,
    );
    if (plays.isEmpty) await _closeDrawer();
    return plays;
  }

  Future<void> _closeDrawer({bool wait = true}) async {
    final below = _below;
    if (below == null) return;
    _below = null;
    widget.navigator.popUntil((r) => r == below || r.isFirst);
    if (wait) await Future<void>.delayed(const Duration(milliseconds: 340));
  }

  /// Buttons and boxes that the written cards did not mention.
  Future<List<TourPlay>> _readRest(TourPlay owner) async {
    owner.restShown = true;
    final place = owner.step.place;
    return _guide.read(
      TourPart(name: TourWords.moreTitle, root: () => _root(place)),
      MediaQuery.sizeOf(context),
      place: place,
      shown: _shown[place.id] ?? const [],
      intro: TourStep(
        Icons.add_circle_rounded,
        TourWords.moreTitle,
        TourWords.more,
        place: place,
      ),
    );
  }

  /// Goes on after the current card, or after its whole part.
  Future<void> _forward({bool skipPart = false}) async {
    if (!_ready || _busy || _ended) return;
    _busy = true;
    try {
      final part = _play.part;
      final inside =
          part != null &&
          _index + 1 < _plays.length &&
          _plays[_index + 1].part == part;
      if (inside && !skipPart) return await _show(_index + 1);
      final owner = _owner;
      setState(() => _ready = false);
      if (_opensNow) {
        final plays = await _openDrawer(owner);
        if (!mounted || _ended) return;
        if (plays.isNotEmpty) {
          _plays.insertAll(_index + 1, plays);
          return await _show(_index + 1);
        }
      }
      if (part != null && part.opened) {
        await _closeDrawer();
        if (!mounted || _ended) return;
        _plays.removeWhere((p) => p.part == part);
        _index = _plays.indexOf(owner);
      } else if (part != null) {
        _index = _plays.lastIndexWhere((p) => p.part == part);
      }
      if (_restNow) {
        final plays = await _readRest(owner);
        if (!mounted || _ended) return;
        if (plays.isNotEmpty) {
          _plays.insertAll(_index + 1, plays);
          return await _show(_index + 1);
        }
      }
      if (_index + 1 >= _plays.length) return await _end(TourEnd.finished);
      await _show(_index + 1);
    } finally {
      _busy = false;
    }
  }

  Future<void> _backward() async {
    if (!_ready || _busy || _ended || _index == 0) return;
    _busy = true;
    try {
      final part = _play.part;
      if (part != null && part.opened && _plays[_index - 1].part != part) {
        final owner = _owner;
        setState(() => _ready = false);
        await _closeDrawer();
        if (!mounted || _ended) return;
        _plays.removeWhere((p) => p.part == part);
        owner.opened = false;
        return await _show(_plays.indexOf(owner));
      }
      await _show(_index - 1);
    } finally {
      _busy = false;
    }
  }

  Future<void> _end(TourEnd end) async {
    if (_ended) return;
    _ended = true;
    _run++;
    await _closeDrawer(wait: false);
    if (_open != TourPlace.module) {
      _closingPage = true;
      _open = TourPlace.module;
      widget.navigator.pop();
    }
    widget.onEnd(end);
  }

  void _next() => _last && _ready ? _end(TourEnd.finished) : _forward();

  void _back() => _backward();

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.handled;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.escape:
        _end(TourEnd.stopped);
      case LogicalKeyboardKey.arrowRight:
      case LogicalKeyboardKey.enter:
      case LogicalKeyboardKey.space:
        _next();
      case LogicalKeyboardKey.arrowLeft:
        _back();
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Material(
        type: MaterialType.transparency,
        child: AnimatedBuilder(
          animation: _move,
          builder: (context, card) {
            final hole = _hole;
            return Stack(
              fit: StackFit.expand,
              children: [
                // Takes every press and scroll, so the page below stays as it is.
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _next,
                  onVerticalDragStart: (_) {},
                  onHorizontalDragStart: (_) {},
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    child: CustomPaint(
                      painter: _SpotPainter(
                        hole: hole,
                        pulse: _pulse,
                        glow: AppColors.brand(context).container,
                      ),
                    ),
                  ),
                ),
                // A whole drawer has no single place to press.
                if (hole != null &&
                    _ready &&
                    _to != null &&
                    _play.spot?.id != 'window')
                  _Pointer(area: hole, pulse: _pulse),
                CustomSingleChildLayout(
                  delegate: _CardLayout(
                    target: _to,
                    padding: padding,
                    spot: _cardSpot,
                    progress: Curves.easeInOutCubic.transform(_move.value),
                  ),
                  child: card,
                ),
                IgnorePointer(child: TourConfetti(animation: _party)),
              ],
            );
          },
          child: IgnorePointer(
            ignoring: !_ready,
            child: AnimatedOpacity(
              opacity: _ready ? 1 : 0,
              duration: Duration(milliseconds: _animate ? 180 : 0),
              child: _plays.isEmpty
                  ? const SizedBox.shrink()
                  : _TourCard(
                      key: const ValueKey('app-tour-card'),
                      heading: (_play.part?.name ?? widget.tour.name).of(
                        _language,
                      ),
                      step: _play.step,
                      index: _play.part == null
                          ? _plays
                                .take(_index)
                                .where((p) => p.part == null)
                                .length
                          : _play.number - 1,
                      count: _play.part?.count ?? _authored,
                      last: _last,
                      onSkipPart: _play.part == null || widget.part != null
                          ? null
                          : () => _forward(skipPart: true),
                      language: _language,
                      animate: _animate,
                      next: widget.next,
                      onNext: _next,
                      onBack: _index == 0 ? null : _back,
                      onStop: () => _end(TourEnd.stopped),
                      onNextTour: () => _end(TourEnd.next),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Remembers where the card is, so it glides to its next place.
class _CardSpot {
  Offset? now;
  Offset? from;

  void leave() => from = now;
}

class _CardLayout extends SingleChildLayoutDelegate {
  final Rect? target;
  final EdgeInsets padding;
  final _CardSpot spot;
  final double progress;

  const _CardLayout({
    required this.target,
    required this.padding,
    required this.spot,
    required this.progress,
  });

  static const double _gap = 18;
  static const double _edge = 14;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final size = constraints.biggest;
    var height = size.height - padding.vertical - 2 * _edge;
    final t = target;
    if (t != null && size.width < 700) {
      // The framed button stays visible next to the card on a phone.
      final room = math.max(
        t.top - padding.top,
        size.height - padding.bottom - t.bottom,
      );
      height = math.min(height, math.max(room - _gap - _edge, 230));
    }
    return BoxConstraints(
      maxWidth: math.min(size.width - 2 * _edge, 384),
      maxHeight: math.max(height, 160),
    );
  }

  Offset _place(Size size, Size card) {
    final t = target;
    final left = _edge;
    final right = size.width - card.width - _edge;
    final top = padding.top + _edge;
    final bottom = size.height - padding.bottom - card.height - _edge;
    double x(double v) => v.clamp(left, math.max(left, right)).toDouble();
    double y(double v) => v.clamp(top, math.max(top, bottom)).toDouble();
    if (t == null) {
      return Offset(
        x((size.width - card.width) / 2),
        y((size.height - card.height) / 2),
      );
    }
    final centerX = x(t.center.dx - card.width / 2);
    final centerY = y(t.center.dy - card.height / 2);
    // Room for the pointing finger below a target.
    if (t.bottom + _gap + 14 <= bottom) {
      return Offset(centerX, t.bottom + _gap + 14);
    }
    if (t.top - _gap - card.height >= top) {
      return Offset(centerX, t.top - _gap - card.height);
    }
    if (t.right + _gap <= right) return Offset(t.right + _gap, centerY);
    if (t.left - _gap - card.width >= left) {
      return Offset(t.left - _gap - card.width, centerY);
    }
    // No free side: the end of the screen that hides less of the target.
    return t.center.dy > size.height / 2
        ? Offset(centerX, top)
        : Offset(centerX, math.max(top, bottom));
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final goal = _place(size, childSize);
    return spot.now = Offset.lerp(spot.from ?? goal, goal, progress)!;
  }

  @override
  bool shouldRelayout(_CardLayout old) =>
      old.target != target ||
      old.progress != progress ||
      old.padding != padding;
}

/// Dark page with a clear, glowing frame.
class _SpotPainter extends CustomPainter {
  final Rect? hole;
  final Animation<double> pulse;
  final Color glow;

  _SpotPainter({required this.hole, required this.pulse, required this.glow})
    : super(repaint: pulse);

  @override
  void paint(Canvas canvas, Size size) {
    final dim = Paint()..color = AppTheme.black.withValues(alpha: 0.68);
    final hole = this.hole;
    if (hole == null || hole.width < 1) {
      canvas.drawRect(Offset.zero & size, dim);
      return;
    }
    final round = Radius.circular(
      math.min(16, math.min(hole.width, hole.height) / 2),
    );
    final frame = RRect.fromRectAndRadius(hole, round);
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRRect(frame),
      dim,
    );
    final t = Curves.easeInOut.transform(pulse.value);
    Paint ring(double width, double alpha) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = glow.withValues(alpha: alpha);
    canvas
      ..drawRRect(frame.inflate(3 + 9 * t), ring(5, 0.32 * (1 - t)))
      ..drawRRect(frame.inflate(2 + 4 * t), ring(4, 0.34))
      ..drawRRect(frame, ring(2.4, 1));
  }

  @override
  bool shouldRepaint(_SpotPainter old) => old.hole != hole || old.glow != glow;
}

/// Finger that taps the framed widget.
class _Pointer extends StatelessWidget {
  final Rect area;
  final Animation<double> pulse;

  const _Pointer({required this.area, required this.pulse});

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final x = (area.center.dx + math.min(area.width * 0.2, 60))
        .clamp(4.0, screen.width - 44)
        .toDouble();
    final y = (area.bottom - math.min(area.height * 0.35, 18))
        .clamp(4.0, screen.height - 44)
        .toDouble();
    return Positioned(
      left: x,
      top: y,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: pulse,
          builder: (context, child) {
            final t = Curves.easeInOut.transform(pulse.value);
            return Transform.translate(
              offset: Offset(0, 9 * t),
              child: Transform.scale(scale: 0.92 + 0.12 * t, child: child),
            );
          },
          child: Icon(
            Icons.touch_app_rounded,
            size: 38,
            color: AppTheme.white,
            shadows: [
              Shadow(
                color: AppTheme.black.withValues(alpha: 0.75),
                blurRadius: 10,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TourCard extends StatelessWidget {
  final String heading;
  final TourStep step;
  final int index;
  final int count;
  final bool last;

  /// Goes on after the open drawer or the rest of a page.
  final VoidCallback? onSkipPart;
  final String language;
  final bool animate;
  final TourModule? next;
  final VoidCallback onNext;
  final VoidCallback? onBack;
  final VoidCallback onStop;
  final VoidCallback onNextTour;

  const _TourCard({
    super.key,
    required this.heading,
    required this.step,
    required this.index,
    required this.count,
    required this.last,
    required this.onSkipPart,
    required this.language,
    required this.animate,
    required this.next,
    required this.onNext,
    required this.onBack,
    required this.onStop,
    required this.onNextTour,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.actionBright(context);
    TextStyle style(double size, FontWeight weight, Color color) =>
        AppTextStyle(
          fontFamily: 'Poppins',
          fontSize: size,
          fontWeight: weight,
          color: color,
          height: 1.45,
          decoration: TextDecoration.none,
        );
    return Semantics(
      container: true,
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.card(context),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.border(context)),
          boxShadow: [
            BoxShadow(
              color: AppTheme.black.withValues(alpha: 0.35),
              blurRadius: 28,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 12, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$heading  ·  ${index + 1} / $count',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: style(12, FontWeight.w600, accent),
                      ),
                    ),
                    TextButton(
                      key: const ValueKey('app-tour-stop'),
                      onPressed: onStop,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(44, 36),
                        foregroundColor: AppColors.secondaryText(context),
                        textStyle: style(13, FontWeight.w600, accent),
                      ),
                      child: Text(TourWords.skip.of(language)),
                    ),
                  ],
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(right: 6, bottom: 4),
                    child: _StepBody(
                      key: ObjectKey(step),
                      animate: animate,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: Icon(step.icon, color: accent, size: 23),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  step.title.of(language),
                                  style: style(
                                    18,
                                    FontWeight.w700,
                                    AppColors.primaryText(context),
                                  ).copyWith(height: 1.25),
                                ),
                              ),
                            ],
                          ),
                          if (step.flow.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            TourFlow(
                              nodes: step.flow,
                              language: language,
                              animate: animate,
                            ),
                          ],
                          const SizedBox(height: 10),
                          Text(
                            step.body.of(language),
                            style: style(
                              14.5,
                              FontWeight.w500,
                              AppColors.secondaryText(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: (index + 1) / count),
                    duration: Duration(milliseconds: animate ? 420 : 0),
                    curve: Curves.easeOutCubic,
                    builder: (_, value, _) => LinearProgressIndicator(
                      value: value,
                      minHeight: 5,
                      color: accent,
                      backgroundColor: accent.withValues(alpha: 0.16),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (onBack != null)
                      IconButton(
                        key: const ValueKey('app-tour-back'),
                        onPressed: onBack,
                        tooltip: TourWords.back.of(language),
                        color: AppColors.primaryText(context),
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                    if (last && next != null)
                      Expanded(
                        child: TextButton(
                          key: const ValueKey('app-tour-next-tour'),
                          onPressed: onNextTour,
                          child: Text(
                            '${TourWords.next.of(language)}: ${next!.name.of(language)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: style(13.5, FontWeight.w600, accent),
                          ),
                        ),
                      )
                    else if (onSkipPart != null)
                      Expanded(
                        child: TextButton(
                          key: const ValueKey('app-tour-skip-part'),
                          onPressed: onSkipPart,
                          child: Text(
                            TourWords.skipPart.of(language),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: style(
                              13,
                              FontWeight.w600,
                              AppColors.secondaryText(context),
                            ),
                          ),
                        ),
                      )
                    else
                      const Spacer(),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const ValueKey('app-tour-next'),
                      onPressed: onNext,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(104, 44),
                        backgroundColor: AppColors.action(context),
                        foregroundColor: AppTheme.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                        textStyle: style(15, FontWeight.w700, AppTheme.white),
                      ),
                      child: Text(
                        (last ? TourWords.done : TourWords.next).of(language),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Text of a step slides in softly.
class _StepBody extends StatelessWidget {
  final Widget child;
  final bool animate;

  const _StepBody({super.key, required this.child, required this.animate});

  @override
  Widget build(BuildContext context) => !animate
      ? child
      : TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic,
          builder: (_, t, child) => Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(22 * (1 - t), 0),
              child: child,
            ),
          ),
          child: child,
        );
}
