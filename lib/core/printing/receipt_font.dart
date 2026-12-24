import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:pdf/widgets.dart' as pw;

/// Condensed font of the POS receipt (IBM Plex Sans Condensed, SIL OFL).
/// It also carries ₹, which the PDF library's built-in Helvetica does not.
/// Marathi/Hindi letters come from the matching IBM Plex Sans Devanagari.
/// Feature: print-formats.
abstract final class ReceiptFont {
  static const String _dir = 'assets/fonts/receipt';
  static const String regularAsset = '$_dir/IBMPlexSansCondensed-Medium.ttf';
  static const String boldAsset = '$_dir/IBMPlexSansCondensed-Bold.ttf';

  /// Flutter font families, for text drawn as an image.
  static const String family = 'IBMPlexSansCondensed';
  static const List<String> indicFallback = ['IBMPlexSansDevanagari'];

  static ByteData? _regular;
  static ByteData? _bold;

  /// Theme for one PDF, or null when the font cannot be read (the receipt then
  /// prints in Helvetica instead of failing).
  static Future<pw.ThemeData?> theme() async {
    try {
      _regular ??= await rootBundle.load(regularAsset);
      _bold ??= await rootBundle.load(boldAsset);
      return pw.ThemeData.withFont(
        base: pw.Font.ttf(_regular!),
        bold: pw.Font.ttf(_bold!),
      );
    } catch (e) {
      debugPrint('[ReceiptFont] using Helvetica: $e');
      return null;
    }
  }
}
