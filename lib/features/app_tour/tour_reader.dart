import 'package:flutter/cupertino.dart' show CupertinoSwitch;
import 'package:flutter/material.dart';

import '../../common_widgets/app_form_sheet.dart';
import '../../common_widgets/app_top_bar.dart';

enum TourKind { field, picker, toggle, options, button, row, info }

/// One thing on a page that a person can fill in, choose or press.
class TourItem {
  final TourKind kind;

  /// Texts that name it, the best one first.
  final List<String> names;
  final IconData? icon;
  final bool required;
  Element element;

  /// Row, column or list that holds it.
  final Element? holder;

  /// Only shows a day, an hour or another number.
  final bool digits;

  /// Main button in the footer of a form.
  final bool submit;

  /// Line of a list that is built from data.
  final bool repeated;

  /// Names of all choices when several were put together.
  List<String> choices;

  TourItem({
    required this.kind,
    required this.names,
    required this.element,
    required this.holder,
    this.icon,
    this.required = false,
    this.digits = false,
    this.submit = false,
    this.repeated = false,
    this.choices = const [],
  });

  String? get name => names.isEmpty ? null : names.first;
}

/// Reads what is on an open page, drawer or popup. It only looks: nothing is
/// pressed or changed.
class TourReader {
  final Element root;
  final Size screen;
  final List<TourItem> _items = [];
  String? _title;

  /// Last plain text above the widget being read.
  Element? _lastText;

  TourReader._(this.root, this.screen);

  static ({String? title, List<TourItem> items}) read(
    Element root,
    Size screen,
  ) {
    final reader = TourReader._(root, screen);
    root.visitChildElements((e) => reader._visit(e, null, false));
    return (title: reader._title ?? _firstText(root), items: reader._items);
  }

  /// Lists whose lines do not all exist yet, as in long settings pages.
  static List<ScrollPosition> lazyLists(Element root) {
    final found = <ScrollPosition>{};
    void visit(Element e) {
      if (_hidden(e.widget)) return;
      if (e.widget case SliverMultiBoxAdaptorWidget(
        :final delegate,
      ) when delegate is SliverChildListDelegate) {
        final list = Scrollable.maybeOf(e)?.position;
        if (list != null &&
            list.axis == Axis.vertical &&
            list.hasContentDimensions &&
            list.maxScrollExtent > 0) {
          found.add(list);
        }
      }
      e.visitChildElements(visit);
    }

    root.visitChildElements(visit);
    return found.toList();
  }

  static bool _hidden(Widget w) =>
      (w is Offstage && w.offstage) ||
      (w is Visibility && !w.visible) ||
      w.key == const ValueKey('app-tour-help');

  void _add(
    TourKind kind,
    Element element,
    Element? holder,
    bool repeated, {
    List<String?> names = const [],
    IconData? icon,
    bool submit = false,
  }) {
    final size = _size(element);
    if (size == null || size.isEmpty) return;
    final clean = [
      for (final name in names)
        if (name != null && _isWord(name)) name,
    ];
    _items.add(
      TourItem(
        kind: kind,
        names: [for (final name in clean) tidy(name)],
        icon: icon,
        submit: submit,
        digits: clean.isEmpty && names.any((n) => n != null && n.isNotEmpty),
        required: clean.any((name) => name.trimRight().endsWith('*')),
        element: element,
        holder: holder,
        repeated: repeated,
      ),
    );
  }

