import 'dart:convert';
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:c_billing/core/printing/indic_pdf_text.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import '../../domain/models/unified_report_kind.dart';

class UnifiedReportExportResult {
  final Uint8List bytes;
  final String fileName;
  final UnifiedExportFormat format;

  const UnifiedReportExportResult({
    required this.bytes,
    required this.fileName,
    required this.format,
  });
}

/// Exports a [UnifiedReportTable] to PDF or Excel-compatible CSV.
class UnifiedReportExportService {
  UnifiedReportExportService._();
  static final UnifiedReportExportService instance =
      UnifiedReportExportService._();

  static final _stamp = DateFormat('yyyyMMdd_HHmm');

  Future<UnifiedReportExportResult> export({
    required UnifiedReportTable table,
    required UnifiedExportFormat format,
  }) async {
    final safeTitle = table.title
        .replaceAll(RegExp(r'[^\w\s-]'), '')
        .replaceAll(' ', '_');
    final base = '${safeTitle}_${_stamp.format(DateTime.now())}';

    switch (format) {
      case UnifiedExportFormat.pdf:
        final bytes = await _toPdf(table);
        return UnifiedReportExportResult(
          bytes: bytes,
          fileName: '$base.pdf',
          format: format,
        );
      case UnifiedExportFormat.excel:
        final bytes = _toExcelCsv(table);
        return UnifiedReportExportResult(
          bytes: bytes,
          fileName: '$base.csv',
          format: format,
        );
    }
  }

  /// Helvetica-safe punctuation. Keeps Devanagari (Marathi/Hindi from Gboard)
  /// so [IndicPdfTextCache] can render those cells as images instead of □□□.
  static String _pdfSafe(String input) {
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

  Future<Uint8List> _toPdf(UnifiedReportTable table) async {
    final now = DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.now());
    final headers = table.headers.map(_pdfSafe).toList();
    final rows =
        table.rows.map((r) => r.map(_pdfSafe).toList()).toList(growable: false);
    final summary = table.summaryLine == null
        ? null
        : _pdfSafe(table.summaryLine!);
    final filter = _pdfSafe(table.filterDescription);
    final title = _pdfSafe(table.title);

    final cache = IndicPdfTextCache();
    await cache.warm(
      [
        title,
        filter,
        ?summary,
        ...headers,
        for (final row in rows) ...row,
      ],
      fontSize: 8,
    );

    pw.Widget cell(
      String text, {
      bool header = false,
    }) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 2),
        child: cache.text(
          text,
          style: pw.TextStyle(
            fontSize: header ? 8 : 7,
            fontWeight: header ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
          asciiSafe: _pdfSafe,
        ),
      );
    }

    pw.TableRow tableRow(List<String> cols, {bool header = false}) {
      return pw.TableRow(
        decoration: header
            ? pw.BoxDecoration(
                color: PdfColor.fromInt(AppTheme.grey300.toARGB32()),
              )
            : null,
        children: [for (final c in cols) cell(c, header: header)],
      );
    }

    final pdf = pw.Document();
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(18),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Expanded(
                  child: cache.text(
                    title,
                    style: pw.TextStyle(
                      fontSize: 16,
                      fontWeight: pw.FontWeight.bold,
                    ),
                    asciiSafe: _pdfSafe,
                  ),
                ),
                pw.Text(now, style: const pw.TextStyle(fontSize: 10)),
              ],
            ),
            pw.SizedBox(height: 4),
            cache.text(
              filter,
              style: const pw.TextStyle(fontSize: 9),
              asciiSafe: _pdfSafe,
            ),
            pw.SizedBox(height: 6),
            pw.Divider(thickness: 1.2),
            pw.SizedBox(height: 6),
          ],
        ),
        footer: (context) => pw.Column(
          children: [
            pw.Divider(),
            pw.SizedBox(height: 4),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Page ${context.pageNumber} of ${context.pagesCount}',
                  style: const pw.TextStyle(fontSize: 8),
                ),
                if (summary != null && summary.isNotEmpty)
                  pw.Expanded(
                    child: cache.text(
                      summary,
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                      ),
                      textAlign: pw.TextAlign.right,
                      asciiSafe: _pdfSafe,
                    ),
                  ),
              ],
            ),
          ],
        ),
        build: (context) => [
          if (rows.isEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.all(24),
              child: pw.Center(
                child: pw.Text(
                  'No records for this selection.',
                  style: const pw.TextStyle(fontSize: 12),
                ),
              ),
            )
          else
            pw.Table(
              border: pw.TableBorder.all(
                color: PdfColors.grey400,
                width: 0.4,
              ),
              children: [
                tableRow(headers, header: true),
                for (final row in rows) tableRow(row),
              ],
            ),
        ],
      ),
    );

    final bytes = await pdf.save();
    if (bytes.isEmpty ||
        bytes.length < 4 ||
        String.fromCharCodes(bytes.take(4)) != '%PDF') {
      throw Exception('PDF generation produced an invalid file');
    }
    return bytes;
  }

  /// UTF-8 BOM CSV — opens cleanly in Excel / Google Sheets / Numbers.
  /// Keeps Marathi/Hindi characters (UTF-8); Excel needs the BOM.
  Uint8List _toExcelCsv(UnifiedReportTable table) {
    final buf = StringBuffer();
    buf.write('\uFEFF'); // BOM for Excel
    buf.writeln(_csvLine(table.headers));
    for (final row in table.rows) {
      buf.writeln(_csvLine(row));
    }
    if (table.summaryLine != null && table.summaryLine!.isNotEmpty) {
      buf.writeln();
      buf.writeln(_csvLine([table.summaryLine!]));
    }
    return Uint8List.fromList(utf8.encode(buf.toString()));
  }

  String _csvLine(List<String> cells) {
    return cells.map(_csvEscape).join(',');
  }

  String _csvEscape(String value) {
    final needsQuotes =
        value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r');
    final escaped = value.replaceAll('"', '""');
    return needsQuotes ? '"$escaped"' : escaped;
  }
}
