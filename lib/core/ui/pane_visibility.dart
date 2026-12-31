import 'dart:async';

import 'package:flutter/widgets.dart';

/// Tells a section of the app shell whether it is the one on screen. Sections
/// stay alive when another one is opened, so their state is kept.
class PaneVisibility extends InheritedWidget {
  const PaneVisibility({
    super.key,
    required this.visible,
    required super.child,
  });

  final bool visible;

  /// True outside the shell: a page opened on its own is always on screen.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PaneVisibility>()?.visible ??
      true;

  @override
  bool updateShouldNotify(PaneVisibility oldWidget) =>
      visible != oldWidget.visible;
}

/// Stops a hidden section from reading the database again after every saved
/// bill or synced row. It catches up as soon as it is opened.
mixin PaneRefreshMixin<T extends StatefulWidget> on State<T> {
  final Set<StreamSubscription<Object?>> _paneStreams = {};
  final Set<VoidCallback> _missed = {};
  bool _paneVisible = true;

  /// Pauses [subscription] while hidden. Only for database watches: they
  /// deliver the current rows when resumed.
  S pauseWhileHidden<S extends StreamSubscription<Object?>>(S subscription) {
    _paneStreams.add(subscription);
    if (!_paneVisible) subscription.pause();
    return subscription;
  }

  /// Runs [reload] now, or once when the section is opened again.
  void reloadWhenVisible(VoidCallback reload) {
    if (_paneVisible) {
      reload();
    } else {
      _missed.add(reload);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = PaneVisibility.of(context);
    if (visible == _paneVisible) return;
    _paneVisible = visible;
    for (final stream in _paneStreams) {
      visible ? stream.resume() : stream.pause();
    }
    if (!visible || _missed.isEmpty) return;
    final missed = _missed.toList();
    _missed.clear();
    // Reloading calls setState, which is not allowed at this point.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      for (final reload in missed) {
        reload();
      }
    });
  }
}