  void _visit(Element e, Element? holder, bool repeated) {
    final w = e.widget;
    if (_hidden(w)) return;
    if (w is AppFormSheetHeader) _title ??= w.title;
    if (w is AppTopBar) _title ??= w.title;
    if (w is AlertDialog && w.title != null) {
      _title ??= _textOf(w.title!) ?? _firstText(e);
    }
    var next = holder;
    var again = repeated;
    if (w is Flex || w is Wrap || w is SliverMultiBoxAdaptorWidget) next = e;
    if (w is SliverMultiBoxAdaptorWidget) {
      again = again || w.delegate is SliverChildBuilderDelegate;
    }
    void deeper() =>
        e.visitChildElements((child) => _visit(child, next, again));

    switch (w) {
      case Text():
        _lastText = e;
        return;
      case EditableText():
        return;
      case TextField():
        final d = w.decoration;
        _add(
          TourKind.field,
          e,
          holder,
          repeated,
          names: [
            _above(e),
            d?.labelText,
            if (d?.label != null) _textOf(d!.label!),
            d?.hintText,
          ],
        );
        _lastText = null;
        // Small buttons inside the box, such as scan or clear.
        for (final extra in [d?.suffixIcon, d?.suffix, d?.prefixIcon]) {
          if (extra == null) continue;
          final inside = _find(e, (x) => identical(x.widget, extra));
          if (inside != null) _visit(inside, holder, repeated);
        }
        return;
      case DropdownButton():
        _add(
          TourKind.picker,
          e,
          holder,
          repeated,
          names: [_decoration(e), _above(e), ..._texts(e)],
        );
        _lastText = null;
        return;
      case SwitchListTile(:final title) ||
          CheckboxListTile(:final title) ||
          RadioListTile(:final title):
        _add(
          TourKind.toggle,
          e,
          holder,
          repeated,
          names: [if (title != null) _textOf(title), ..._texts(e)],
        );
        return;
      case Switch() || CupertinoSwitch() || Checkbox() || Radio():
        final line = _lineOf(e);
        _add(
          TourKind.toggle,
          line ?? e,
          holder,
          repeated,
          names: line == null ? const [] : _texts(line),
        );
        return;
      case Slider():
        _add(TourKind.field, e, holder, repeated, names: [_above(e)]);
        return;
      case SegmentedButton() || ToggleButtons() || TabBar():
        final names = _texts(e);
        _add(TourKind.options, e, holder, repeated, names: names);
        if (_items.isNotEmpty && _items.last.element == e) {
          _items.last.choices = _items.last.names;
        }
        return;
      case RawChip(onPressed: null, onSelected: null) || Chip():
        // Only a label.
        return deeper();
      case ChoiceChip() ||
          FilterChip() ||
          InputChip() ||
          ActionChip() ||
          RawChip():
        _add(TourKind.options, e, holder, repeated, names: _texts(e));
        return;
      case AppFormSectionCard(:final title?):
        final before = _items.length;
        deeper();
        if (_items.length == before) {
          _add(TourKind.info, e, holder, repeated, names: [title]);
        }
        return;
      case ButtonStyleButton() ||
          IconButton() ||
          FloatingActionButton() ||
          MaterialButton() ||
          PopupMenuButton():
        _button(e, holder, repeated);
        return;
      case ListTile(onTap: final _?) ||
          InkResponse(onTap: final _?) ||
          GestureDetector(onTap: final _?):
        final size = _size(e);
        final whole =
            size != null &&
            size.height > screen.height * 0.5 &&
            size.width > screen.width * 0.3;
        if (whole || size == null) return deeper();
        final before = _items.length;
        final text = _lastText;
        deeper();
        // The tap area inside a button is the button itself.
        _items.removeWhere(
          (i) =>
              _items.indexOf(i) >= before &&
              i.kind == TourKind.button &&
              _sameArea(i.element, size),
        );
        final inner = _items.sublist(before);
        if (inner.isEmpty) {
          _lastText = text;
          _button(e, holder, repeated);
          _lastText = null;
        } else if (inner.length == 1 && inner.first.kind == TourKind.toggle) {
          // The whole line switches it.
          inner.first.element = e;
        } else {
          _items.insert(
            before,
            TourItem(
              kind: TourKind.row,
              names: [
                for (final t in _texts(e))
                  if (_isWord(t)) tidy(t),
              ],
              element: e,
              holder: holder,
              repeated: repeated,
            ),
          );
        }
        return;
      default:
        deeper();
    }
  }

  void _button(Element e, Element? holder, bool repeated) {
    final texts = _texts(e);
    _add(
      TourKind.button,
      e,
      holder,
      repeated,
      names: [_tooltip(e), ...texts],
      icon: _icon(e),
      submit:
          e.widget is ElevatedButton &&
          e.findAncestorWidgetOfExactType<AppFormSheetFooter>() != null,
    );
  }

