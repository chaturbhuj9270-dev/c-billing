import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../common_widgets/app_top_bar.dart';
import '../../core/access/access_control_service.dart';
import '../../core/access/app_module.dart';
import '../../core/services/language_service.dart';
import '../../core/ui/desktop_canvas.dart';
import 'tour_catalog.dart';
import 'tour_guide.dart';
import 'tour_models.dart';
import 'tour_player.dart';
import 'tour_welcome.dart';
import 'tour_words.dart';

/// What the tour needs from the main screen.
class TourHost {
  /// Whole main screen, with its menu.
  final BuildContext Function() screen;

  /// Open section next to the menu (desktop) or the tab (phone).
  final BuildContext? Function() section;

  /// Shows a section of the main screen. False when it is a page of its own.
  final bool Function(int shellIndex) select;

  /// Page of a section that is not a tab on a phone.
  final Widget? Function(int shellIndex) page;
  final Future<void> Function() openMenu;

  const TourHost({
    required this.screen,
    required this.section,
    required this.select,
    required this.page,
    required this.openMenu,
  });
}

/// Starts tours and remembers which ones were seen. It never reads or writes
/// shop data.
class AppTour extends ChangeNotifier {
  AppTour._();
  static final AppTour instance = AppTour._();

  static const String _welcomed = 'welcomed';
  static const String _guide = 'guide';

  TourHost? _host;
  OverlayEntry? _player;
  OverlayEntry? _offer;
  Timer? _offerTimer;
  Route<void>? _guard;

  /// Page that the tour itself opened on a phone.
  Route<void>? _page;
  bool _starting = false;
  final Map<String, BuildContext> _openPages = {};
  Set<String> _marks = {};
  String? _marksOf;

  bool get isRunning => _player != null || _starting;

  /// Key of the saved marks, one list for each login on this device.
  static String storeKey(String? uid) => 'app_tour_v1_${uid ?? 'device'}';

  static String? get _uid => AccessControlService.instance.authUid;

  void attach(TourHost host) => _host = host;

  void detach(TourHost host) {
    if (_host != host) return;
    _hideOffer();
    _closePlayer();
    _guard = null;
    _page = null;
    _starting = false;
    _host = null;
    _changed();
  }

  Future<void> load() async {
    final uid = _uid;
    if (_marksOf == storeKey(uid)) return;
    final prefs = await SharedPreferences.getInstance();
    _marks = {...?prefs.getStringList(storeKey(uid))};
    _marksOf = storeKey(uid);
    notifyListeners();
  }

  Future<void> _mark(String mark) async {
    await load();
    if (!_marks.add(mark)) return;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(storeKey(_uid), _marks.toList());
  }

  /// Several places may listen while the widget tree is taken down.
  void _changed() => scheduleMicrotask(notifyListeners);

  /// The main screen shows its own "?" for the open section.
  bool get hasHost => _host != null;

  @visibleForTesting
  void forgetForTest() {
    _marks = {};
    _marksOf = null;
  }

  @visibleForTesting
  BuildContext? get sectionForTest => _host?.section();

  @visibleForTesting
  void openMenuForTest() => _host?.openMenu();

  @visibleForTesting
  Future<void> openForTest(String id) async {
    final host = _host!;
    _starting = true;
    _openModule(
      host,
      Navigator.of(host.screen(), rootNavigator: true),
      TourCatalog.byId(id)!,
    );
    _starting = false;
  }

  bool isSeen(String id) => _marks.contains('seen:$id');

  /// Tours of the modules this login may open.
  List<TourModule> get tours => [
    for (final tour in TourCatalog.all)
      if (_allowed(tour)) tour,
  ];

  static bool _allowed(TourModule tour) =>
      tour.module == null ||
      AccessControlService.instance.canAccess(tour.module!);

  TourModule? _after(TourModule tour) {
    final list = tours;
    final at = list.indexWhere((t) => t.id == tour.id);
    for (var i = 1; i < list.length; i++) {
      final next = list[(at + i) % list.length];
      if (!isSeen(next.id)) return next;
    }
    return null;
  }

