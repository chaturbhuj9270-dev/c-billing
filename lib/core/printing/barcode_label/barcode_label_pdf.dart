import 'dart:typed_data';

import 'package:flutter/material.dart' show FontWeight;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../services/barcode_service.dart';
import '../indic_pdf_text.dart';
import 'barcode_label_layout.dart';
import 'barcode_label_models.dart';

/// Builds barcode label PDFs for the Normal printer (labels in a grid on A4
/// sheets) and the Barcode printer (one page per label, exact label size).
/// Feature: barcode-labels.
class BarcodeLabelPdf {
  BarcodeLabelPdf._();

  static const int maxCopies = 1000;
  static const double _mm = PdfPageFormat.mm;

  /// One label as a PDF widget, exactly [LabelLayout.widthMm] x heightMm.
  ///
  /// When [indic] is warmed, Devanagari product/company lines render as PNGs
  /// (same path as bill/report PDFs) instead of Helvetica □□□.
  static pw.Widget buildLabel(
    LabelLayout l,
    LabelContent c, {
    bool border = false,
    IndicPdfTextCache? indic,
  }) {
    final barcode = BarcodeService.instance.getBarcodeRenderer(c.format);

    pw.Widget pdfLine(
      LabelLine line, {
      pw.TextAlign align = pw.TextAlign.left,
    }) {
      final style = pw.TextStyle(
        fontSize: line.pt,
        height: 1.2,
        fontWeight: line.bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      );
      if (indic != null) {
        return indic.text(
          line.text,
          maxLines: line.maxLines,
          textAlign: align,
          style: style,
        );
      }
      return pw.Text(
        line.text,
        maxLines: line.maxLines,
        textAlign: align,
        style: style,
      );
    }

    pw.Widget pdfNameRow() {
      if (l.nameLine == null) return pw.SizedBox();
      if (l.companyBeside == null) {
        return pdfLine(l.nameLine!);
      }
      return pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Flexible(child: pdfLine(l.nameLine!)),
          pdfLine(LabelLine(' - ', l.nameLine!.pt)),
          pw.Flexible(child: pdfLine(l.companyBeside!)),
        ],
      );
    }

    final texts = pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        for (final line in l.lines)
          if (l.nameLine != null && line.text == l.nameLine!.text)
            pdfNameRow()
          else
            pdfLine(line, align: pw.TextAlign.center),
      ],
    );

    final pw.Widget body;
    if (l.isQr) {
      final qr = pw.BarcodeWidget(
        barcode: barcode,
        data: c.code,
        width: l.qrSizeMm * _mm,
        height: l.qrSizeMm * _mm,
        drawText: false,
      );
      body = l.qrLeft
          ? pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                qr,
                pw.SizedBox(width: 1.5 * _mm),
                pw.Expanded(child: pw.Center(child: texts)),
              ],
            )
          : pw.Column(
              children: [
                pw.Expanded(child: pw.Center(child: texts)),
                pw.SizedBox(height: 1 * _mm),
                qr,
              ],
            );
    } else {
      pw.Widget footerCell(String? text, pw.TextAlign align) {
        if (text == null || text.isEmpty) return pw.SizedBox();
        return pdfLine(LabelLine(text, l.footerPt), align: align);
      }

      final bars = pw.BarcodeWidget(
        barcode: barcode,
        data: c.code,
        width: l.barcodeWidthMm * _mm,
        height: l.barcodeHeightMm * _mm,
        drawText: false,
      );

      pw.Widget expiryBlock() {
        if (l.expiryValue == null) {
          return pw.SizedBox();
        }
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            if (l.expiryCaption != null)
              footerCell(l.expiryCaption, pw.TextAlign.right),
            if (l.expiryValue != null)
              pdfLine(
                LabelLine(l.expiryValue!, l.footerPt, bold: true),
                align: pw.TextAlign.right,
              ),
          ],
        );
      }

      pw.Widget identityRow() {
        return pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(flex: 70, child: pdfNameRow()),
            pw.SizedBox(width: 0.6 * _mm),
            pw.Expanded(
              flex: 30,
              child: l.codeLocationText == null
                  ? pw.SizedBox()
                  : pdfLine(
                      LabelLine(
                        l.codeLocationText!,
                        l.nameLine?.pt ?? l.footerPt,
                        bold: true,
                        maxLines: 2,
                      ),
                      align: pw.TextAlign.right,
                    ),
            ),
          ],
        );
      }

      final leftBars = pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          bars,
          if (l.showCodeText)
            pw.Text(
              c.code,
              textAlign: pw.TextAlign.center,
              maxLines: 1,
              style: pw.TextStyle(fontSize: l.codeTextPt, height: 1.15),
            ),
        ],
      );

      body = pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          if (l.shopLine != null) pdfLine(l.shopLine!),
          identityRow(),
          pw.Expanded(
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Expanded(
                  flex: 70,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                    children: [
                      for (final d in l.detailLines) pdfLine(d),
                      pw.Spacer(),
                      leftBars,
                    ],
                  ),
                ),
                pw.SizedBox(width: 0.6 * _mm),
                pw.Expanded(
                  flex: 30,
                  child: pw.Center(
                    child: pw.Column(
                      mainAxisSize: pw.MainAxisSize.min,
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        if (l.priceLine != null)
                          pdfLine(l.priceLine!, align: pw.TextAlign.right),
                        if (l.priceLine != null && l.expiryValue != null)
                          pw.SizedBox(height: 0.8 * _mm),
                        expiryBlock(),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return pw.SizedBox(
      width: l.widthMm * _mm,
      height: l.heightMm * _mm,
      child: pw.ClipRect(
        child: pw.Container(
          padding: pw.EdgeInsets.all(l.padMm * _mm),
          decoration: border
              ? pw.BoxDecoration(
                  border: pw.Border.all(width: 0.6, color: PdfColors.black),
                )
              : null,
          child: body,
        ),
      ),
    );
  }

  /// Warm [IndicPdfTextCache] for every label line that may contain Devanagari.
  static Future<IndicPdfTextCache> warmIndic(LabelLayout layout) async {
    final sizes = <double>{
      for (final line in layout.lines) line.pt,
      if (layout.companyBeside != null) layout.companyBeside!.pt,
      if (layout.nameLine != null) layout.nameLine!.pt,
      if (layout.footerPt > 0) layout.footerPt,
    };
    final cache = IndicPdfTextCache();
    await cache.warm(
      [
        ...layout.lines.map((l) => l.text),
        if (layout.companyBeside != null) layout.companyBeside!.text,
        if (layout.codeLocationText != null) layout.codeLocationText!,
      ],
      fontSizes: sizes,
      fontWeights: const [FontWeight.w400, FontWeight.w700],
    );
    return cache;
  }

  /// PDF for [copies] labels for the configured printer type.
  /// `label` -> one page per label at the exact label size;
  /// anything else -> labels in a grid on A4 sheets.
  static Future<Uint8List> build({
    required BarcodeLabelSettings settings,
    required LabelContent content,
    required int copies,
  }) async {
    final count = copies.clamp(1, maxCopies);
    final layout = computeLabelLayout(
      widthMm: settings.widthMm,
      heightMm: settings.heightMm,
      content: content,
    );
    // Warm before Document.save so page builders can use sync PNG widgets.
    final indic = await warmIndic(layout);
    final doc = pw.Document();

    if (settings.printerType == BarcodePrinterType.label) {
      final format = PdfPageFormat(
        settings.widthMm * _mm,
        settings.heightMm * _mm,
        marginAll: 0,
      );
      for (var i = 0; i < count; i++) {
        doc.addPage(
          pw.Page(
            pageFormat: format,
            margin: pw.EdgeInsets.zero,
            build: (_) {
              // Capture cache inside build (same pattern as PdfBillService).
              final cache = indic;
              return buildLabel(layout, content, border: false, indic: cache);
            },
          ),
        );
      }
      return doc.save();
    }

    final grid = computeSheetGrid(
      labelWidthMm: settings.widthMm,
      labelHeightMm: settings.heightMm,
    );
    for (var start = 0; start < count; start += grid.perPage) {
      final onPage = (count - start).clamp(1, grid.perPage);
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.all(grid.marginMm * _mm),
          build: (_) {
            final cache = indic;
            final rows = <pw.Widget>[];
            for (var r = 0; r * grid.cols < onPage; r++) {
              final cells = <pw.Widget>[];
              for (
                var c = 0;
                c < grid.cols && r * grid.cols + c < onPage;
                c++
              ) {
                if (c > 0) cells.add(pw.SizedBox(width: grid.gapMm * _mm));
                cells.add(
                  buildLabel(
                    layout,
                    content,
                    border: settings.cutBorder,
                    indic: cache,
                  ),
                );
              }
              if (r > 0) rows.add(pw.SizedBox(height: grid.gapMm * _mm));
              rows.add(pw.Row(children: cells));
            }
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: rows,
            );
          },
        ),
      );
    }
    return doc.save();
  }
}
