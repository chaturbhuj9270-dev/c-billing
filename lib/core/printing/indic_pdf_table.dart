import 'package:flutter/material.dart' show FontWeight;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'indic_pdf_text.dart';

/// Shared Devanagari-safe PDF table builder for report generators.
///
/// Prefer this over [pw.TableHelper.fromTextArray] whenever cells may contain
/// Gboard Marathi/Hindi names — Helvetica has no Devanagari glyphs (□□□).
///
/// Pattern (same as billing [IndicPdfTextCache]):
/// 1. [warm] every free-text cell (and optional chrome) before [pw.Document.save]
/// 2. [fromTextArray] builds cells via [IndicPdfTextCache.text]
class IndicPdfTable {
  IndicPdfTable._();

  /// Helvetica-safe punctuation. Keeps Devanagari so [IndicPdfTextCache] can
  /// render those cells as images instead of □□□.
  static String pdfSafe(String input) {
    final cleaned = input
        .replaceAll('₹', 'Rs ')
        .replaceAll('·', '-')
        .replaceAll('–', '-')
        .replaceAll('—', '-')
        .replaceAll('…', '...');
    if (IndicPdfText.needsImage(cleaned)) {
      return cleaned.replaceAll(
        RegExp(r'[^\x09\x0A\x0D\x20-\x7E\u0900-\u097F]'),
        '',
      );
    }
    return cleaned.replaceAll(RegExp(r'[^\x09\x0A\x0D\x20-\x7E]'), '');
  }

  /// Pre-render every unique Devanagari string across [rows] (+ [extraTexts]).
  static Future<IndicPdfTextCache> warm(
    Iterable<Iterable<String>> rows, {
    Iterable<String> extraTexts = const [],
    double headerFontSize = 8,
    double cellFontSize = 7,
    Iterable<double>? fontSizes,
    Iterable<FontWeight>? fontWeights,
  }) async {
    final extras = [for (final t in extraTexts) pdfSafe(t)];
    final rowTexts = <String>[
      for (final row in rows)
        for (final cell in row) pdfSafe(cell),
    ];
    final cache = IndicPdfTextCache();
    final chromeSizes = <double>{
      ...(fontSizes ?? const <double>[]),
      headerFontSize,
      cellFontSize,
    };
    final weights = fontWeights ?? const [FontWeight.w400, FontWeight.w700];
    // Titles and other chrome can paint at any requested size or weight.
    await cache.warm(
      extras,
      fontSizes: chromeSizes,
      fontWeights: weights,
    );
    // Table headers are bold and body cells are regular. Warming only the
    // two table sizes keeps the PNG for each label, size, and weight the same
    // while skipping chrome sizes that table cells never paint.
    await cache.warm(
      rowTexts,
      fontSizes: {headerFontSize, cellFontSize},
      fontWeights: weights,
    );
    return cache;
  }

  /// Drop-in for [pw.TableHelper.fromTextArray] with Indic-aware cells.
  ///
  /// When [headers] is null, the first row of [data] is treated as the header
  /// (same contract as the pdf package helper).
  static pw.Widget fromTextArray({
    required IndicPdfTextCache cache,
    List<String>? headers,
    required List<List<String>> data,
    pw.TextStyle? headerStyle,
    pw.TextStyle? cellStyle,
    pw.BoxDecoration? headerDecoration,
    pw.BoxDecoration? oddRowDecoration,
    Map<int, pw.TableColumnWidth>? columnWidths,
    Map<int, pw.Alignment>? cellAlignments,
    pw.Alignment cellAlignment = pw.Alignment.centerLeft,
    pw.EdgeInsets cellPadding = const pw.EdgeInsets.all(5),
    double? cellHeight,
    pw.TableBorder? border,
    pw.BoxDecoration Function(int col, String value, int rowNum)?
        cellDecoration,
  }) {
    final hdrStyle = headerStyle ??
        pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold);
    final bodyStyle = cellStyle ?? const pw.TextStyle(fontSize: 7);

    late final List<String> headerRow;
    late final List<List<String>> bodyRows;
    if (headers != null) {
      headerRow = headers.map(pdfSafe).toList(growable: false);
      bodyRows = [
        for (final row in data)
          [for (final c in row) pdfSafe(c)],
      ];
    } else if (data.isNotEmpty) {
      headerRow = data.first.map(pdfSafe).toList(growable: false);
      bodyRows = [
        for (final row in data.skip(1))
          [for (final c in row) pdfSafe(c)],
      ];
    } else {
      return pw.SizedBox();
    }

    final colCount = headerRow.length;

    pw.Widget cell(
      String text, {
      required pw.TextStyle style,
      required int col,
      required int rowNum,
      bool header = false,
    }) {
      final align = cellAlignments?[col] ?? cellAlignment;
      final textAlign = align.x > 0.3
          ? pw.TextAlign.right
          : align.x < -0.3
              ? pw.TextAlign.left
              : pw.TextAlign.center;
      final child = pw.Padding(
        padding: cellPadding,
        child: cache.text(
          text,
          style: style,
          textAlign: textAlign,
          asciiSafe: pdfSafe,
        ),
      );
      final boxed = cellHeight == null
          ? child
          : pw.SizedBox(height: cellHeight, child: child);
      final deco = header
          ? headerDecoration
          : (cellDecoration?.call(col, text, rowNum) ??
              (oddRowDecoration != null && rowNum.isOdd
                  ? oddRowDecoration
                  : null));
      return pw.Container(
        alignment: align,
        decoration: deco,
        child: boxed,
      );
    }

    return pw.Table(
      border: border ??
          pw.TableBorder.all(color: PdfColors.grey400, width: 0.4),
      columnWidths: columnWidths,
      children: [
        pw.TableRow(
          children: [
            for (var c = 0; c < colCount; c++)
              cell(
                c < headerRow.length ? headerRow[c] : '',
                style: hdrStyle,
                col: c,
                rowNum: -1,
                header: true,
              ),
          ],
        ),
        for (var r = 0; r < bodyRows.length; r++)
          pw.TableRow(
            children: [
              for (var c = 0; c < colCount; c++)
                cell(
                  c < bodyRows[r].length ? bodyRows[r][c] : '',
                  style: bodyStyle,
                  col: c,
                  rowNum: r,
                ),
            ],
          ),
      ],
    );
  }
}