  /// Asked once for each login, never above a page or sheet in use.
  Future<void> welcome() async {
    await load();
    final host = _host;
    if (host == null || isRunning || _marks.contains(_welcomed)) return;
    final context = host.screen();
    if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) return;
    unawaited(_mark(_welcomed));
    final start = await showTourWelcome(context);
    if (start != true) return;
    await _mark(_guide);
    await this.start('start');
  }

  /// Offers the tour of a module on its first visit.
  Future<void> visited(int shellIndex) async {
    final tour = TourCatalog.byShellIndex(shellIndex);
    final host = _host;
    if (tour == null || host == null || isRunning) return;
    _hideOffer();
    await load();
    if (isRunning || _host != host || !_marks.contains(_guide)) return;
    if (isSeen(tour.id) || !_allowed(tour)) return;
    if (_marks.contains('offered:${tour.id}')) return;
    final context = host.screen();
    if (!context.mounted) return;
    unawaited(_mark('offered:${tour.id}'));
    _hideOffer();
    final entry = _offer = OverlayEntry(
      builder: (_) => TourOffer(
        tour: tour,
        onShow: () => start(tour.id),
        onClose: _hideOffer,
      ),
    );
    Overlay.of(context, rootOverlay: true).insert(entry);
    _offerTimer = Timer(const Duration(seconds: 9), _hideOffer);
  }

  void _hideOffer() {
    _offerTimer?.cancel();
    _offerTimer = null;
    _offer?.remove();
    _offer = null;
  }

  Future<void> start(String id) async {
    final tour = TourCatalog.byId(id);
    final host = _host;
    if (tour == null || host == null || isRunning || !_allowed(tour)) return;
    final context = host.screen();
    if (!context.mounted) return;
    _starting = true;
    _hideOffer();
    FocusManager.instance.primaryFocus?.unfocus();
    final navigator = Navigator.of(context, rootNavigator: true);
    await load();
    if (!_isCurrentPage(tour.id)) {
      _openModule(host, navigator, tour);
      // The page slides in and draws its first content.
      await Future<void>.delayed(const Duration(milliseconds: 420));
    }
    if (_host != host || !navigator.mounted) {
      _starting = false;
      return;
    }
    _play(
      tour,
      navigator,
      page: () => _pageOf(tour),
      openMenu: host.openMenu,
      next: _after(tour),
    );
  }

  /// Explains the page, drawer or popup that [context] is on.
  void startPart(BuildContext context) {
    if (isRunning || !context.mounted) return;
    final route = ModalRoute.of(context);
    if (route != null) startRoute(route);
  }

  void startRoute(ModalRoute<dynamic> route) {
    final navigator = route.navigator;
    if (isRunning || navigator == null || !navigator.mounted) return;
    _starting = true;
    _hideOffer();
    FocusManager.instance.primaryFocus?.unfocus();
    _play(
      _partTour,
      navigator,
      part: TourPart(
        name: TourWords.what,
        root: () => route.subtreeContext as Element?,
      ),
      page: () => route.subtreeContext,
      openMenu: () async {},
    );
  }

  /// Has no written cards: they are made from what is on the page.
  static const TourModule _partTour = TourModule(
    id: 'part',
    icon: Icons.help_rounded,
    name: TourWords.what,
    about: TourWords.what,
    steps: [],
  );

  void _play(
    TourModule tour,
    NavigatorState navigator, {
    required BuildContext? Function() page,
    required Future<void> Function() openMenu,
    TourPart? part,
    TourModule? next,
  }) {
    // Lets the Back button of the phone end the tour instead of the page.
    late final Route<void> guard;
    guard = PageRouteBuilder<void>(
      opaque: false,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => const SizedBox.shrink(),
    );
    _guard = guard;
    unawaited(
      navigator.push(guard).whenComplete(() {
        if (_guard != guard) return;
        _guard = null;
        _finish(tour, TourEnd.stopped, navigator);
      }),
    );
    final entry = _player = OverlayEntry(
      builder: (_) => TourPlayer(
        key: ValueKey('app-tour-${tour.id}'),
        tour: tour,
        part: part,
        page: page,
        navigator: navigator,
        openMenu: openMenu,
        next: next,
        onEnd: (end) => _finish(tour, end, navigator),
      ),
    );
    navigator.overlay!.insert(entry);
    _starting = false;
    notifyListeners();
  }

  void _openModule(TourHost host, NavigatorState navigator, TourModule tour) {
    if (tour.id == 'account') return;
    final index = tour.module?.shellIndex;
    if (index == null) {
      // The first tour shows the main screen as it is.
      return;
    }
    if (host.select(index)) return;
    final page = host.page(index);
    if (page == null) return;
    final route = _page = MaterialPageRoute<void>(
      builder: (_) => TourPage(id: tour.id, child: page),
    );
    navigator.push(route);
  }

  bool _isCurrentPage(String id) {
    final context = _openPages[id];
    return context != null &&
        context.mounted &&
        ModalRoute.of(context)?.isCurrent == true;
  }

  BuildContext? _pageOf(TourModule tour) {
    final own = _openPages[tour.id];
    if (own != null && own.mounted) return own;
    final host = _host;
    if (host == null) return null;
    return tour.module == null ? host.screen() : host.section();
  }

  void _closePlayer() {
    _player?.remove();
    _player = null;
  }

  Future<void> _finish(
    TourModule tour,
    TourEnd end,
    NavigatorState navigator,
  ) async {
    if (_player == null) return;
    _closePlayer();
    final guard = _guard;
    _guard = null;
    if (guard != null && guard.isActive && navigator.mounted) {
      navigator.removeRoute(guard);
    }
    if (end != TourEnd.stopped && tour != _partTour) {
      unawaited(_mark('seen:${tour.id}'));
    }
    notifyListeners();
    final opened = _page;
    _page = null;
    if (end != TourEnd.next) return;
    final next = _after(tour);
    if (next == null) return;
    if (opened != null && opened.isActive && navigator.mounted) {
      navigator.removeRoute(opened);
    }
    await start(next.id);
  }

  void _pageOpened(String id, BuildContext context) => _openPages[id] = context;

  void _pageClosed(String id, BuildContext context) {
    if (_openPages[id] == context) _openPages.remove(id);
  }
}

