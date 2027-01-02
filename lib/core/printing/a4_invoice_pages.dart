import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'report_branding_footer.dart';

/// Page splitting for printed bills.
///
/// package:pdf paints NOTHING when the content of a single [pw.Page] is taller
/// than the paper, so a long bill came out as a blank page. Content that fits
/// keeps its one-page layout; longer content continues on more pages.
abstract final class A4InvoicePages {
  static const int _maxPages = 500;

  /// Whether [content] fits one page of [format] inside [margin].
  static bool fits(
    pw.Widget content, {
    required PdfPageFormat format,
    required pw.EdgeInsets margin,
    pw.ThemeData? theme,
  }) {
    final scratch = pw.Document().document;
    final page = PdfPage(scratch, pageFormat: format);
    final size = pw.Widget.measure(
      content,
      context: pw.Context(
        document: scratch,
        page: page,
        canvas: page.getGraphics(),
      ).inheritFromAll([theme ?? pw.ThemeData.base()]),
      constraints: pw.BoxConstraints(
        maxWidth: format.width - margin.horizontal,
      ),
    );
    return size.y <= format.height - margin.vertical;
  }

  /// Adds a bordered A4 invoice made of [sections] stacked top to bottom.
  ///
  /// On a long invoice the rows of any [pw.Table] section continue on the next
  /// page under a repeated header row; every other section stays in one piece.
  /// [sections] is called for each layout pass and must return new widgets.
  static void addFramed(
    pw.Document pdf, {
    required List<pw.Widget> Function() sections,
    required pw.BorderSide frame,
    required pw.EdgeInsets margin,
    pw.ThemeData? theme,
  }) {
    const format = PdfPageFormat.a4;

    pw.Widget onePage() => pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border(
              top: frame,
              bottom: frame,
              left: frame,
              right: frame,
            ),
          ),
          child: pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            children: sections(),
          ),
        ),
        ReportBrandingFooter.build(),
      ],
    );

    if (fits(onePage(), format: format, margin: margin, theme: theme)) {
      pdf.addPage(
        pw.Page(
          pageFormat: format,
          margin: margin,
          theme: theme,
          build: (context) =>
              pw.Align(alignment: pw.Alignment.topCenter, child: onePage()),
        ),
      );
      return;
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: format,
        margin: margin,
        theme: theme,
        maxPages: _maxPages,
        footer: (context) => ReportBrandingFooter.build(),
        build: (context) {
          final parts = _flatten(sections()).toList();
          return [
            for (var i = 0; i < parts.length; i++)
              _framedPart(
                parts[i],
                frame,
                first: i == 0,
                last: i == parts.length - 1,
              ),
          ];
        },
      ),
    );
  }

  /// A table can only continue on the next page when it is a direct child.
  static Iterable<pw.Widget> _flatten(List<pw.Widget> widgets) =>
      widgets.expand((w) => w is pw.Column ? _flatten(w.children) : [w]);

  static pw.Widget _framedPart(
    pw.Widget part,
    pw.BorderSide frame, {
    required bool first,
    required bool last,
  }) {
    if (part is! pw.Table) {
      return pw.Container(
        width: double.infinity,
        decoration: pw.BoxDecoration(
          border: pw.Border(
            left: frame,
            right: frame,
            top: first ? frame : pw.BorderSide.none,
            bottom: last ? frame : pw.BorderSide.none,
          ),
        ),
        child: part,
      );
    }
    final border = part.border;
    final line = border?.horizontalInside ?? pw.BorderSide.none;
    return pw.Table(
      border: pw.TableBorder(
        left: frame,
        right: frame,
        top: line,
        bottom: border?.bottom.style == pw.BorderStyle.none
            ? line
            : border?.bottom ?? line,
        horizontalInside: line,
        verticalInside: border?.verticalInside ?? pw.BorderSide.none,
      ),
      columnWidths: part.columnWidths,
      defaultColumnWidth: part.defaultColumnWidth,
      defaultVerticalAlignment: part.defaultVerticalAlignment,
      tableWidth: part.tableWidth,
      children: [
        for (final (i, row) in part.children.indexed)
          i == 0
              ? pw.TableRow(
                  repeat: true,
                  decoration: row.decoration,
                  verticalAlignment: row.verticalAlignment,
                  children: row.children,
                )
              : row,
      ],
    );
  }
}
