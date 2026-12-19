// Pure layout engine for barcode labels: given a label size and its content it
// decides font sizes, which lines fit and the barcode size. The PDF, Flutter
// preview, ESC/POS and TSPL renderers all consume the same [LabelLayout] so a
// label looks the same everywhere. Feature: barcode-labels.
import 'dart:math' as math;

import '../../services/barcode_service.dart' show BarcodeFormat;
import 'barcode_label_models.dart';

/// 1 typographic point in millimetres.
const double ptToMm = 25.4 / 72;

/// Minimum readable font size on a label.
const double minLabelPt = 4.5;

class LabelLine {
  final String text;
  final double pt;
  final bool bold;
  final int maxLines;
  const LabelLine(this.text, this.pt, {this.bold = false, this.maxLines = 1});

  double get heightMm => pt * ptToMm * 1.2 * maxLines;
}

class LabelLayout {
  final double widthMm;
  final double heightMm;
  final double padMm;
  final List<LabelLine> lines;

  final bool isQr;
  final double qrSizeMm;

  /// QR on the left with text on the right (wide labels); otherwise stacked.
  final bool qrLeft;

  final double barcodeWidthMm;
  final double barcodeHeightMm;
  final bool showCodeText;
  final double codeTextPt;

  /// True when the label is too narrow to print the barcode at a scannable
  /// size (pick a shorter format, e.g. EAN-8 / Code 128, or a bigger label).
  final bool barcodeTooNarrow;

  /// Linear-barcode stickers use the shop / product / barcode+price layout.
  final bool stickerLayout;

  /// Barcode on the left and price on the right (needs enough width).
  final bool sideBySide;

  final LabelLine? shopLine;
  final LabelLine? nameLine;

  /// Company name printed immediately after the product name.
  final LabelLine? companyBeside;
  final List<LabelLine> detailLines;
  final LabelLine? priceLine;
  final String? footerLeft;
  final String? footerRight;
  final double footerPt;
  final double barcodeColMm;
  final double priceColMm;
  final String? expiryCaption;
  final String? expiryValue;
  final String? batchLine;

  /// Product code and compartment, printed at the end of the product-name row.
  final String? productCode;
  final String? compartment;

  const LabelLayout({
    required this.widthMm,
    required this.heightMm,
    required this.padMm,
    required this.lines,
    required this.isQr,
    required this.qrSizeMm,
    required this.qrLeft,
    required this.barcodeWidthMm,
    required this.barcodeHeightMm,
    required this.showCodeText,
    required this.codeTextPt,
    required this.barcodeTooNarrow,
    this.stickerLayout = false,
    this.sideBySide = false,
    this.shopLine,
    this.nameLine,
    this.companyBeside,
    this.detailLines = const [],
    this.priceLine,
    this.footerLeft,
    this.footerRight,
    this.footerPt = 0,
    this.barcodeColMm = 0,
    this.priceColMm = 0,
    this.expiryCaption,
    this.expiryValue,
    this.batchLine,
    this.productCode,
    this.compartment,
  });

  double get innerWidthMm => widthMm - 2 * padMm;
  double get innerHeightMm => heightMm - 2 * padMm;

  /// `product code-compartment-batch` for the end of the product-name row,
  /// e.g. `3-AB1-B3`. Missing parts are omitted.
  String? get codeLocationText {
    final parts = <String>[
      if (productCode != null && productCode!.trim().isNotEmpty)
        productCode!.trim(),
      if (compartment != null && compartment!.trim().isNotEmpty)
        compartment!.trim(),
      if (batchLine != null && batchLine!.trim().isNotEmpty) batchLine!.trim(),
    ];
    if (parts.isEmpty) return null;
    return parts.join('-');
  }

  /// Height used by the text lines.
  double get textHeightMm => lines.fold(0.0, (s, l) => s + l.heightMm);

  double get footerHeightMm => (footerLeft != null || footerRight != null)
      ? footerPt * ptToMm * 1.25
      : 0;

  /// Sticker chrome: full-width shop header, product-name row, optional
  /// details and barcode digits. Price and expiry sit beside the barcode
  /// and do not add height here.
  double get stickerChromeMm {
    var h = 0.0;
    if (shopLine != null) h += shopLine!.heightMm;
    if (nameLine != null) h += nameLine!.heightMm;
    if (showCodeText) h += codeTextPt * ptToMm * 1.2;
    for (final d in detailLines) {
      h += d.heightMm;
    }
    return h;
  }
}

/// Approximate module count of a symbol including quiet zones.
double estimatedBarcodeModules(BarcodeFormat format, String data) {
  switch (format) {
    case BarcodeFormat.ean13:
    case BarcodeFormat.upcA:
      return 95 + 18;
    case BarcodeFormat.ean8:
      return 67 + 14;
    case BarcodeFormat.code128:
      return 11.0 * (data.length + 3) + 2 + 20;
    case BarcodeFormat.code39:
      return 16.0 * (data.length + 2) + 20;
    case BarcodeFormat.qrCode:
      return qrModulesFor(data.length) + 8.0;
  }
}

