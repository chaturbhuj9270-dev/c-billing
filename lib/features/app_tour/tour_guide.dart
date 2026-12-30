import 'package:flutter/material.dart';

import '../../common_widgets/app_top_bar.dart';
import '../../common_widgets/glassy_bottom_nav_bar.dart';
import '../../core/localization/app_localizations.dart';
import '../dashboard/presentation/pages/flyout_menu.dart';
import 'tour_book.dart';
import 'tour_catalog.dart';
import 'tour_finder.dart';
import 'tour_models.dart';
import 'tour_press.dart';
import 'tour_reader.dart';
import 'tour_words.dart';

/// A page, drawer or popup that is explained from what is on it.
class TourPart {
  final TourText name;
  final Element? Function() root;

  /// Opened by the tour, which also closes it again.
  final bool opened;
  int count = 0;

  TourPart({required this.name, required this.root, this.opened = false});
}

/// One card of a running tour.
class TourPlay {
  final TourStep step;
  final TourPart? part;
  final TourItemSpot? spot;

  /// Place inside [part].
  final int number;

  /// Nothing in the word book fits. A test keeps this from happening.
  final bool unknown;

  /// What the tour does once after this card.
  bool opened = false;
  bool restShown = false;

  TourPlay(
    this.step, {
    this.part,
    this.spot,
    this.number = 0,
    this.unknown = false,
  });
}

/// Finds one read thing again, also in a long list that was scrolled away.
class TourItemSpot {
  final String id;
  Element element;
  final Map<ScrollPosition, double> offsets;

  /// Frames all choices together.
  final Element? group;

  TourItemSpot(this.id, this.element, this.offsets, {this.group});

  Future<Element?> locate(
    Element root,
    Size screen, {
    required bool animate,
  }) async {
    if (!element.mounted) {
      for (final MapEntry(key: list, value: offset) in offsets.entries) {
        if (list.hasContentDimensions) {
          list.jumpTo(offset.clamp(0, list.maxScrollExtent));
        }
      }
      await WidgetsBinding.instance.endOfFrame;
      if (!root.mounted) return null;
      for (final item in TourReader.read(root, screen).items) {
        if (TourGuide.idOf(item) == id) {
          element = item.element;
          break;
        }
      }
      if (!element.mounted) return null;
    }
    final whole = group;
    final target = whole != null && whole.mounted ? whole : element;
    return TourFinder.reveal(target, screen, animate: animate);
  }
}

/// Explains everything on an open page with the word book.
class TourGuide {
  TourGuide(this.language)
    : _tables = [
        AppLocalizations.of(language),
        // Some page texts are only written in English.
        if (language != 'English') AppLocalizations.of('English'),
      ];

  final String language;
  final List<AppLocalizations> _tables;

  late final List<Set<String>> _wordNames = [
    for (final word in TourBook.words)
      {
        for (final t in _tables)
          for (final name in word.names(t)) _plain(name),
      },
  ];

  static String idOf(TourItem item) =>
      '${item.kind.name}|${item.names.join('|')}|${item.icon?.codePoint}';

  static String _plain(String text) => TourReader.tidy(
    text,
  ).toLowerCase().replaceAll(RegExp(r'\s*\(?\d+\)?$'), '').trim();

  /// The word that explains [item], and the label it was found by.
  ({TourWord word, String? label})? explain(TourItem item) {
    final on = switch (item.kind) {
      TourKind.field || TourKind.picker => TourWordOn.field,
      TourKind.toggle => TourWordOn.toggle,
      TourKind.button || TourKind.row || TourKind.options => TourWordOn.press,
      TourKind.info => TourWordOn.any,
    };
    bool fits(TourWord w) => w.on == TourWordOn.any || w.on == on;
    final names = [
      for (final name in item.names.take(4))
        if (_plain(name).isNotEmpty) (name, _plain(name)),
    ];
    // Headings in capital letters stand above the real name.
    names.sort((a, b) => _capitals(a.$1) - _capitals(b.$1));
    for (final exact in [true, false]) {
      for (final (i, word) in TourBook.words.indexed) {
        if (!fits(word)) continue;
        for (final (label, plain) in names) {
          final hit = exact
              ? _wordNames[i].contains(plain)
              : _wordNames[i].any((n) => _begins(plain, n));
          if (hit) return (word: word, label: label);
        }
      }
    }
    if (item.icon != null && item.kind == TourKind.button) {
      for (final word in TourBook.words) {
        if (word.icons.contains(item.icon)) {
          return (word: word, label: item.name);
        }
      }
    }
    return null;
  }

