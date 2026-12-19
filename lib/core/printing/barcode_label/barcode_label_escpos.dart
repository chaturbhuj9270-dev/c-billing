import 'dart:convert';

import '../../services/barcode_service.dart' show BarcodeFormat;
import '../formatters/esc_pos_bill_formatter.dart' show EscPosCommands;
import '../models/printer_models.dart';
import '../receipt_text_layout.dart';
import 'barcode_label_layout.dart';
import 'barcode_label_models.dart';

/// ESC/POS bytes for labels on a POS thermal receipt printer (58 / 80 mm).
/// The label size preset controls text size, barcode height and width.
/// Feature: barcode-labels.
class BarcodeLabelEscPos {
  BarcodeLabelEscPos._();

  /// Dots per mm on 203 dpi thermal heads.
  static const double dotsPerMm = 8;

  /// Modules of the symbol itself (no quiet zone).
  static int symbolModules(BarcodeFormat f, String data) {
    switch (f) {
      case BarcodeFormat.ean13:
      case BarcodeFormat.upcA:
        return 95;
      case BarcodeFormat.ean8:
        return 67;
      case BarcodeFormat.code128:
        return 11 * (data.length + 3) + 2;
      case BarcodeFormat.code39:
        return 16 * (data.length + 2);
      case BarcodeFormat.qrCode:
        return qrModulesFor(data.length);
    }
  }

  /// Module width (dots) that fits the paper, preferring wider modules for
  /// bigger label sizes. Returns 0 when even the narrowest module overflows.
  static int moduleWidth({
    required PosPaperSize paper,
    required LabelContent content,
    required double labelWidthMm,
  }) {
    final modules = symbolModules(content.format, content.code);
    final maxFit = paper.dotsPerLine ~/ modules;
    if (maxFit < 2) return 0;
    final desired = labelWidthMm >= 75 ? 4 : (labelWidthMm >= 45 ? 3 : 2);
    return desired < maxFit ? desired : maxFit;
  }

  /// False when the barcode cannot be printed on this paper width (e.g. a long
  /// Code 128 on 58 mm paper).
  static bool fitsPaper({
    required PosPaperSize paper,
    required LabelContent content,
  }) =>
      content.format == BarcodeFormat.qrCode ||
      moduleWidth(paper: paper, content: content, labelWidthMm: 0) > 0;

  static List<int> _enc(String s) {
    try {
      return latin1.encode(s);
    } catch (_) {
      return utf8.encode(s);
    }
  }

  static List<int> _line(String text) => [
    ..._enc(text),
    ...EscPosCommands.lineFeed,
  ];

  static List<int> _barcode(LabelContent c) {
    switch (c.format) {
      case BarcodeFormat.code128:
        // GS k 73 needs a code-set prefix ("{B" = Code set B) to print.
        final data = '{B${c.code}';
        return [0x1D, 0x6B, 73, data.length, ...data.codeUnits];
      case BarcodeFormat.code39:
        return EscPosCommands.printCode39(c.code);
      case BarcodeFormat.ean13:
        return EscPosCommands.printEAN13(c.code);
      case BarcodeFormat.ean8:
        return EscPosCommands.printEAN8(c.code);
      case BarcodeFormat.upcA:
        return EscPosCommands.printUPCA(c.code);
      case BarcodeFormat.qrCode:
        return const [];
    }
  }

