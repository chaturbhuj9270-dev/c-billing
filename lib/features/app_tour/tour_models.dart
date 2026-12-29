import 'package:flutter/material.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/access/app_module.dart';

/// A text of the tour in the three app languages, side by side so none is forgotten.
class TourText {
  final String en;
  final String hi;
  final String mr;

  const TourText(this.en, this.hi, this.mr);

  /// A label of the page, which is already in the language of the app.
  const TourText.same(String label) : en = label, hi = label, mr = label;

  /// Puts [value] in the place of {}.
  TourText fill(String value) => TourText(
    en.replaceAll('{}', value),
    hi.replaceAll('{}', value),
    mr.replaceAll('{}', value),
  );

  TourText plus(TourText more) =>
      TourText('$en ${more.en}', '$hi ${more.hi}', '$mr ${more.mr}');

  String of(String language) => switch (language) {
    'Hindi' => hi,
    'Marathi' => mr,
    _ => en,
  };
}

/// Finds a real widget of the open page. Pages need no change for the tour:
/// a widget is found by the text it shows, its tooltip, icon, key or type.
class TourSpot {
  final List<String> Function(AppLocalizations t)? labels;
  final IconData? icon;
  final Key? key;
  final Type? type;
  final String? image;

  /// First line of the list on the page.
  final bool line;

  /// Frames the whole card around the text instead of only the button.
  final bool card;

  const TourSpot.text(this.labels, {this.card = false})
    : line = false,
      icon = null,
      key = null,
      type = null,
      image = null;
  const TourSpot.icon(this.icon)
    : line = false,
      labels = null,
      key = null,
      type = null,
      image = null,
      card = false;
  const TourSpot.key(this.key)
    : line = false,
      labels = null,
      icon = null,
      type = null,
      image = null,
      card = false;
  const TourSpot.type(this.type)
    : line = false,
      labels = null,
      icon = null,
      key = null,
      image = null,
      card = false;
  const TourSpot.image(this.image)
    : line = false,
      labels = null,
      icon = null,
      key = null,
      type = null,
      card = false;
  const TourSpot.line()
    : line = true,
      labels = null,
      icon = null,
      key = null,
      type = null,
      image = null,
      card = false;
}

/// Where a step happens. Settings pages are opened and closed by the tour.
class TourPlace {
  final String id;
  final Widget Function()? page;

  const TourPlace._(this.id, this.page);
  const TourPlace.settings(this.id, Widget Function() this.page);

  static const module = TourPlace._('module', null);
  static const menu = TourPlace._('menu', null);
}

enum TourOn { both, phone, desktop }

/// One picture of an animated "how it works" row.
typedef TourNode = (IconData icon, TourText label);

class TourStep {
  final IconData icon;
  final TourText title;
  final TourText body;

  /// Tried in order; the first one on screen is framed. None: the card stands in the middle.
  final List<TourSpot> spots;
  final TourPlace place;
  final List<TourNode> flow;
  final TourOn on;

  /// The framed button opens a drawer or popup. The tour opens it as well and
  /// explains everything inside before it goes on. Only for buttons that do
  /// nothing else: never for one that saves, sends or makes a file.
  final bool opens;
  final TourOn opensOn;

  const TourStep(
    this.icon,
    this.title,
    this.body, {
    this.spots = const [],
    this.place = TourPlace.module,
    this.flow = const [],
    this.on = TourOn.both,
    this.opens = false,
    this.opensOn = TourOn.both,
  });

  bool opensWhen({required bool desktop}) =>
      opens &&
      (opensOn == TourOn.both || (opensOn == TourOn.desktop) == desktop);
}

class TourModule {
  final String id;

  /// Null for the first tour and the account tour, which everyone may see.
  final AppModule? module;
  final IconData icon;
  final TourText name;
  final TourText about;
  final List<TourStep> steps;

  const TourModule({
    required this.id,
    required this.icon,
    required this.name,
    required this.about,
    required this.steps,
    this.module,
  });

  List<TourStep> stepsFor({required bool desktop}) => [
    for (final step in steps)
      if (step.on == TourOn.both || (step.on == TourOn.desktop) == desktop)
        step,
  ];
}
