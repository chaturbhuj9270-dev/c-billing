import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Shared c-billings.com branding for user-facing report / invoice PDFs.
///
/// Load once via [ensureLogoLoaded], then place [build] at the end of a page
/// or under an existing MultiPage footer with [below]. Thermal ESC/POS uses
/// [thermalVisitLine] (text only).
abstract final class ReportBrandingFooter {
  static const String visitLine = 'Visit www.cbillings.com';
  static const String logoAssetPath = 'assets/images/app_logo.png';

  /// Compact logo height (16–24pt range).
  static const double defaultLogoHeight = 18;

  static Uint8List? _logoBytes;
  static pw.ImageProvider? _logoImage;

  /// Loads [logoAssetPath] once. Safe to call from every generator.
  static Future<void> ensureLogoLoaded() async {
    if (_logoBytes != null) return;
    try {
      final data = await rootBundle.load(logoAssetPath);
      final bytes = data.buffer.asUint8List();
      _logoBytes = bytes;
      _logoImage = pw.MemoryImage(bytes);
    } catch (_) {
      // Text still prints if the asset is missing.
      _logoBytes = Uint8List(0);
      _logoImage = null;
    }
  }

  @visibleForTesting
  static void debugReset() {
    _logoBytes = null;
    _logoImage = null;
  }

  @visibleForTesting
  static void debugSetLogoBytes(Uint8List bytes) {
    _logoBytes = bytes;
    _logoImage = bytes.isEmpty ? null : pw.MemoryImage(bytes);
  }

  /// Compact centered logo + visit line.
  static pw.Widget build({double logoHeight = defaultLogoHeight}) {
    final image = _logoImage;
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 6),
      child: pw.Center(
        child: pw.Column(
          mainAxisSize: pw.MainAxisSize.min,
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            if (image != null) ...[
              pw.Image(
                image,
                height: logoHeight,
                fit: pw.BoxFit.contain,
              ),
              pw.SizedBox(height: 3),
            ],
            pw.Text(
              visitLine,
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(
                fontSize: 8,
                color: PdfColors.grey600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Appends branding under an existing MultiPage footer (page numbers, etc.).
  static pw.Widget below(
    pw.Widget existing, {
    double logoHeight = defaultLogoHeight,
  }) {
    return pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        existing,
        build(logoHeight: logoHeight),
      ],
    );
  }

  /// Latin-1-safe visit line for ESC/POS thermal receipts (no logo).
  static String get thermalVisitLine => visitLine;
}