  static int _capitals(String s) =>
      s != s.toLowerCase() && s == s.toUpperCase() ? 1 : 0;

  /// "Bill preview 12" is a "Bill preview", "Barcode printer" is no "Barcode".
  static bool _begins(String text, String name) {
    if (name.length < 4 || !text.startsWith('$name ')) return false;
    final rest = text.substring(name.length + 1);
    return name.contains(' ') ||
        !RegExp(r'^\p{L}', unicode: true).hasMatch(rest);
  }

  /// "Add Customer" at the end of the window "Add New Customer".
  bool _saves(TourItem item, String? title) {
    if (item.kind != TourKind.button || item.name == null) return false;
    if (item.submit) return true;
    if (title == null || title.trim().endsWith('?')) return false;
    final label = _plain(item.name!).split(' ');
    final all = _plain(title).split(' ');
    return label.length > 1
        ? label.every(all.contains)
        : all.length > 1 && all.first == label.first;
  }

  static final RegExp _date = RegExp(
    r'^(\d{1,2} )?\p{L}+ \d{4}( . .*)?$',
    unicode: true,
  );

  /// First card of a page or window.
  ({IconData icon, TourText text}) introOf(
    String? title,
    List<TourItem> items,
  ) {
    if (title != null) {
      final plain = _plain(title);
      for (final exact in [true, false]) {
        for (final intro in TourBook.intros) {
          for (final t in _tables) {
            for (final name in intro.names(t)) {
              final n = _plain(name);
              if (exact ? n == plain : _begins(plain, n)) {
                return (icon: intro.icon, text: intro.text);
              }
            }
          }
        }
      }
      for (final tour in TourCatalog.all) {
        if (_plain(tour.name.of(language)) == plain ||
            _plain(tour.name.en) == plain) {
          return (icon: tour.icon, text: tour.about);
        }
      }
    }
    final asks =
        (title ?? '').trim().endsWith('?') &&
        items.every((i) => i.kind == TourKind.button);
    return asks
        ? (icon: Icons.help_rounded, text: TourWords.question)
        : (icon: Icons.touch_app_rounded, text: TourWords.window);
  }