  static List<int> build({
    required PosPaperSize paper,
    required LabelContent content,
    required LabelLayout layout,
    int copies = 1,
  }) {
    final cols = paper.charsPerLine;
    final out = <int>[
      ...EscPosCommands.init,
      ...EscPosCommands.setLineSpacing(26),
    ];
    final count = copies < 1 ? 1 : copies;
    final isQr = content.format == BarcodeFormat.qrCode;

    for (var i = 0; i < count; i++) {
      if (layout.stickerLayout) {
        _writeStickerEscPos(
          out: out,
          cols: cols,
          content: content,
          layout: layout,
          paper: paper,
        );
      } else {
        out.addAll(EscPosCommands.alignCenter);

        for (var li = 0; li < layout.lines.length; li++) {
          final line = layout.lines[li];
          final isName = li == 0 || (content.shopName != null && li == 1);
          final big = line.bold && line.pt >= 9;
          if (line.bold) out.addAll(EscPosCommands.boldOn);
          if (big) out.addAll(EscPosCommands.textDoubleHeight);
          var text = line.text;
          if (layout.nameLine != null &&
              line.text == layout.nameLine!.text &&
              layout.companyBeside != null) {
            final company = layout.companyBeside!.text;
            final gap = cols - text.length - company.length;
            text = gap > 0 ? '$text${' ' * gap}$company' : '$text $company';
          }
          var wrapped = wrapReceiptText(text, cols);
          final maxLines = isName ? (line.maxLines < 3 ? 3 : line.maxLines) : 1;
          if (wrapped.length > maxLines) wrapped = wrapped.sublist(0, maxLines);
          for (final w in wrapped) {
            out.addAll(_line(w));
          }
          if (big) out.addAll(EscPosCommands.textNormal);
          if (line.bold) out.addAll(EscPosCommands.boldOff);
        }

        if (isQr) {
          final qrDots = layout.qrSizeMm * dotsPerMm;
          final target = qrDots < 96 ? 96.0 : qrDots;
          final cap = paper.dotsPerLine * 0.8;
          final area = target > cap ? cap : target;
          final modules = qrModulesFor(content.code.length) + 8;
          var size = (area / modules).floor();
          if (size < 3) size = 3;
          if (size > 8) size = 8;
          out.addAll(
            EscPosCommands.printQRCode(content.code, moduleSize: size),
          );
        }
      }

      out.addAll(EscPosCommands.feedLines(2));
      if (i < count - 1) {
        out.addAll(_line('- ' * (cols ~/ 2)));
        out.addAll(EscPosCommands.feedLines(1));
      }
    }

    out.addAll(EscPosCommands.alignLeft);
    out.addAll(EscPosCommands.feedLines(3));
    return out;
  }

  /// Thermal approximation of the sticker: shop, product, price, barcode,
  /// then expiry on the left and product code on the right. Character printers
  /// cannot place bars beside the price, so the price is printed above the
  /// barcode in the same prominent weight as the shop name.
  static void _writeStickerEscPos({
    required List<int> out,
    required int cols,
    required LabelContent content,
    required LabelLayout layout,
    required PosPaperSize paper,
  }) {
    void writeLine(String text, {bool bold = false, bool right = false}) {
      out.addAll(right ? EscPosCommands.alignRight : EscPosCommands.alignLeft);
      if (bold) out.addAll(EscPosCommands.boldOn);
      var wrapped = wrapReceiptText(text, cols);
      if (wrapped.length > 2) wrapped = wrapped.sublist(0, 2);
      for (final w in wrapped) {
        out.addAll(_line(w));
      }
      if (bold) out.addAll(EscPosCommands.boldOff);
    }

    // POS paper is character-based, so the 70/30 columns are approximated:
    // the shop name is the full-width header, product stays left, and price
    // with expiry stay on the right.
    if (layout.shopLine != null) {
      writeLine(layout.shopLine!.text, bold: true);
    }
    if (layout.nameLine != null) {
      final left = [
        layout.nameLine!.text,
        if (layout.companyBeside != null) layout.companyBeside!.text,
      ].join(' - ');
      final loc = layout.codeLocationText;
      if (loc == null || loc.isEmpty) {
        writeLine(left);
      } else {
        final gap = cols - left.length - loc.length;
        writeLine(gap > 0 ? '$left${' ' * gap}$loc' : '$left  $loc');
      }
    }
    if (layout.priceLine != null) {
      writeLine(layout.priceLine!.text, bold: true, right: true);
    }
    for (final d in layout.detailLines) {
      writeLine(d.text);
    }

    out.addAll(EscPosCommands.alignCenter);
    final height = (layout.barcodeHeightMm * dotsPerMm).round().clamp(40, 162);
    var module = moduleWidth(
      paper: paper,
      content: content,
      labelWidthMm: layout.widthMm,
    );
    if (module == 0) module = 2;
    out.addAll(EscPosCommands.setBarcodeHeight(height));
    out.addAll(EscPosCommands.setBarcodeWidth(module));
    out.addAll(EscPosCommands.setHRIPosition(layout.showCodeText ? 2 : 0));
    out.addAll(EscPosCommands.setHRIFont(1));
    out.addAll(_barcode(content));
    out.addAll(EscPosCommands.lineFeed);

    if (layout.expiryCaption != null) {
      writeLine(layout.expiryCaption!, right: true);
    }
    if (layout.expiryValue != null) {
      writeLine(layout.expiryValue!, bold: true, right: true);
    }
  }
}
