import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/services/language_service.dart';
import '../../core/theme/app_theme.dart';
import 'app_tour.dart';
import 'tour_finder.dart';
import 'tour_reader.dart';
import 'tour_words.dart';

/// Puts a small "?" beside every popup, drawer and page that has no "?" of its
/// own, also beside ones that are added to the app later. It only watches
/// which route is on top; the routes themselves need no change.
class TourBadgeObserver extends NavigatorObserver {
  TourBadgeObserver() {
    AppTour.instance.addListener(_restart);
  }

  static const double size = 36;
  static const int _mostLooks = 60;

  final ValueNotifier<Offset?> _spot = ValueNotifier(null);
  final List<Route<dynamic>> _routes = [];
  OverlayEntry? _entry;
  ModalRoute<dynamic>? _route;

  /// The window that the badge follows.
  Element? _window;
  Offset Function(Rect window)? _place;
  int _run = 0;
  int _looks = 0;
  Duration? _lastLook;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.add(route);
    _restart();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    _restart();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    _restart();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final at = oldRoute == null ? -1 : _routes.indexOf(oldRoute);
    if (at >= 0) _routes.removeAt(at);
    if (newRoute != null) {
      _routes.insert(at >= 0 ? at : _routes.length, newRoute);
    }
    _restart();
  }

  /// Menus of a single field explain themselves.
  static bool _fits(Route<dynamic>? route) =>
      route is PageRoute ||
      route is RawDialogRoute ||
      route is ModalBottomSheetRoute;

  void _restart() {
    _run++;
    _window = null;
    _place = null;
    _looks = 0;
    _lastLook = null;
    _spot.value = null;
    final top = _routes.isEmpty ? null : _routes.last;
    _route = top is ModalRoute && _fits(top) ? top : null;
    if (_route == null || AppTour.instance.isRunning) return;
    // The main screen has a "?" for each section.
    if (_route!.isFirst && AppTour.instance.hasHost) return;
    final run = _run;
    SchedulerBinding.instance.addPostFrameCallback((_) => _follow(run));
  }

  /// Runs after frames that are drawn anyway; it never asks for new ones.
  void _follow(int run) {
    if (run != _run) return;
    final route = _route!;
    final navigator = route.navigator;
    if (navigator == null || !navigator.mounted) return;
    if (route.animation?.isCompleted ?? true) {
      final window = _window;
      if (window == null || !window.mounted) {
        _window = null;
        if (!_look(route, navigator)) return;
      } else {
        final area = _areaOf(window);
        if (area != null) _move(_place!(area));
      }
    }
    SchedulerBinding.instance.addPostFrameCallback((_) => _follow(run));
  }

  /// False when this route needs no badge.
  bool _look(ModalRoute<dynamic> route, NavigatorState navigator) {
    final now = SchedulerBinding.instance.currentFrameTimeStamp;
    final last = _lastLook;
    if (last != null && now - last < const Duration(milliseconds: 250)) {
      return true;
    }
    _lastLook = now;
    final root = route.subtreeContext as Element?;
    if (root == null) return ++_looks < _mostLooks;
    if (_find(root, (e) => e.widget.key == const ValueKey('app-tour-help')) !=
        null) {
      return false;
    }
    if (route.isFirst && AppTour.instance.hasHost) return false;
    final media = MediaQuery.of(navigator.context);
    final items = TourReader.read(root, media.size).items;
    // A page that is still loading, or only shows progress.
    if (items.isEmpty) {
      _spot.value = null;
      return ++_looks < _mostLooks;
    }
    final window = route is PageRoute
        ? root
        : TourFinder.windowIn(root, media.size) ?? root;
    final area = _areaOf(window);
    if (area == null) return ++_looks < _mostLooks;
    final buttons = [
      for (final item in items)
        if (item.kind != TourKind.row) ?_areaOf(item.element),
    ];
    _window = window;
    _place = _placeFor(area, buttons, media);
    _move(_place!(area));
    return true;
  }

  /// First free place, so the badge never lies on another button.
  static Offset Function(Rect) _placeFor(
    Rect area,
    List<Rect> buttons,
    MediaQueryData media,
  ) {
    const half = size / 2;
    final safe = media.padding.deflateRect(Offset.zero & media.size);
    final whole =
        area.width > media.size.width - 40 &&
        area.height > media.size.height - 120;
    final places = <Offset Function(Rect)>[
      if (!whole) ...[
        (r) => r.topRight + const Offset(-half - 10, -half - 6),
        (r) => r.topLeft + const Offset(-half - 6, half + 12),
        (r) => r.bottomRight + const Offset(-half - 10, half + 6),
        (r) => r.topRight + const Offset(half + 6, half + 12),
      ],
      (r) => Offset(r.right - half - 10, safe.top + half + 8),
      (r) => Offset(r.center.dx, safe.top + half + 8),
      (r) => Offset(r.left + half + 10, safe.top + half + 8),
      for (final part in [0.3, 0.45, 0.6, 0.75])
        (r) => Offset(r.right - half - 6, r.top + r.height * part),
      (r) => Offset(r.left + half + 10, safe.bottom - half - 8),
    ];
    for (final place in places) {
      final spot = Rect.fromCenter(
        center: place(area),
        width: size,
        height: size,
      );
      if (safe.expandToInclude(spot) != safe) continue;
      if (buttons.any((b) => b.overlaps(spot))) continue;
      return place;
    }
    return places.last;
  }

  void _move(Offset spot) {
    final old = _spot.value;
    if (old != null && (old - spot).distance < 0.5) return;
    final overlay = navigator?.overlay;
    if (overlay == null) return;
    // Always above the window that was opened last.
    if (old == null || _entry == null) {
      _remove();
      overlay.insert(_entry = OverlayEntry(builder: _build));
    }
    _spot.value = spot;
  }

  void _remove() {
    _entry?.remove();
    _entry = null;
  }

  Widget _build(BuildContext context) => ValueListenableBuilder<Offset?>(
    valueListenable: _spot,
    builder: (context, spot, _) => spot == null
        ? const SizedBox.shrink()
        : Stack(
            children: [
              Positioned(
                left: spot.dx - size / 2,
                top: spot.dy - size / 2,
                width: size,
                height: size,
                child: _TourBadge(
                  onTap: () {
                    final route = _route;
                    if (route != null) AppTour.instance.startRoute(route);
                  },
                ),
              ),
            ],
          ),
  );

  static Element? _find(Element root, bool Function(Element) test) {
    Element? found;
    void visit(Element e) {
      if (found != null) return;
      final w = e.widget;
      if (w is Offstage && w.offstage) return;
      if (test(e)) {
        found = e;
      } else {
        e.visitChildElements(visit);
      }
    }

    root.visitChildElements(visit);
    return found;
  }

  static Rect? _areaOf(Element e) {
    final box = e.mounted ? e.renderObject : null;
    return box is RenderBox && box.attached && box.hasSize && !box.size.isEmpty
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
  }

  void dispose() {
    _run++;
    AppTour.instance.removeListener(_restart);
    _remove();
  }
}

class _TourBadge extends StatelessWidget {
  final VoidCallback onTap;

  const _TourBadge({required this.onTap});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0.4, end: 1),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 260),
    curve: Curves.easeOutBack,
    builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
    child: Semantics(
      button: true,
      label: TourWords.what.of(LanguageService.instance.currentLanguage),
      child: Material(
        key: const ValueKey('app-tour-badge'),
        color: AppColors.action(context),
        elevation: 6,
        shape: CircleBorder(
          side: BorderSide(
            color: AppTheme.white.withValues(alpha: 0.85),
            width: 1.6,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: const Center(
            child: Icon(
              Icons.question_mark_rounded,
              size: 19,
              color: AppTheme.white,
            ),
          ),
        ),
      ),
    ),
  );
}
