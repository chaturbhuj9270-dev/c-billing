// Pure text-layout helpers for receipts (no Flutter imports). Feature: print-formats.

/// Word-wraps [text] to [width] characters per line. Words longer than
/// [width] are split so no text is ever lost or pushed off the paper.
List<String> wrapReceiptText(String text, int width) {
  final w = width < 1 ? 1 : width;
  final lines = <String>[];
  var cur = '';

  void flush() {
    if (cur.isNotEmpty) lines.add(cur);
    cur = '';
  }

  for (final raw in text.split(' ')) {
    var word = raw;
    if (word.isEmpty) continue;
    while (word.length > w) {
      // Fill the current line first when there is a sensible amount of room,
      // otherwise start the long word on a fresh line.
      if (cur.isNotEmpty) flush();
      lines.add(word.substring(0, w));
      word = word.substring(w);
    }
    if (word.isEmpty) continue;
    if (cur.isEmpty) {
      cur = word;
    } else if (cur.length + 1 + word.length <= w) {
      cur = '$cur $word';
    } else {
      flush();
      cur = word;
    }
  }
  flush();
  return lines;
}

/// How the thermal header prints the shop name.
class ThermalShopNameLayout {
  final List<String> lines;

  /// true = double width+height; false = normal-size bold (long names).
  final bool large;
  const ThermalShopNameLayout(this.lines, this.large);
}

/// Prefers the big double-size look; falls back to normal-size bold text over
/// the full paper width when the name would need more than [maxLargeLines]
/// large lines, so a long shop name always prints in full.
ThermalShopNameLayout layoutThermalShopName(
  String name,
  int cols, {
  int maxLargeLines = 3,
}) {
  final text = name.trim();
  final large = wrapReceiptText(text, cols ~/ 2);
  if (large.length <= maxLargeLines) return ThermalShopNameLayout(large, true);
  return ThermalShopNameLayout(wrapReceiptText(text, cols), false);
}

/// Font size (pt) for the shop name on the POS PDF receipt: 11pt for normal
/// names, shrinking for long ones so the whole name stays visible.
double posShopNameFontSize(String name) {
  final n = name.trim().length;
  if (n <= 24) return 11;
  if (n <= 36) return 10;
  if (n <= 52) return 9;
  if (n <= 72) return 8;
  return 7;
}

/// 210 → "Two Hundred Ten Rupees Only".
String amountInWords(double amount) {
  final rupees = amount.floor();
  final paise = ((amount - rupees) * 100).round();

  if (rupees == 0 && paise == 0) return 'Zero Rupees Only';

  final ones = [
    '',
    'One',
    'Two',
    'Three',
    'Four',
    'Five',
    'Six',
    'Seven',
    'Eight',
    'Nine',
    'Ten',
    'Eleven',
    'Twelve',
    'Thirteen',
    'Fourteen',
    'Fifteen',
    'Sixteen',
    'Seventeen',
    'Eighteen',
    'Nineteen',
  ];
  final tens = [
    '',
    '',
    'Twenty',
    'Thirty',
    'Forty',
    'Fifty',
    'Sixty',
    'Seventy',
    'Eighty',
    'Ninety',
  ];

  String twoDigits(int n) {
    if (n < 20) return ones[n];
    return '${tens[n ~/ 10]} ${ones[n % 10]}'.trim();
  }

  String threeDigits(int n) {
    if (n < 100) return twoDigits(n);
    return '${ones[n ~/ 100]} Hundred ${twoDigits(n % 100)}'.trim();
  }

  String result = '';
  if (rupees >= 10000000) {
    result += '${twoDigits(rupees ~/ 10000000)} Crore ';
    result += threeDigits((rupees % 10000000) ~/ 100000);
    if ((rupees % 10000000) ~/ 100000 > 0) result += ' Lakh ';
  } else if (rupees >= 100000) {
    result += '${twoDigits(rupees ~/ 100000)} Lakh ';
  }
  if (rupees >= 1000) {
    final thousands = (rupees % 100000) ~/ 1000;
    if (thousands > 0) result += '${twoDigits(thousands)} Thousand ';
  }
  final remainder = rupees % 1000;
  if (remainder > 0) result += threeDigits(remainder);

  result = result.trim();
  if (result.isEmpty) result = 'Zero';

  String finalResult = '$result Rupees';
  if (paise > 0) {
    finalResult += ' and ${twoDigits(paise)} Paise';
  }
  return '$finalResult Only';
}

/// Receipt wording: "Two hundred ten rupees only".
String receiptAmountInWords(double amount) {
  final words = amountInWords(amount).toLowerCase();
  return words[0].toUpperCase() + words.substring(1);
}

/// Shop terms, one numbered point per line ("1. … 2. …" stored as one
/// paragraph is split before each number).
List<String> receiptTermsLines(String raw) => raw
    .trim()
    .replaceAll('\r\n', '\n')
    .replaceAll('\r', '\n')
    .replaceAllMapped(RegExp(r'\s+(\d+)\.\s*'), (m) => '\n${m[1]}. ')
    .split('\n')
    .map((l) => l.trim())
    .where((l) => l.isNotEmpty)
    .toList();
