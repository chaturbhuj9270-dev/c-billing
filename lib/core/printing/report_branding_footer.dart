import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'shop_print_images.dart';

/// Shared c-billings.com branding for user-facing report / invoice PDFs.
///
/// Load once via [ensureLogoLoaded], then:
/// - [topRightMark] / [withTopRightMark] for a one-row logo + visit line at the
///   top-right of every report page header
/// - [build] / [below] for the bottom-right page footer
/// Logo width and height match the visit-line label. Thermal ESC/POS uses
/// [thermalVisitLine] (text only).
abstract final class ReportBrandingFooter {
  static const String visitLine = 'Visit www.cbillings.com';
  /// Website line printed centred at the end of a POS receipt.
  static const String receiptLine = 'www.cbillings.com';
  static const String logoAssetPath = 'assets/images/app_logo.png';

  /// Small visit-line size, 40% below the previous 7pt mark.
  /// Logo width and height use the same value.
  static const double labelFontSize = 4.2;

  /// Logo side length, kept equal to [labelFontSize].
  static const double defaultLogoHeight = labelFontSize;

  /// Header mark uses the same label-sized logo.
  static const double headerLogoHeight = labelFontSize;

  static Uint8List? _logoBytes;
  static pw.ImageProvider? _logoImage;

  /// Loads [logoAssetPath] once. Safe to call from every generator.
  static Future<void> ensureLogoLoaded() async {
    if (_logoBytes != null) return;
    try {
      final data = await rootBundle.load(logoAssetPath);
      var bytes = data.buffer.asUint8List();
      try {
        // The mark prints at 4.2pt. Embedding the full-size logo made every
        // PDF about 1.8 MB and slow to save, open and share.
        bytes = await ShopPrintImages.shrink(bytes, 128);
      } catch (_) {
        // Keep the original picture.
      }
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

  /// One row: label-sized logo beside the small visit line.
  static pw.Widget _markRow() {
    final image = _logoImage;
    const mark = labelFontSize;
    return pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        if (image != null) ...[
          pw.SizedBox(
            width: mark,
            height: mark,
            child: pw.Image(
              image,
              width: mark,
              height: mark,
              fit: pw.BoxFit.contain,
            ),
          ),
          pw.SizedBox(width: 1.8),
        ],
        pw.Text(
          visitLine,
          style: const pw.TextStyle(
            fontSize: labelFontSize,
            color: PdfColors.grey600,
          ),
        ),
      ],
    );
  }

  /// Bottom-right logo + visit line on one row.
  static pw.Widget build({double logoHeight = defaultLogoHeight}) {
    // logoHeight is kept so existing callers compile. The mark always uses
    // the visit-line size so the logo matches the label.
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 2.4),
      child: pw.Container(
        width: double.infinity,
        alignment: pw.Alignment.centerRight,
        child: _markRow(),
      ),
    );
  }

  /// Small top-right logo + visit line on one row.
  static pw.Widget topRightMark({double logoHeight = headerLogoHeight}) {
    return _markRow();
  }

  /// Places [topRightMark] above an existing MultiPage header.
  static pw.Widget withTopRightMark(
    pw.Widget header, {
    double logoHeight = headerLogoHeight,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: topRightMark(logoHeight: logoHeight),
        ),
        pw.SizedBox(height: 6),
        header,
      ],
    );
  }

  /// Appends branding under an existing MultiPage footer (page numbers, etc.).
  static pw.Widget below(
    pw.Widget existing, {
    double logoHeight = defaultLogoHeight,
  }) {
    return pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        existing,
        build(logoHeight: logoHeight),
      ],
    );
  }

  /// Latin-1-safe website line for ESC/POS thermal receipts (no logo).
  static String get thermalVisitLine => receiptLine;
}
