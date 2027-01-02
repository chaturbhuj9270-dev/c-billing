/// Code in the barcode at the end of a printed bill, for example "CBT0W4K2".
///
/// It holds the second in which the bill was created. That is saved with the
/// bill and synced, so the code means the same bill on every device. The bill
/// number does not: it is made from a row id that differs between devices.
abstract final class BillBarcode {
  static const String _prefix = 'CB';
  static final RegExp _shape = RegExp(r'^CB[0-9A-Z]{6,7}$');

  /// Date and time as on the clock, without the time zone: bills are synced
  /// the same way.
  static String encode(DateTime createdAt) {
    final seconds =
        DateTime.utc(
          createdAt.year,
          createdAt.month,
          createdAt.day,
          createdAt.hour,
          createdAt.minute,
          createdAt.second,
        ).millisecondsSinceEpoch ~/
        1000;
    return '$_prefix${seconds.toRadixString(36).toUpperCase().padLeft(6, '0')}';
  }

  /// The second in which the bill was created, or null when [code] is not a
  /// bill code. Product codes such as "CB123456" are far before 2015.
  static DateTime? decode(String code) {
    final text = code.trim().toUpperCase();
    if (!_shape.hasMatch(text)) return null;
    final seconds = int.parse(text.substring(_prefix.length), radix: 36);
    final t = DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);
    if (t.year < 2015 || t.year > 2100) return null;
    return DateTime(t.year, t.month, t.day, t.hour, t.minute, t.second);
  }
}
