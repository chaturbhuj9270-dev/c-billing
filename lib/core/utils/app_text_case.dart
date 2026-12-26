import 'package:flutter/services.dart';

/// Capital letters while the user types, for names, addresses and notes.
///
/// Only the first letter of a new word is changed, so GST, LED and McDonald
/// stay as typed. Words that were already in the field do not change.
///
/// Never use it for email, UPI ID, passwords, codes, numbers, units or search.
class AppTextCase {
  AppTextCase._();

  static const _units = {
    'kg', 'g', 'gm', 'gms', 'gram', 'grams', 'mg', 'mcg', 'q', //
    'l', 'lt', 'ltr', 'litre', 'ml', //
    'm', 'mm', 'cm', 'ft', 'feet', 'inch', 'in', 'mtr', 'sqft', //
    'w', 'v', 'pc', 'pcs', 'pkt', 'nos', 'x',
  };

  static final _word = RegExp(r'(^|[\s.,/&()\-])([a-z][A-Za-z]*)');
  static final _numberBefore = RegExp(r'\d\s*$');
  static final _sentenceStart = RegExp(r'(^\s*|[.!?]\s+|\n\s*)([a-z])');

  /// "rahul k. hajare" becomes "Rahul K. Hajare"; "sugar 500 gm" becomes
  /// "Sugar 500 gm".
  static String words(String text) => text.replaceAllMapped(_word, (m) {
    final word = m[2]!;
    // iPhone and mAh are written like that on purpose.
    if (word != word.toLowerCase()) return m[0]!;
    // "5 k" may become "5 kg", so the start of a unit waits while it is typed.
    final unit =
        _units.contains(word) ||
        (m.end == text.length && _units.any((u) => u.startsWith(word)));
    if (unit && _numberBefore.hasMatch(text.substring(0, m.start))) {
      return m[0]!;
    }
    return '${m[1]}${word[0].toUpperCase()}${word.substring(1)}';
  });

  /// Capital letter at the start of each sentence.
  static String sentences(String text) => text.replaceAllMapped(
    _sentenceStart,
    (m) => '${m[1]}${m[2]!.toUpperCase()}',
  );

  /// The formatters that go with [capitalization]. The keyboard only suggests
  /// capitals, and a desktop keyboard does not even do that.
  static List<TextInputFormatter> formatters(
    TextCapitalization capitalization,
  ) => switch (capitalization) {
    TextCapitalization.words => const [_CaseFormatter(words)],
    TextCapitalization.sentences => const [_CaseFormatter(sentences)],
    _ => const [],
  };
}

class _CaseFormatter extends TextInputFormatter {
  const _CaseFormatter(this.change);

  final String Function(String) change;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final before = oldValue.text;
    final after = newValue.text;
    // Only what was just typed or pasted, so older words and corrections stay.
    var start = 0;
    while (start < before.length &&
        start < after.length &&
        before[start] == after[start]) {
      start++;
    }
    var end = after.length;
    var oldEnd = before.length;
    while (end > start &&
        oldEnd > start &&
        after[end - 1] == before[oldEnd - 1]) {
      end--;
      oldEnd--;
    }
    if (end == start) return newValue;

    final changed = change(after);
    final text = after.replaceAllMapped(_latinWord, (m) {
      final word = m[0]!;
      // A letter put in front of existing letters is a correction.
      final typed = m.end > start && m.end <= end;
      if (!typed || word != word.toLowerCase()) return word;
      return changed.substring(m.start, m.end);
    });
    // The length is the same, so the cursor stays where it is.
    return text == after ? newValue : newValue.copyWith(text: text);
  }

  static final _latinWord = RegExp('[A-Za-z]+');
}
