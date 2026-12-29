import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../common_widgets/glass_bottom_sheet.dart';
import '../../core/localization/app_localizations.dart';
import 'tour_models.dart';
import 'tour_reader.dart';

/// Looks for the widget of a [TourSpot] below an element. It only reads the
/// widget tree; the page is never changed.
class TourFinder {
  const TourFinder(this.localizations);

  final AppLocalizations localizations;

  /// First spot that can be shown, scrolled into view. Long pages build their
  /// lower part only while it is near the screen, so they are searched too.
  Future<Element?> locate(
    Element root,
    List<TourSpot> spots,
    Size screen, {
    required bool animate,
    bool wholeSection = false,
  }) async {
    Future<Element?> look() => _locate(
      root,
      spots,
      screen,
      animate: animate,
      wholeSection: wholeSection,
    );
    final found = await look();
    if (found != null) return found;
    for (final list in TourReader.lazyLists(root)) {
      final start = list.pixels;
      list.jumpTo(0);
      for (var i = 0; i < 40; i++) {
        await WidgetsBinding.instance.endOfFrame;
        if (!root.mounted) return null;
        final found = await look();
        if (found != null) return found;
        if (list.pixels >= list.maxScrollExtent) break;
        list.jumpTo(
          math.min(
            list.pixels + list.viewportDimension * 0.8,
            list.maxScrollExtent,
          ),
        );
      }
      list.jumpTo(start);
    }
    return null;
  }

  Future<Element?> _locate(
    Element root,
    List<TourSpot> spots,
    Size screen, {
    required bool animate,
    bool wholeSection = false,
  }) async {
    for (final spot in spots) {
      if (spot.line) {
        for (final item in TourReader.read(root, screen).items) {
          final entry =
              // A date above a group of lines has only one text.
              item.names.length > 1 &&
              (item.kind == TourKind.row ||
                  (item.repeated && item.kind == TourKind.button));
          if (!entry || !item.element.mounted) continue;
          final target = await reveal(item.element, screen, animate: animate);
          if (target != null) return target;
        }
        continue;
      }
      for (final element in _matches(root, spot).take(8)) {
        if (!element.mounted) continue;
        final target = _frame(element, spot, screen, wholeSection);
        if (target == null) continue;
        if (await reveal(target, screen, animate: animate) != null) {
          return target;
        }
      }
    }
    return null;
  }

  /// [target] once it is scrolled into view, or null when it stays hidden.
  static Future<Element?> reveal(
    Element target,
    Size screen, {
    required bool animate,
  }) async {
    if (Scrollable.maybeOf(target) != null) {
      await _reveal(target, animate);
      // The new scroll position is painted in the next frame.
      await WidgetsBinding.instance.endOfFrame;
    }
    return areaOf(target, screen) == null ? null : target;
  }

  /// Scrolls lists only. Swipeable tabs stay on their page.
  static Future<void> _reveal(Element target, bool animate) async {
    final object = target.renderObject!;
    final moves = <Future<void>>[];
    var list = Scrollable.maybeOf(target);
    while (list != null) {
      if (list.position is! PageMetrics) {
        moves.add(
          list.position.ensureVisible(
            object,
            alignment: 0.3,
            duration: animate
                ? const Duration(milliseconds: 320)
                : Duration.zero,
            curve: Curves.easeInOutCubic,
          ),
        );
      }
      list = Scrollable.maybeOf(list.context);
    }
    await Future.wait(moves);
  }

  /// Visible part of [element], or null when most of it is off the screen.
  static Rect? areaOf(Element element, Size screen) {
    final box = element.mounted ? _box(element) : null;
    if (box == null) return null;
    // Also right for a widget that is drawn larger or smaller.
    final full = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    final seen = full.intersect(Offset.zero & screen);
    if (seen.width < 8 || seen.height < 8) return null;
    final needed = math.min(full.height, 60) * 0.6;
    if (seen.height < needed || seen.width < full.width * 0.4) return null;
    return seen;
  }

