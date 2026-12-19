import 'dart:convert';

import '../../services/barcode_service.dart' show BarcodeFormat;
import 'barcode_label_layout.dart';
import 'barcode_label_models.dart';

/// TSPL commands for Bluetooth / USB barcode (label roll) printers such as
/// TSC, Xprinter, Munbyn, etc. Built from the same [LabelLayout] as the PDF so
/// every label size prints consistently. Feature: barcode-labels.
///
/// Note: TSPL built-in fonts are ASCII only; other characters print as '?'.
class BarcodeLabelTspl {
  BarcodeLabelTspl._();

  /// Built-in bitmap fonts: id -> (char width, char height) in dots.
  static const _fonts = <(String, int, int)>[
    ('1', 8, 12),
    ('2', 12, 20),
    ('3', 16, 24),
    ('4', 24, 32),
    ('5', 32, 48),
  ];

  static String sanitize(String s) {
    final buf = StringBuffer();
    for (final r in s.runes) {
      if (r == 0x22) {
        buf.write("'");
      } else if (r >= 0x20 && r < 0x7F) {
        buf.writeCharCode(r);
      } else {
        buf.write('?');
      }
    }
    return buf.toString();
  }

  static String _barcodeType(BarcodeFormat f) {
    switch (f) {
      case BarcodeFormat.code128:
        return '128';
      case BarcodeFormat.code39:
        return '39';
      case BarcodeFormat.ean13:
        return 'EAN13';
      case BarcodeFormat.ean8:
        return 'EAN8';
      case BarcodeFormat.upcA:
        return 'UPCA';
      case BarcodeFormat.qrCode:
        return 'QR';
    }
  }