/// QR modules per side for byte-mode, error-correction M.
int qrModulesFor(int dataLength) {
  if (dataLength <= 14) return 21;
  if (dataLength <= 26) return 25;
  if (dataLength <= 42) return 29;
  if (dataLength <= 62) return 33;
  if (dataLength <= 84) return 37;
  if (dataLength <= 106) return 41;
  return 45;
}

/// Narrowest module that scans reliably on a typical reader.
const double minModuleMm = 0.25;

LabelLayout computeLabelLayout({
  required double widthMm,
  required double heightMm,
  required LabelContent content,
}) {
  final w = widthMm;
  final h = heightMm;
  final pad = (math.min(w, h) * 0.06).clamp(0.8, 3.0).toDouble();
  final innerW = w - 2 * pad;
  final innerH = h - 2 * pad;
  final isQr = content.format == BarcodeFormat.qrCode;

  if (isQr) {
    return _qrLabelLayout(
      w: w,
      h: h,
      pad: pad,
      innerW: innerW,
      innerH: innerH,
      content: content,
    );
  }
  return _stickerLabelLayout(
    w: w,
    h: h,
    pad: pad,
    innerW: innerW,
    innerH: innerH,
    content: content,
  );
}

LabelLayout _qrLabelLayout({
  required double w,
  required double h,
  required double pad,
  required double innerW,
  required double innerH,
  required LabelContent content,
}) {
  const gap = 1.0;
  double textW;
  double textH;
  var qrLeft = false;
  var qrSize = 0.0;

  final landscape = w / h >= 1.5;
  if (landscape) {
    qrLeft = true;
    qrSize = math.min(innerH, innerW * 0.45);
    textW = innerW - qrSize - 1.5;
    textH = innerH;
  } else {
    qrSize = math.min(innerW * 0.8, innerH * 0.5);
    textW = innerW;
    textH = innerH - qrSize - gap;
  }
  if (textH < 0) textH = 0;

  final shopH = content.shopName != null
      ? ((innerH * 0.18).clamp(minLabelPt, 11.0) * ptToMm * 1.2)
      : 0.0;
  textH = math.max(0, textH - shopH);

  final basePt = (innerH * 0.30).clamp(5.0, 14.0).toDouble();
  final maxNameLines = innerH >= 40 ? 3 : (innerH >= 20 ? 2 : 1);

  List<LabelLine>? tryFit(double scale, int drop, {bool allowClip = false}) {
    final namePt = math.max(minLabelPt, basePt * scale);
    final detailPt = math.max(minLabelPt, namePt * 0.82);
    final pricePt = math.max(minLabelPt, namePt * 1.15);

    final companyShort = labelCompanyShort(content.company);
    final companyW = companyShort == null
        ? 0.0
        : companyShort.length * namePt * ptToMm * 0.62 + 1.2;
    final nameW = math.max(8.0, textW - companyW);
    final avgCharMm = namePt * ptToMm * 0.58;
    final charsPerLine = math.max(1, (nameW / avgCharMm).floor());
    final neededNameLines = content.name.isEmpty
        ? 1
        : (content.name.length / charsPerLine).ceil();
    if (neededNameLines > maxNameLines && !allowClip) return null;
    final nameLines = neededNameLines.clamp(1, maxNameLines);

    final lines = <LabelLine>[
      if (content.shopName != null)
        LabelLine(
          content.shopName!,
          math.max(minLabelPt, namePt * 1.05),
          bold: true,
        ),
      LabelLine(content.name, namePt, bold: true, maxLines: nameLines),
      if (drop < 3 && content.attrs != null)
        LabelLine(content.attrs!, detailPt, maxLines: innerH >= 36 ? 2 : 1),
      if (drop < 2 && content.meta != null) LabelLine(content.meta!, detailPt),
      if (content.priceText != null)
        LabelLine(content.priceText!, pricePt, bold: true),
    ];
    final total = lines.fold(0.0, (s, l) => s + l.heightMm);
    return total <= textH + shopH + 1e-9 ? lines : null;
  }

  List<LabelLine>? picked;
  outer:
  for (var drop = 0; drop <= 3; drop++) {
    for (final scale in const [1.0, 0.9, 0.8, 0.7]) {
      picked = tryFit(scale, drop);
      if (picked != null) break outer;
    }
  }
  picked ??=
      tryFit(0.5, 3, allowClip: true) ??
      [LabelLine(content.name, minLabelPt, bold: true)];

  final qrCompany = labelCompanyShort(content.company);
  LabelLine? qrName;
  for (final line in picked) {
    if (line.text == content.name) {
      qrName = line;
      break;
    }
  }

  return LabelLayout(
    widthMm: w,
    heightMm: h,
    padMm: pad,
    lines: picked,
    isQr: true,
    qrSizeMm: qrSize,
    qrLeft: qrLeft,
    barcodeWidthMm: 0,
    barcodeHeightMm: 0,
    showCodeText: false,
    codeTextPt: 0,
    barcodeTooNarrow: false,
    nameLine: qrName,
    companyBeside: qrCompany == null || innerW < 28
        ? null
        : LabelLine(qrCompany, qrName?.pt ?? minLabelPt, bold: true),
  );
}