  /// The card of a drawer, sheet or popup. Null when it fills the screen.
  static Element? windowIn(Element root, Size screen) {
    Element? first(Element from, bool Function(Element) test) {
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

      from.visitChildElements(visit);
      return found;
    }

    final sheet = first(root, (e) => e.widget is GlassSheetCard);
    if (sheet != null) return sheet;
    return first(first(root, (e) => e.widget is Dialog) ?? root, (e) {
      if (e.widget is! Material && e.widget is! Scaffold) return false;
      final size = _box(e)?.size;
      return size != null &&
          size.height > 60 &&
          size.width > 100 &&
          (size.width < screen.width - 1 || size.height < screen.height - 1);
    });
  }

  static Element? findType(Element root, Type type) {
    Element? found;
    void visit(Element e) {
      if (found != null) return;
      if (e.widget.runtimeType == type) {
        found = e;
      } else {
        e.visitChildElements(visit);
      }
    }

    visit(root);
    return found;
  }

  List<Element> _matches(Element root, TourSpot spot) {
    final wanted = [
      // Some page texts are only written in English.
      for (final t in [localizations, AppLocalizations.of('English')])
        for (final label in spot.labels?.call(t) ?? const <String>[])
          _plain(label),
    ];
    final exact = <Element>[];
    final starts = <Element>[];
    void visit(Element element) {
      final w = element.widget;
      if (w is Offstage && w.offstage) return;
      if (w is Visibility && !w.visible) return;
      if (wanted.isNotEmpty) {
        final text = switch (w) {
          Text() => w.data,
          Tooltip() => w.message,
          _ => null,
        };
        if (text != null) {
          final plain = _plain(text);
          if (wanted.contains(plain)) {
            exact.add(element);
          } else if (wanted.any((x) => plain.startsWith('$x '))) {
            starts.add(element);
          }
        }
      } else if ((spot.icon != null && w is Icon && w.icon == spot.icon) ||
          (spot.key != null && w.key == spot.key) ||
          (spot.type != null && w.runtimeType == spot.type) ||
          (spot.image != null &&
              w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName == spot.image)) {
        exact.add(element);
      }
      element.visitChildElements(visit);
    }

    root.visitChildElements(visit);
    return [...exact, ...starts];
  }

  static String _plain(String text) =>
      text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  static RenderBox? _box(Element element) {
    final object = element.renderObject;
    return object is RenderBox && object.attached && object.hasSize
        ? object
        : null;
  }

  /// The button or card around the matched widget.
  static Element? _frame(
    Element element,
    TourSpot spot,
    Size screen,
    bool wholeSection,
  ) {
    final own = _box(element)?.size;
    if (own == null || own.isEmpty) return null;
    if (spot.key != null || spot.type != null) return element;
    var best = element;
    var inField = false;
    element.visitAncestorElements((parent) {
      final size = _box(parent)?.size;
      if (size == null) return true;
      final w = parent.widget;
      final surface =
          w is DecoratedBox ||
          w is Ink ||
          w is PhysicalModel ||
          w is PhysicalShape;
      if (spot.card) {
        // Background of the page, not a card.
        if (size.height > screen.height * 0.62 &&
            size.width > screen.width * 0.6) {
          return false;
        }
        if ((surface || w is InkWell) &&
            size.height >= 48 &&
            size.width >= 80) {
          // On settings pages the heading sits inside the card it belongs to.
          if (size.height > 330 && best != element) return false;
          best = parent;
          return wholeSection || w is InkWell;
        }
        return w is! Scrollable;
      }
      if (w is TextField) inField = true;
      if (size.height > 76) return false;
      final near = inField || wholeSection || size.width <= own.width + 170;
      // A wide row is not framed, but a wide button is.
      if (w is ButtonStyleButton ||
          (near &&
              (surface ||
                  w is InkWell ||
                  w is GestureDetector ||
                  w is TextField))) {
        best = parent;
      }
      return true;
    });
    return best;
  }
}