  static int _modules(BarcodeFormat f, String data) {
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

  /// Picks the largest built-in font whose height fits [pt] points.
  static (String, int, int) fontFor(double pt, int dpi) {
    final wantDots = pt * ptToMm * dpi / 25.4;
    var best = _fonts.first;
    for (final f in _fonts) {
      if (f.$3 <= wantDots * 1.15) best = f;
    }
    return best;
  }

  /// TSPL program for [copies] labels, as ASCII bytes with CRLF line ends.
  static List<int> build({
    required double widthMm,
    required double heightMm,
    required double gapMm,
    required LabelContent content,
    required LabelLayout layout,
    int copies = 1,
    int dpi = 203,
  }) {
    double dots(double mm) => mm * dpi / 25.4;
    final padD = dots(layout.padMm).round();
    final innerW = dots(widthMm).round() - 2 * padD;
    final cmds = <String>[
      'SIZE ${widthMm.toStringAsFixed(1)} mm,${heightMm.toStringAsFixed(1)} mm',
      'GAP ${gapMm.toStringAsFixed(1)} mm,0 mm',
      'DIRECTION 1,0',
      'REFERENCE 0,0',
      'CODEPAGE 1252',
      'CLS',
    ];

    var y = padD;
    var textLeft = padD;
    var textW = innerW;
    final isQr = content.format == BarcodeFormat.qrCode;
    if (layout.stickerLayout) {
      _writeStickerTspl(
        cmds: cmds,
        dots: dots,
        padD: padD,
        innerW: innerW,
        content: content,
        layout: layout,
        dpi: dpi,
      );
      cmds.add('PRINT 1,${copies < 1 ? 1 : copies}');
      return ascii.encode('${cmds.join('\r\n')}\r\n');
    }

    if (isQr && layout.qrLeft) {
      final qrDots = dots(layout.qrSizeMm).round();
      final cell = _qrCell(qrDots, content.code);
      final side = (qrDots - cell * (qrModulesFor(content.code.length))) ~/ 2;
      cmds.add(
        'QRCODE $padD,${y + (side < 0 ? 0 : side)},M,$cell,A,0,"${sanitize(content.code)}"',
      );
      textLeft = padD + qrDots + dots(1.5).round();
      textW = innerW - qrDots - dots(1.5).round();
    }

    // Text lines (vertically centred in the free text area is approximated by
    // stacking from the top, which matches the PDF layout closely).
    for (var li = 0; li < layout.lines.length; li++) {
      final line = layout.lines[li];
      final font = fontFor(line.pt, dpi);
      final maxChars = textW ~/ font.$2;
      if (maxChars < 1) continue;
      var text = sanitize(line.text);
      if (layout.nameLine != null &&
          line.text == layout.nameLine!.text &&
          layout.companyBeside != null) {
        final company = sanitize(layout.companyBeside!.text);
        final nameMax = maxChars - company.length - 1;
        if (nameMax > 0 && text.length > nameMax) {
          text = text.substring(0, nameMax);
        }
        text = nameMax > 0 ? '$text $company' : company;
      }
      final chunks = <String>[];
      if (line.maxLines <= 1 || text.length <= maxChars) {
        chunks.add(text.length > maxChars ? text.substring(0, maxChars) : text);
      } else {
        var rest = text;
        while (rest.isNotEmpty && chunks.length < line.maxLines) {
          if (rest.length <= maxChars) {
            chunks.add(rest);
            rest = '';
          } else {
            var cut = rest.lastIndexOf(' ', maxChars);
            if (cut <= 0) cut = maxChars;
            chunks.add(rest.substring(0, cut).trim());
            rest = rest.substring(cut).trim();
          }
        }
      }
      for (final chunk in chunks) {
        final x = textLeft + (textW - chunk.length * font.$2) ~/ 2;
        cmds.add(
          'TEXT ${x < textLeft ? textLeft : x},$y,"${font.$1}",0,1,1,"$chunk"',
        );
        y += (font.$3 * 1.15).round();
      }
    }

    if (isQr && !layout.qrLeft) {
      final qrDots = dots(layout.qrSizeMm).round();
      final cell = _qrCell(qrDots, content.code);
      final used = cell * qrModulesFor(content.code.length);
      final x = padD + (innerW - used) ~/ 2;
      final bottom = dots(heightMm).round() - padD - used;
      cmds.add(
        'QRCODE ${x < padD ? padD : x},${bottom > y ? bottom : y},M,$cell,A,0,"${sanitize(content.code)}"',
      );
    } else if (!isQr) {
      final modules = _modules(content.format, content.code);
      var narrow = innerW ~/ modules;
      if (narrow < 1) narrow = 1;
      if (narrow > 4) narrow = 4;
      final width = modules * narrow;
      final x = padD + (innerW - width) ~/ 2;
      final barH = dots(layout.barcodeHeightMm).round();
      final humanTextDots = layout.showCodeText ? 24 : 0;
      final bottom = dots(heightMm).round() - padD - barH - humanTextDots;
      final wide = content.format == BarcodeFormat.code39
          ? narrow * 3
          : narrow * 2;
      cmds.add(
        'BARCODE ${x < padD ? padD : x},${bottom > y ? bottom : y},"${_barcodeType(content.format)}",$barH,${layout.showCodeText ? 1 : 0},0,$narrow,$wide,"${sanitize(content.code)}"',
      );
    }

    cmds.add('PRINT 1,${copies < 1 ? 1 : copies}');
    return ascii.encode('${cmds.join('\r\n')}\r\n');
  }

  static void _writeStickerTspl({
    required List<String> cmds,
    required double Function(double mm) dots,
    required int padD,
    required int innerW,
    required LabelContent content,
    required LabelLayout layout,
    required int dpi,
  }) {
    var y = padD;
    final leftW = (innerW * 0.70).round();
    final rightX = padD + leftW + dots(0.6).round();
    final bodyBottom = padD + dots(layout.innerHeightMm).round();

    void writeCol(LabelLine line, int colW) {
      final font = fontFor(line.pt, dpi);
      final maxChars = colW ~/ font.$2;
      if (maxChars < 1) return;
      var text = sanitize(line.text);
      final chunks = <String>[];
      while (text.isNotEmpty && chunks.length < line.maxLines) {
        if (text.length <= maxChars) {
          chunks.add(text);
          text = '';
        } else {
          var cut = text.lastIndexOf(' ', maxChars);
          if (cut <= 0) cut = maxChars;
          chunks.add(text.substring(0, cut).trim());
          text = text.substring(cut).trim();
        }
      }
      for (final chunk in chunks) {
        cmds.add('TEXT $padD,$y,"${font.$1}",0,1,1,"$chunk"');
        y += (font.$3 * 1.15).round();
      }
    }

    // Shop name is the merged header across the full label width.
    if (layout.shopLine != null) writeCol(layout.shopLine!, innerW);

    if (layout.nameLine != null) {
      final company = layout.companyBeside?.text;
      final combined = company == null || company.isEmpty
          ? layout.nameLine!.text
          : '${layout.nameLine!.text} - $company';
      final loc = layout.codeLocationText;
      final nameFont = fontFor(layout.nameLine!.pt, dpi);
      final locText = loc == null ? '' : sanitize(loc);
      final rowY = y;
      writeCol(
        LabelLine(
          combined,
          layout.nameLine!.pt,
          maxLines: layout.nameLine!.maxLines,
        ),
        leftW,
      );
      if (locText.isNotEmpty) {
        var shown = locText;
        final rightW = innerW - leftW;
        final maxLoc = rightW ~/ nameFont.$2;
        if (maxLoc > 0 && shown.length > maxLoc) {
          shown = shown.substring(shown.length - maxLoc);
        }
        final x = padD + innerW - shown.length * nameFont.$2;
        cmds.add(
          'TEXT ${x < rightX ? rightX : x},$rowY,"${nameFont.$1}",0,1,1,"$shown"',
        );
      }
    }
    for (final d in layout.detailLines) {
      writeCol(d, leftW);
    }

    y += dots(0.4).round();
    final modules = _modules(content.format, content.code);
    final barArea = dots(layout.barcodeWidthMm).round();
    var narrow = barArea ~/ modules;
    if (narrow < 1) narrow = 1;
    if (narrow > 8) narrow = 8;
    final barH = dots(layout.barcodeHeightMm).round();
    final wide = content.format == BarcodeFormat.code39
        ? narrow * 3
        : narrow * 2;
    cmds.add(
      'BARCODE $padD,$y,"${_barcodeType(content.format)}",$barH,0,0,$narrow,$wide,"${sanitize(content.code)}"',
    );

    final priceFont = layout.priceLine == null
        ? null
        : fontFor(layout.priceLine!.pt, dpi);
    final footerFont = fontFor(
      layout.footerPt > 0 ? layout.footerPt : minLabelPt,
      dpi,
    );
    var rightLines = 0;
    if (layout.priceLine != null) rightLines += 1;
    if (layout.expiryCaption != null && layout.expiryCaption!.isNotEmpty) {
      rightLines += 1;
    }
    if (layout.expiryValue != null && layout.expiryValue!.isNotEmpty) {
      rightLines += 1;
    }
    final priceH = priceFont == null ? 0 : (priceFont.$3 * 1.15).round();
    final footerH = (footerFont.$3 * 1.15).round();
    final gapH = layout.priceLine != null && rightLines > 1
        ? dots(0.8).round()
        : 0;
    final blockH =
        priceH +
        gapH +
        (rightLines - (layout.priceLine != null ? 1 : 0)) * footerH;
    // Price and expiry centre in the column beside the barcode, under the
    // product-name row.
    final priceTop = y;
    final bodyH = bodyBottom - priceTop;
    var rightY = priceTop + ((bodyH - blockH) ~/ 2);
    if (rightY < priceTop) rightY = priceTop;

    void writeRight(String raw, int atY, (String, int, int) font) {
      var text = sanitize(raw);
      final maxChars = (innerW - leftW) ~/ font.$2;
      if (maxChars > 0 && text.length > maxChars) {
        text = text.substring(0, maxChars);
      }
      final x = padD + innerW - text.length * font.$2;
      cmds.add(
        'TEXT ${x < rightX ? rightX : x},$atY,"${font.$1}",0,1,1,"$text"',
      );
    }

    if (layout.priceLine != null && priceFont != null) {
      writeRight(layout.priceLine!.text, rightY, priceFont);
      rightY += priceH + gapH;
    }
    if (layout.expiryCaption != null && layout.expiryCaption!.isNotEmpty) {
      writeRight(layout.expiryCaption!, rightY, footerFont);
      rightY += footerH;
    }
    if (layout.expiryValue != null && layout.expiryValue!.isNotEmpty) {
      writeRight(layout.expiryValue!, rightY, footerFont);
    }

    y += barH + dots(0.3).round();
    if (layout.showCodeText) {
      final font = fontFor(layout.codeTextPt, dpi);
      var code = sanitize(content.code);
      final maxChars = leftW ~/ font.$2;
      if (maxChars > 0 && code.length > maxChars) {
        code = code.substring(0, maxChars);
      }
      final x = padD + ((leftW - code.length * font.$2) ~/ 2);
      cmds.add('TEXT ${x < padD ? padD : x},$y,"${font.$1}",0,1,1,"$code"');
    }
  }

  static int _qrCell(int sideDots, String data) {
    final cell = sideDots ~/ (qrModulesFor(data.length) + 2);
    if (cell < 2) return 2;
    if (cell > 10) return 10;
    return cell;
  }
}
