import 'package:flutter/widgets.dart';

/// Tells a page that it is shown inside the desktop / web side drawer.
///
/// The drawer draws its own close button only while no header inside it does,
/// so a drawer never has two of them. Phones never have this scope.
class DesktopDrawerScope extends InheritedWidget {
  const DesktopDrawerScope({
    super.key,
    required this.headers,
    required super.child,
  });

  /// Number of headers inside the drawer that carry the close button.
  final ValueNotifier<int> headers;

  static DesktopDrawerScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DesktopDrawerScope>();

  @override
  bool updateShouldNotify(DesktopDrawerScope oldWidget) =>
      headers != oldWidget.headers;
}

/// Marks [child] as a header that has the drawer's close button.
class DesktopDrawerHeader extends StatefulWidget {
  const DesktopDrawerHeader({super.key, required this.child});

  final Widget child;

  @override
  State<DesktopDrawerHeader> createState() => _DesktopDrawerHeaderState();
}

class _DesktopDrawerHeaderState extends State<DesktopDrawerHeader> {
  ValueNotifier<int>? _headers;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final headers = DesktopDrawerScope.maybeOf(context)?.headers;
    if (identical(headers, _headers)) return;
    _add(_headers, -1);
    _add(_headers = headers, 1);
  }

  @override
  void dispose() {
    _add(_headers, -1);
    super.dispose();
  }

  // The drawer must not rebuild while this header is being built.
  static void _add(ValueNotifier<int>? headers, int change) {
    if (headers == null) return;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => headers.value += change,
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