  /// Everything on the page below [part], as cards. [shown] was explained
  /// before and is left out. With [moduleOnly] the buttons that every page has
  /// are left out too.
  Future<List<TourPlay>> read(
    TourPart part,
    Size screen, {
    TourPlace place = TourPlace.module,
    List<Element> shown = const [],
    Set<TourWord> known = const {},
    TourStep? intro,
    bool popup = false,
    bool moduleOnly = false,
  }) async {
    final root = part.root();
    if (root == null) return const [];
    final offsets = <String, Map<ScrollPosition, double>>{};
    final items = <TourItem>[];
    final first = TourReader.read(root, screen);
    void take(List<TourItem> found, Map<ScrollPosition, double> at) {
      for (final item in found) {
        final id = idOf(item);
        if (offsets.containsKey(id)) continue;
        offsets[id] = at;
        items.add(item);
      }
    }

    take(first.items, const {});
    for (final list in TourReader.lazyLists(root)) {
      final start = list.pixels;
      for (var i = 0; i < 40 && list.pixels < list.maxScrollExtent; i++) {
        list.jumpTo(
          (list.pixels + list.viewportDimension * 0.8).clamp(
            0,
            list.maxScrollExtent,
          ),
        );
        await WidgetsBinding.instance.endOfFrame;
        if (!root.mounted) return const [];
        take(TourReader.read(root, screen).items, {list: list.pixels});
      }
      list.jumpTo(start);
      await WidgetsBinding.instance.endOfFrame;
      if (!root.mounted) return const [];
    }

    // "+" beside "−" changes a number; alone it adds something new.
    final counters = {
      for (final item in items)
        if (item.icon == Icons.remove || item.icon == Icons.remove_rounded)
          item.holder,
    };
    final cards = <_Card>[];
    final used = <Object>{...known};
    final groups = <Element, _Card>{};
    for (final item in items) {
      if (_isShown(item, shown) || (moduleOnly && _isGeneral(item))) continue;
      if (popup && _saves(item, first.title)) {
        if (used.add('submit')) {
          cards.add(
            _Card(
              item,
              title: TourText.same(item.name!),
              body: TourWords.submit,
            ),
          );
        }
        continue;
      }
      if (item.name == null &&
          (item.icon == Icons.add || item.icon == Icons.add_rounded) &&
          counters.contains(item.holder)) {
        continue;
      }
      final special = _special(item);
      if (special != null) {
        if (used.add(special.$1)) {
          cards.add(_Card(item, title: special.$1, body: special.$2));
        }
        continue;
      }
      final found = explain(item);
      if (found != null) {
        if (!used.add(found.word)) continue;
        cards.add(
          _Card(
            item,
            title:
                found.word.title ??
                TourText.same(found.label ?? item.name ?? ''),
            body: found.word.text,
          ),
        );
        continue;
      }
      final holder = item.holder;
      switch (item.kind) {
        case TourKind.row:
          if (used.add('line')) {
            cards.add(
              _Card(item, title: TourWords.lineTitle, body: TourWords.line),
            );
          }
        // An amount belongs to an entry of the shop, not to a button.
        case TourKind.button || TourKind.options
            when item.repeated || item.names.any((n) => n.contains('₹')):
          if (used.add('line')) {
            cards.add(
              _Card(item, title: TourWords.lineTitle, body: TourWords.line),
            );
          }
        case TourKind.toggle when item.repeated:
          if (used.add('switches')) {
            cards.add(
              _Card(
                item,
                title: TourWords.switchesTitle,
                body: TourWords.switches,
              ),
            );
          }
        case TourKind.toggle:
          cards.add(_plainCard(item, TourWords.switchOne));
        case TourKind.field:
          if (item.repeated && !used.add('fields')) continue;
          cards.add(_plainCard(item, TourWords.write));
        case TourKind.picker:
          cards.add(_plainCard(item, TourWords.pick));
        case TourKind.info:
          if (used.add('info')) {
            cards.add(
              _Card(item, title: TourWords.readTitle, body: TourWords.read),
            );
          }
        case TourKind.button || TourKind.options:
          final group = holder == null ? null : groups[holder];
          if (group != null) {
            group.choices.add(item.name ?? '');
            continue;
          }
          final card = _plainCard(item, TourWords.press)
            ..choices.addAll(
              item.choices.isEmpty ? [item.name ?? ''] : item.choices,
            );
          if (holder != null) groups[holder] = card;
          cards.add(card);
      }
    }
    if (cards.isEmpty) return const [];
    // Leaving the window is explained last.
    bool closes(_Card c) => TourPress.closes.contains(c.item.icon);
    cards.setAll(0, [
      ...cards.where((c) => !closes(c)),
      ...cards.where(closes),
    ]);
    final window = intro == null ? TourFinder.windowIn(root, screen) : null;
    final area = _sizeOf(window);
    final small =
        area != null &&
        (area.width < screen.width * 0.7 || area.height < screen.height * 0.4);
    final about = introOf(first.title, items);
    final plays = <TourPlay>[
      TourPlay(
        intro ??
            (TourFinder.findType(root, FlyoutMenu) != null
                ? const TourStep(
                    Icons.account_circle_rounded,
                    TourWords.accountTitle,
                    TourWords.account,
                  )
                : TourStep(
                    about.icon,
                    TourText.same(first.title ?? TourWords.what.of(language)),
                    about.text,
                    place: place,
                  )),
        part: part,
        number: 1,
        spot: small ? TourItemSpot('window', window!, const {}) : null,
      ),
    ];
    for (final card in cards) {
      final item = card.item;
      final many = card.choices.where((c) => c.isNotEmpty).toList();
      final grouped = many.length > 1;
      final holder = _sizeOf(item.holder);
      final id = idOf(item);
      var body = grouped
          ? TourWords.choose.fill(many.take(6).join(', '))
          : card.body;
      if (item.required) body = body.plus(TourWords.mustFill);
      plays.add(
        TourPlay(
          TourStep(
            _iconOf(item),
            grouped ? TourWords.chooseTitle : card.title,
            body,
            place: place,
          ),
          part: part,
          number: plays.length + 1,
          unknown: card.unknown && !grouped,
          spot: TourItemSpot(
            id,
            item.element,
            offsets[id] ?? const {},
            group:
                grouped &&
                    holder != null &&
                    holder.height < screen.height * 0.45
                ? item.holder
                : null,
          ),
        ),
      );
    }
    part.count = plays.length;
    return plays;
  }