LabelLayout _stickerLabelLayout({
  required double w,
  required double h,
  required double pad,
  required double innerW,
  required double innerH,
  required LabelContent content,
}) {
  const gap = 0.6;
  final neededMm =
      estimatedBarcodeModules(content.format, content.code) * minModuleMm;
  // Shop name is a full-width header. The next row is product name - company
  // on the left and product code-compartment-batch on the right. Below that:
  // left 70% barcode, right 30% price / expiry, vertically centred.
  const sideBySide = true;
  final leftCol = innerW * 0.70;
  final priceCol = innerW * 0.30;
  final barcodeCol = math.max(8.0, leftCol - gap);

  LabelLine? shopLine;
  LabelLine? nameLine;
  LabelLine? companyBeside;
  var detailLines = <LabelLine>[];
  LabelLine? priceLine;
  var footerPt = minLabelPt;
  var barcodeH = 5.0;
  var showCodeText = false;
  var codeTextPt = minLabelPt;
  final companyName = content.company?.trim();

  bool fits(double scale, int drop, {bool allowClip = false}) {
    final namePt = math.max(
      minLabelPt,
      (innerH * 0.16).clamp(5.0, 9.0) * scale,
    );
    final shopPt = math.max(minLabelPt, namePt * 1.35);
    final detailPt = math.max(minLabelPt, namePt * 0.85);
    final pricePt = math.max(minLabelPt, namePt * 1.45);
    footerPt = math.max(minLabelPt, namePt * 0.9);

    // Product name stays in the left 70% column. Code, compartment and
    // batch sit in the same 30% column as the price.
    final companyW = companyName == null || companyName.isEmpty
        ? 0.0
        : companyName.length * namePt * ptToMm * 0.55 + 2.2;
    final nameW = math.max(8.0, leftCol - companyW - 1.0);
    final avgCharMm = namePt * ptToMm * 0.55;
    final charsPerLine = math.max(1, (nameW / avgCharMm).floor());
    final maxNameLines = innerH >= 40 ? 3 : (innerH >= 28 ? 2 : 1);
    final neededNameLines = content.name.isEmpty
        ? 1
        : (content.name.length / charsPerLine).ceil();
    if (neededNameLines > maxNameLines && !allowClip) return false;
    final nameLines = neededNameLines.clamp(1, maxNameLines);

    // Shop name is the merged header: full inner width, start to end.
    // Wrap and shrink only when three lines still cannot hold the full name.
    var fittedShopPt = shopPt;
    var shopLines = 1;
    if (content.shopName != null && innerH >= 12) {
      shopLines = _linesNeeded(content.shopName!, fittedShopPt, innerW);
      while (shopLines > 3 && fittedShopPt > minLabelPt) {
        fittedShopPt = math.max(minLabelPt, fittedShopPt - 0.4);
        shopLines = _linesNeeded(content.shopName!, fittedShopPt, innerW);
      }
      shopLines = shopLines.clamp(1, 3);
    }
    shopLine = content.shopName == null || innerH < 12
        ? null
        : LabelLine(
            content.shopName!,
            fittedShopPt,
            bold: true,
            maxLines: shopLines,
          );
    nameLine = LabelLine(
      content.name,
      namePt,
      bold: false,
      maxLines: nameLines,
    );
    companyBeside = companyName == null || companyName.isEmpty
        ? null
        : LabelLine(companyName, namePt);
    final keepDetails = content.attrs != null && innerH >= 22;
    detailLines = [
      if (keepDetails && drop < 1)
        LabelLine(content.attrs!, detailPt, maxLines: innerH >= 36 ? 2 : 1),
    ];
    priceLine = content.priceText == null
        ? null
        : LabelLine(content.priceText!, pricePt, bold: true, maxLines: 2);

    showCodeText = innerH >= 16;
    codeTextPt = math.max(minLabelPt, namePt * 0.78);

    var chrome = 0.0;
    if (shopLine != null) chrome += shopLine!.heightMm;
    chrome += nameLine!.heightMm;
    for (final d in detailLines) {
      chrome += d.heightMm;
    }
    if (showCodeText) chrome += codeTextPt * ptToMm * 1.2;
    chrome += gap;
    final remain = innerH - chrome;
    final minBar = innerH < 14 ? 3.2 : 6.5;
    if (remain < minBar && !allowClip) return false;
    // Barcode fills the sticker body. The chosen size is the sticker, not a
    // separate barcode-height control.
    barcodeH = remain < minBar ? minBar : remain;
    return barcodeH + chrome <= innerH + 1.2;
  }

  var ok = false;
  outer:
  for (var drop = 0; drop <= 1; drop++) {
    for (final scale in const [1.0, 0.9, 0.8, 0.7, 0.6]) {
      if (fits(scale, drop)) {
        ok = true;
        break outer;
      }
    }
  }
  if (!ok) fits(0.5, 0, allowClip: true);

  nameLine ??= LabelLine(content.name, minLabelPt);
  final lines = <LabelLine>[
    if (shopLine != null) shopLine!,
    nameLine!,
    if (companyBeside != null) companyBeside!,
    ...detailLines,
    if (priceLine != null) priceLine!,
    if (content.expiryCaption != null)
      LabelLine(content.expiryCaption!, footerPt),
    if (content.expiryValue != null)
      LabelLine(content.expiryValue!, footerPt, bold: true),
    if (content.batchValue != null) LabelLine(content.batchValue!, footerPt),
    if (content.productCode != null)
      LabelLine(content.productCode!, footerPt, bold: true),
    if (content.compartment != null) LabelLine(content.compartment!, footerPt),
  ];

  final tooNarrow = barcodeCol < neededMm;

  return LabelLayout(
    widthMm: w,
    heightMm: h,
    padMm: pad,
    lines: lines,
    isQr: false,
    qrSizeMm: 0,
    qrLeft: false,
    barcodeWidthMm: barcodeCol,
    barcodeHeightMm: barcodeH,
    showCodeText: showCodeText,
    codeTextPt: codeTextPt,
    barcodeTooNarrow: tooNarrow,
    stickerLayout: true,
    sideBySide: sideBySide,
    shopLine: shopLine,
    nameLine: nameLine,
    companyBeside: companyBeside,
    detailLines: detailLines,
    priceLine: priceLine,
    footerLeft: content.batchValue,
    footerRight: content.expiryValue,
    footerPt: footerPt,
    barcodeColMm: barcodeCol,
    priceColMm: priceCol,
    expiryCaption: content.expiryCaption,
    expiryValue: content.expiryValue,
    batchLine: content.batchValue,
    productCode: content.productCode,
    compartment: content.compartment,
  );
}

