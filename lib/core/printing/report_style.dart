import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'report_branding_footer.dart';
import 'shop_print_images.dart';

/// The black and white look of every report PDF: Inter letters, a large title
/// over a thick line, the main figure in a black box, and the website with the
/// page number at the bottom. Feature: reports.
///
/// Bills, quotations and receipts have their own look and do not use this.
class ReportStyle {
  ReportStyle._(this.theme, this._titleFont, this._mark);

  static const PdfColor ink = PdfColors.black;
  static const PdfColor muted = PdfColor.fromInt(0xFF4F4F4F);
  static const PdfColor line = PdfColor.fromInt(0xFFBDBDBD);
  static const PdfColor shade = PdfColor.fromInt(0xFFF1F1F1);

  static const double side = 42;
  static const pw.EdgeInsets margin = pw.EdgeInsets.fromLTRB(
    side,
    36,
    side,
    26,
  );

  static const double titleSize = 30;
  static const double shopSize = 12;
  static const double smallSize = 9;

  static const String _dir = 'assets/fonts/ui/Inter';
  static ByteData? _regular;
  static ByteData? _bold;
  static ByteData? _extraBold;
  static Uint8List? _markBytes;

  /// Null when the font cannot be read; the report then prints in Helvetica.
  final pw.ThemeData? theme;
  final pw.Font? _titleFont;
  final pw.ImageProvider? _mark;

  static Future<ReportStyle> load() async {
    pw.ThemeData? theme;
    pw.Font? titleFont;
    try {
      _regular ??= await rootBundle.load('$_dir/Inter-400.ttf');
      _bold ??= await rootBundle.load('$_dir/Inter-700.ttf');
      _extraBold ??= await rootBundle.load('$_dir/Inter-800.ttf');
      theme = pw.ThemeData.withFont(
        base: pw.Font.ttf(_regular!),
        bold: pw.Font.ttf(_bold!),
      );
      titleFont = pw.Font.ttf(_extraBold!);
    } catch (e) {
      debugPrint('[ReportStyle] using Helvetica: $e');
    }
    try {
      _markBytes ??= await _greyMark();
    } catch (e) {
      debugPrint('[ReportStyle] footer logo skipped: $e');
    }
    final mark = _markBytes;
    return ReportStyle._(
      theme,
      titleFont,
      mark == null ? null : pw.MemoryImage(mark),
    );
  }

  /// The app logo without colour on a black square, small enough for print.
  static Future<Uint8List> _greyMark() async {
    const side = 96.0;
    final data = await rootBundle.load(ReportBrandingFooter.logoAssetPath);
    final small = await ShopPrintImages.shrink(data.buffer.asUint8List(), 96);
    final codec = await ui.instantiateImageCodec(small);
    final logo = (await codec.getNextFrame()).image;
    final recorder = ui.PictureRecorder();
    const box = ui.Rect.fromLTWH(0, 0, side, side);
    ui.Canvas(recorder)
      ..clipRRect(ui.RRect.fromRectAndRadius(box, const ui.Radius.circular(20)))
      ..drawRect(box, ui.Paint())
      ..drawImageRect(
        logo,
        ui.Rect.fromLTWH(0, 0, logo.width * 1.0, logo.height * 1.0),
        box,
        ui.Paint()
          ..filterQuality = ui.FilterQuality.high
          ..colorFilter = const ui.ColorFilter.matrix([
            0.33, 0.59, 0.11, 0, 0, //
            0.33, 0.59, 0.11, 0, 0,
            0.33, 0.59, 0.11, 0, 0,
            0, 0, 0, 1, 0,
          ]),
      );
    final picture = await recorder.endRecording().toImage(96, 96);
    final png = await picture.toByteData(format: ui.ImageByteFormat.png);
    logo.dispose();
    picture.dispose();
    return png!.buffer.asUint8List();
  }

  /// "Rs. 500.00" as "₹500.00" when the letters of this report have the sign.
  String withRupee(String text) => theme == null
      ? text
      : text.replaceAllMapped(RegExp(r'\bRs\.? ?(?=-?\d)'), (_) => '₹');

  /// Style of the large report title.
  pw.TextStyle titleStyle(double size) => pw.TextStyle(
    font: _titleFont,
    fontBold: _titleFont,
    fontSize: size,
    fontWeight: pw.FontWeight.bold,
    letterSpacing: _titleFont == null ? 0 : -size * 0.03,
    color: ink,
  );

  /// Top of page 1: [left] (shop name and title), [right] (period and date)
  /// and the thick line.
  static pw.Widget firstHeader({
    required pw.Widget left,
    required pw.Widget right,
  }) => pw.Container(
    padding: const pw.EdgeInsets.only(bottom: 10),
    margin: const pw.EdgeInsets.only(bottom: 10),
    decoration: const pw.BoxDecoration(
      border: pw.Border(bottom: pw.BorderSide(color: ink, width: 3)),
    ),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: [
        pw.Expanded(flex: 7, child: left),
        pw.SizedBox(width: 16),
        pw.Expanded(flex: 4, child: right),
      ],
    ),
  );

  /// Website on the left, page number on the right. [note] is a short line
  /// in between.
  pw.Widget footer(int page, int pages, {pw.Widget? note}) {
    const style = pw.TextStyle(fontSize: smallSize, color: muted);
    final mark = _mark;
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 10),
      padding: const pw.EdgeInsets.only(top: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: ink, width: 0.7)),
      ),
      child: pw.Row(
        children: [
          if (mark != null) ...[
            pw.SizedBox(width: 15, height: 15, child: pw.Image(mark)),
            pw.SizedBox(width: 6),
          ],
          pw.Text(ReportBrandingFooter.visitLine, style: style),
          pw.SizedBox(width: 12),
          pw.Expanded(child: note ?? pw.SizedBox()),
          pw.SizedBox(width: 12),
          pw.Text('Page $page of $pages', style: style),
        ],
      ),
    );
  }
}
