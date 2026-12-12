/// Integer-paise money helpers for new GST tally / salary math.
/// Existing billing paths continue to use `double` — do not retrofit them here.
library;

int toPaise(num amount) {
  final scaled = amount.toDouble() * 100;
  // Half-up away from zero for positive amounts (shop money is non-negative).
  return scaled >= 0 ? (scaled + 0.5).floor() : (scaled - 0.5).ceil();
}

double fromPaise(int paise) => paise / 100.0;

String formatInrFromPaise(int paise) {
  final negative = paise < 0;
  final abs = paise.abs();
  final whole = abs ~/ 100;
  final frac = (abs % 100).toString().padLeft(2, '0');
  final digits = whole.toString();
  final buf = StringBuffer();
  if (digits.length <= 3) {
    buf.write(digits);
  } else {
    final last3 = digits.substring(digits.length - 3);
    var rest = digits.substring(0, digits.length - 3);
    final groups = <String>[];
    while (rest.length > 2) {
      groups.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) groups.insert(0, rest);
    buf.write(groups.join(','));
    buf.write(',');
    buf.write(last3);
  }
  return '${negative ? '-' : ''}₹$buf.$frac';
}

/// GST amount in paise for [taxablePaise] at [ratePercent] (e.g. 18).
int gstPaise(int taxablePaise, num ratePercent) {
  return toPaise(fromPaise(taxablePaise) * ratePercent / 100.0);
}

/// Split total GST paise 50:50 into CGST/SGST (odd paisa goes to CGST).
(int cgst, int sgst) splitIntraGstPaise(int totalGstPaise) {
  final cgst = (totalGstPaise + 1) ~/ 2;
  final sgst = totalGstPaise - cgst;
  return (cgst, sgst);
}