int _linesNeeded(String text, double pt, double widthMm) {
  final charMm = pt * ptToMm * 0.55;
  final chars = math.max(1, (widthMm / charMm).floor());
  return math.max(1, (text.length / chars).ceil());
}

/// Reference sticker used so previews keep real millimetre proportions.
/// A 100 × 60 mm sticker fills the preview box; smaller stickers draw smaller.
const double stickerPreviewReferenceWidthMm = 100;
const double stickerPreviewReferenceHeightMm = 60;

/// Pixels per millimetre for a sticker preview.
///
/// Smaller stickers stay visibly smaller than larger ones. A sticker bigger
/// than the preview box is scaled down just enough to fit.
double stickerPreviewPxPerMm({
  required double stickerWidthMm,
  required double stickerHeightMm,
  required double maxWidth,
  required double maxHeight,
}) {
  final w = stickerWidthMm <= 0 ? 1.0 : stickerWidthMm;
  final h = stickerHeightMm <= 0 ? 1.0 : stickerHeightMm;
  final reference = math.min(
    maxWidth / stickerPreviewReferenceWidthMm,
    maxHeight / stickerPreviewReferenceHeightMm,
  );
  final fit = math.min(maxWidth / w, maxHeight / h);
  return math.min(reference, fit);
}

/// Grid of labels on a sheet (normal printer).
class SheetGrid {
  final int cols;
  final int rows;
  final double marginMm;
  final double gapMm;
  const SheetGrid(this.cols, this.rows, this.marginMm, this.gapMm);
  int get perPage => cols * rows;
}

SheetGrid computeSheetGrid({
  required double labelWidthMm,
  required double labelHeightMm,
  double pageWidthMm = 210,
  double pageHeightMm = 297,
  double marginMm = 8,
  double gapMm = 2,
}) {
  int fit(double page, double label) {
    final n = ((page - 2 * marginMm + gapMm) / (label + gapMm)).floor();
    return n < 1 ? 1 : n;
  }

  return SheetGrid(
    fit(pageWidthMm, labelWidthMm),
    fit(pageHeightMm, labelHeightMm),
    marginMm,
    gapMm,
  );
}
