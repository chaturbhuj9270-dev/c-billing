import 'dart:convert';
import 'dart:typed_data';

import 'package:intl/intl.dart';

import 'package:c_billing/core/printing/report_layout.dart';
import 'package:c_billing/features/shop/domain/entities/shop.dart';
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
    Shop? shop,
  }) async {
    final safeTitle = table.title
        .replaceAll(RegExp(r'[^\w\s-]'), '')
        .replaceAll(' ', '_');
    final base = '${safeTitle}_${_stamp.format(DateTime.now())}';

    switch (format) {
      case UnifiedExportFormat.pdf:
        final bytes = await _toPdf(table, shop);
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

  Future<Uint8List> _toPdf(UnifiedReportTable table, Shop? shop) async {
    final hasSerial = table.headers.first == 'Sr';
    final bytes = await ReportLayout.tableReport(
      title: table.title,
      description: table.filterDescription,
      shop: shop,
      headers: table.headers,
      rows: table.rows,
      stats: _stats(table.summaryLine),
      totals: {
        for (final (i, header) in table.headers.indexed)
          i: ?table.totals[header],
      },
      rowKind: hasSerial ? _rowKind : null,
      landscape: table.headers.length > 7,
    );
    if (bytes.isEmpty ||
        bytes.length < 4 ||
        String.fromCharCodes(bytes.take(4)) != '%PDF') {
      throw Exception('PDF generation produced an invalid file');
    }
    return bytes;
  }

  /// "Bills: 4 | Total: Rs 100.00" as separate figures.
  static List<ReportStat> _stats(String? summary) {
    final stats = <ReportStat>[];
    for (final part in (summary ?? '').split(' | ')) {
      final colon = part.indexOf(': ');
      if (colon < 1) continue;
      final value = part.substring(colon + 2).trim();
      stats.add(
        ReportStat(
          part.substring(0, colon).trim(),
          value.startsWith('Rs ')
              ? 'Rs. ${ReportLayout.figure(value)}'
              : value,
        ),
      );
    }
    return stats;
  }

  /// Rows without a serial number are the summary block that some reports
  /// (expenses) add below their records.
  static ReportRowKind _rowKind(List<String> row) {
    if (row.first.isNotEmpty) return ReportRowKind.normal;
    if (row.every((cell) => cell.isEmpty)) return ReportRowKind.spacer;
    if (row.last.isEmpty) return ReportRowKind.heading;
    return row.any((cell) => cell.startsWith('TOTAL'))
        ? ReportRowKind.total
        : ReportRowKind.normal;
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