  /// Things that are recognised by how they look, not by a label.
  static (TourText, TourText)? _special(TourItem item) {
    final name = item.name;
    if (item.kind == TourKind.toggle && name == null) {
      return (TourWords.switchesTitle, TourWords.switches);
    }
    if (item.kind == TourKind.field && name == null) {
      return (TourWords.number, TourWords.writeNumber);
    }
    if (item.kind != TourKind.button) return null;
    if (name != null) {
      return _date.hasMatch(name)
          ? (TourWords.dateTitle, TourWords.date)
          : null;
    }
    if (item.digits) return (TourWords.daysTitle, TourWords.days);
    // The round picture in the top bar.
    if (item.icon == null && _hasPicture(item.element)) {
      return (TourWords.accountTitle, TourWords.account);
    }
    return null;
  }

  static bool _hasPicture(Element element) {
    var found = false;
    void visit(Element e) {
      if (found) return;
      found = e.widget is Image || e.widget is CircleAvatar;
      if (!found) e.visitChildElements(visit);
    }

    visit(element);
    return found;
  }

  /// Uses the small text that the app writes below a name.
  static _Card _plainCard(TourItem item, TourText text) {
    final name = item.name;
    if (name == null) {
      return _Card(
        item,
        title: TourWords.button,
        body: text.fill('…'),
        unknown: true,
      );
    }
    for (final more in item.names.skip(1)) {
      if (more != name && more.split(' ').length >= 3) {
        return _Card(
          item,
          title: TourText.same(name),
          body: TourText.same(more),
        );
      }
    }
    return _Card(
      item,
      title: TourText.same(name),
      body: text.fill(name),
      unknown: item.kind == TourKind.button,
    );
  }

  static IconData _iconOf(TourItem item) =>
      item.icon ??
      switch (item.kind) {
        TourKind.field => Icons.edit_rounded,
        TourKind.picker => Icons.arrow_drop_down_circle_rounded,
        TourKind.toggle => Icons.toggle_on_rounded,
        TourKind.options => Icons.checklist_rounded,
        TourKind.button => Icons.touch_app_rounded,
        TourKind.row => Icons.list_alt_rounded,
        TourKind.info => Icons.info_rounded,
      };

  /// Back, close, arrows of a chip row, and the menus of the main screen: they
  /// are the same on every page and say nothing about a module.
  static bool _isGeneral(TourItem item) {
    if (item.kind != TourKind.button) return false;
    if (item.name == null &&
        (TourPress.closes.contains(item.icon) || _arrows.contains(item.icon))) {
      return true;
    }
    final element = item.element;
    if (!element.mounted) return false;
    if (element.findAncestorWidgetOfExactType<GlassyBottomNavBar>() != null) {
      return true;
    }
    final bar = element.findAncestorWidgetOfExactType<AppTopBar>();
    return bar != null &&
        (_menus.contains(item.icon) ||
            _hasPicture(element) ||
            item.names.contains(TourReader.tidy(bar.title)));
  }

  static const _arrows = [
    Icons.chevron_left_rounded,
    Icons.chevron_right_rounded,
  ];
  static const _menus = [Icons.apps_rounded, Icons.more_vert_rounded];

  /// Inside, or the same place as, something that was framed before.
  static bool _isShown(TourItem item, List<Element> shown) {
    if (shown.isEmpty || !item.element.mounted) return false;
    final own = _areaOf(item.element);
    if (own == null) return false;
    for (final element in shown) {
      if (!element.mounted) continue;
      final area = _areaOf(element);
      if (area == null) continue;
      final both = own.intersect(area);
      if (both.width <= 0 || both.height <= 0) continue;
      final part = both.width * both.height;
      if (part > own.width * own.height * 0.6) return true;
    }
    return false;
  }

  static Rect? _areaOf(Element e) {
    final box = e.renderObject;
    return box is RenderBox && box.attached && box.hasSize && !box.size.isEmpty
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
  }

  static Size? _sizeOf(Element? e) =>
      e == null || !e.mounted ? null : _areaOf(e)?.size;
}

class _Card {
  final TourItem item;
  final TourText title;
  final TourText body;
  final bool unknown;
  final List<String> choices = [];

  _Card(
    this.item, {
    required this.title,
    required this.body,
    this.unknown = false,
  });
}
