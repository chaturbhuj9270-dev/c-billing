/// Parse a GST percent from user text. Empty / invalid → 0. Clamped to 0–100.
double parseGstPercent(String? text) {
  final raw = text?.trim() ?? '';
  if (raw.isEmpty) return 0;
  final v = double.tryParse(raw);
  if (v == null || v.isNaN || v.isInfinite) return 0;
  if (v < 0) return 0;
  if (v > 100) return 100;
  return v;
}

/// Display GST % with 0 decimals when whole, else up to 2 decimals (trimmed).
String formatGstPercent(double value) {
  if (value.isNaN || value.isInfinite) return '0';
  final rounded = (value * 100).roundToDouble() / 100;
  if ((rounded - rounded.roundToDouble()).abs() < 0.0000001) {
    return rounded.round().toString();
  }
  var s = rounded.toStringAsFixed(2);
  if (s.contains('.')) {
    s = s.replaceFirst(RegExp(r'0+$'), '');
    s = s.replaceFirst(RegExp(r'\.$'), '');
  }
  return s;
}

/// Split an IGST % into equal CGST + SGST halves (Indian dual-rate convention).
({double cgst, double sgst}) splitIgstPercent(double igstPercent) {
  final igst = igstPercent.isNaN || igstPercent.isInfinite
      ? 0.0
      : igstPercent.clamp(0, 100).toDouble();
  if (igst <= 0) return (cgst: 0.0, sgst: 0.0);
  final cgst = double.parse((igst / 2).toStringAsFixed(2));
  final sgst = double.parse((igst - cgst).toStringAsFixed(2));
  return (cgst: cgst, sgst: sgst < 0 ? 0.0 : sgst);
}