/// Marks a module page that is opened on its own, as on phones. Its top bar
/// then shows the "?" button.
class TourPage extends StatefulWidget {
  final String id;
  final Widget child;

  const TourPage({super.key, required this.id, required this.child});

  /// Wraps [child] when its section has a tour.
  static Widget wrap(int shellIndex, Widget child) {
    final tour = TourCatalog.byShellIndex(shellIndex);
    return tour == null ? child : TourPage(id: tour.id, child: child);
  }

  static String? idOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_TourScope>()?.id;

  @override
  State<TourPage> createState() => _TourPageState();
}

class _TourPageState extends State<TourPage> {
  @override
  void initState() {
    super.initState();
    AppTour.instance._pageOpened(widget.id, context);
    final module = AppModule.fromKey(widget.id);
    if (module == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(AppTour.instance.visited(module.shellIndex));
    });
  }

  @override
  void dispose() {
    AppTour.instance._pageClosed(widget.id, context);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _TourScope(id: widget.id, child: widget.child);
}

class _TourScope extends InheritedWidget {
  final String id;

  const _TourScope({required this.id, required super.child});

  @override
  bool updateShouldNotify(_TourScope old) => old.id != id;
}

/// "?" in the header of a drawer or an inner page. It explains that page.
class TourPartButton extends StatelessWidget {
  /// Draws the button in the style of the header.
  final Widget Function(VoidCallback onTap)? builder;

  const TourPartButton({super.key, this.builder});

  @override
  Widget build(BuildContext context) {
    void explain() => AppTour.instance.startPart(context);
    return Tooltip(
      key: const ValueKey('app-tour-help'),
      message: TourWords.what.of(LanguageService.instance.currentLanguage),
      child:
          builder?.call(explain) ??
          AppTopBar.action(icon: Icons.question_mark_rounded, onTap: explain),
    );
  }
}

/// "?" that starts the tour of the open page.
class TourHelpButton extends StatelessWidget {
  final String id;

  const TourHelpButton(this.id, {super.key});

  /// The button of a section, or null when there is no tour for it.
  static Widget? ofSection(int shellIndex) {
    final tour = TourCatalog.byShellIndex(shellIndex);
    return tour == null ? null : TourHelpButton(tour.id);
  }

  /// Very narrow phones keep the room for the page title.
  static bool fits(BuildContext context) =>
      DesktopCanvas.isDesktopPlatform ||
      MediaQuery.sizeOf(context).width >= 360;

  @override
  Widget build(BuildContext context) => Tooltip(
    key: const ValueKey('app-tour-help'),
    message: TourWords.help.of(LanguageService.instance.currentLanguage),
    child: AppTopBar.action(
      icon: Icons.question_mark_rounded,
      onTap: () => AppTour.instance.start(id),
    ),
  );
}
