import 'package:flutter/material.dart';

/// Opens the drawer behind a button that a tour has framed.
class TourPress {
  static const closes = [
    Icons.close_rounded,
    Icons.close,
    Icons.arrow_back_rounded,
    Icons.arrow_back,
  ];

  /// What the widget would do when pressed, or null when it is off.
  static VoidCallback? of(Element element) {
    VoidCallback? found;
    void down(Element e) {
      if (found != null) return;
      found = _action(e);
      if (found == null) e.visitChildElements(down);
    }

    down(element);
    if (found != null) return found;
    var steps = 0;
    element.visitAncestorElements((parent) {
      found = _action(parent);
      return found == null && ++steps < 30 && parent.widget is! Scrollable;
    });
    return found;
  }

  static VoidCallback? _action(Element e) {
    final w = e.widget;
    return switch (w) {
      ButtonStyleButton() => w.onPressed,
      IconButton() => w.onPressed,
      FloatingActionButton() => w.onPressed,
      MaterialButton() => w.onPressed,
      ListTile() => w.onTap,
      InkResponse() => w.onTap,
      GestureDetector() => w.onTap,
      _ => null,
    };
  }

  /// Page, drawer or popup on top.
  static Route<dynamic>? top(NavigatorState navigator) {
    Route<dynamic>? route;
    navigator.popUntil((r) {
      route = r;
      return true;
    });
    return route;
  }
}