  /// Label written above or before a box.
  String? _above(Element e) {
    const near = 44;
    final text = _lastText;
    if (text == null || !text.mounted) return null;
    final a = _rect(text), b = _rect(e);
    if (a == null || b == null) return null;
    final gap = b.top - a.bottom;
    final sameLine = a.center.dy > b.top && a.center.dy < b.bottom;
    if (sameLine || (gap >= -4 && gap <= near && a.left < b.right)) {
      return (text.widget as Text).data;
    }
    return null;
  }

  static String? _decoration(Element e) {
    String? found;
    e.visitAncestorElements((p) {
      final w = p.widget;
      if (w is InputDecorator) {
        found = w.decoration.labelText ?? w.decoration.hintText;
        return false;
      }
      return w is! Flex;
    });
    return found;
  }

  /// Nearest line that also has a text beside the switch.
  static Element? _lineOf(Element e) {
    Element? line;
    var steps = 0;
    e.visitAncestorElements((p) {
      if (p.widget is Flex && _texts(p).isNotEmpty) {
        line = p;
        return false;
      }
      return ++steps < 24;
    });
    return line;
  }

  static String? _tooltip(Element e) {
    final w = e.widget;
    if (w is IconButton) return w.tooltip;
    if (w is FloatingActionButton && w.tooltip != null) return w.tooltip;
    if (w is PopupMenuButton) return w.tooltip;
    String? found;
    var steps = 0;
    e.visitAncestorElements((p) {
      if (p.widget case Tooltip(:final message)) {
        found = message;
        return false;
      }
      return p.widget is! Flex && ++steps < 12;
    });
    return found;
  }

  static String? _textOf(Widget w) {
    if (w is Text) return w.data ?? w.textSpan?.toPlainText();
    if (w is Flexible) return _textOf(w.child);
    if (w is Padding && w.child != null) return _textOf(w.child!);
    if (w is MultiChildRenderObjectWidget) {
      for (final child in w.children) {
        final text = _textOf(child);
        if (text != null) return text;
      }
    }
    return null;
  }

  static List<String> _texts(Element e) {
    final out = <String>[];
    void visit(Element x) {
      if (_hidden(x.widget)) return;
      if (x.widget case Text w) {
        final text = w.data ?? w.textSpan?.toPlainText();
        if (text != null && tidy(text).isNotEmpty) out.add(text);
        return;
      }
      x.visitChildElements(visit);
    }

    visit(e);
    return out;
  }

  static String? _firstText(Element e) {
    for (final text in _texts(e)) {
      if (_isWord(text)) return text;
    }
    return null;
  }

  static bool _sameArea(Element e, Size size) {
    final own = _size(e);
    return own != null &&
        own.width * own.height > size.width * size.height * 0.85;
  }

  /// Not a count, an amount or the first letter of a name.
  static bool _isWord(String text) =>
      tidy(text).length > 1 &&
      !RegExp(
        r'^[\W\d_]+$',
        unicode: true,
      ).hasMatch(tidy(text).replaceAll(RegExp(r'\p{L}', unicode: true), 'x'));

  static IconData? _icon(Element e) {
    final found = _find(e, (x) => x.widget is Icon);
    return (found?.widget as Icon?)?.icon;
  }

  static Element? _find(Element e, bool Function(Element) test) {
    Element? found;
    void visit(Element x) {
      if (found != null) return;
      if (test(x)) {
        found = x;
      } else {
        x.visitChildElements(visit);
      }
    }

    visit(e);
    return found;
  }

  static Size? _size(Element e) {
    final box = e.renderObject;
    return box is RenderBox && box.attached && box.hasSize ? box.size : null;
  }

  static Rect? _rect(Element e) {
    final box = e.renderObject;
    return box is RenderBox && box.attached && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
  }

  /// "Shop Name *" and "Shop name:" are the same name.
  static String tidy(String text) => text
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .replaceAll(RegExp(r'[\s*:…]+$|\.{3}$'), '')
      .trim();
}
