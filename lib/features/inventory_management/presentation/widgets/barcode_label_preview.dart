// WYSIWYG label preview drawn from the same [LabelLayout] the PDF / ESC-POS /
// TSPL renderers use, so what the user sees matches what is printed.
// Feature: barcode-labels.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/printing/barcode_label/barcode_label_layout.dart';
import '../../../../core/printing/barcode_label/barcode_label_models.dart';
import '../../../../core/theme/app_theme.dart';

class BarcodeLabelPreview extends StatelessWidget {
  final LabelLayout layout;
  final LabelContent content;

  /// Builds the barcode / QR for a pixel size.
  final Widget Function(double width, double height) barcodeBuilder;
  final double maxWidth;
  final double maxHeight;

  const BarcodeLabelPreview({
    super.key,
    required this.layout,
    required this.content,
    required this.barcodeBuilder,
    this.maxWidth = 320,
    this.maxHeight = 240,
  });

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        textScaler: AppTheme.printPreviewTextScaler(media.textScaler),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final availW = constraints.maxWidth.isFinite
              ? math.min(constraints.maxWidth, maxWidth)
              : maxWidth;
          // Keep real sticker proportions: a strip stays smaller than a carton
          // label instead of every size being stretched to the same preview box.
          final pxPerMm = stickerPreviewPxPerMm(
            stickerWidthMm: layout.widthMm,
            stickerHeightMm: layout.heightMm,
            maxWidth: availW,
            maxHeight: maxHeight,
          );
          double px(double mm) => mm * pxPerMm;

          Widget lineText(
            LabelLine l, {
            TextAlign align = TextAlign.left,
            Color color = Colors.black,
          }) => Text(
            l.text,
            maxLines: l.maxLines,
            overflow: TextOverflow.ellipsis,
            textAlign: align,
            style: TextStyle(
              fontFamily: 'Roboto',
              fontSize: px(l.pt * ptToMm),
              height: 1.2,
              fontWeight: l.bold ? FontWeight.w700 : FontWeight.w400,
              color: color,
            ),
          );

          Widget footerText(String text, {required TextAlign align}) => Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: align,
            style: TextStyle(
              fontFamily: 'Roboto',
              fontSize: px(layout.footerPt * ptToMm),
              height: 1.15,
              fontWeight: FontWeight.w400,
              color: Colors.black,
            ),
          );

          Widget nameRow({TextAlign nameAlign = TextAlign.left}) {
            if (layout.nameLine == null) return const SizedBox.shrink();
            if (layout.companyBeside == null) {
              return lineText(layout.nameLine!, align: nameAlign);
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Flexible(child: lineText(layout.nameLine!, align: nameAlign)),
                Text(
                  ' - ',
                  style: TextStyle(
                    fontFamily: 'Roboto',
                    fontSize: px(layout.nameLine!.pt * ptToMm),
                    height: 1.2,
                    color: Colors.black,
                  ),
                ),
                Flexible(
                  child: lineText(layout.companyBeside!, align: TextAlign.left),
                ),
              ],
            );
          }

          Widget body;
          if (layout.isQr) {
            final lines = <Widget>[];
            for (final l in layout.lines) {
              if (layout.companyBeside != null &&
                  l.text == layout.companyBeside!.text) {
                continue;
              }
              if (layout.nameLine != null && l.text == layout.nameLine!.text) {
                lines.add(nameRow(nameAlign: TextAlign.left));
              } else {
                lines.add(lineText(l, align: TextAlign.center));
              }
            }
            final qr = SizedBox(
              width: px(layout.qrSizeMm),
              height: px(layout.qrSizeMm),
              child: barcodeBuilder(px(layout.qrSizeMm), px(layout.qrSizeMm)),
            );
            if (layout.qrLeft) {
              body = SizedBox(
                height: px(layout.innerHeightMm),
                child: Row(
                  children: [
                    qr,
                    SizedBox(width: px(1.5)),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: lines,
                      ),
                    ),
                  ],
                ),
              );
            } else {
              body = Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ...lines,
                  SizedBox(height: px(1)),
                  qr,
                ],
              );
            }
          } else {
            body = _stickerBody(px, lineText, footerText, nameRow);
          }

          return Container(
            width: px(layout.widthMm),
            height: px(layout.heightMm),
            padding: EdgeInsets.all(px(layout.padMm)),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.10),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: ClipRect(
              child: SizedBox(
                width: px(layout.innerWidthMm),
                height: px(layout.innerHeightMm),
                child: body,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _stickerBody(
    double Function(double mm) px,
    Widget Function(LabelLine l, {TextAlign align, Color color}) lineText,
    Widget Function(String text, {required TextAlign align}) footerText,
    Widget Function({TextAlign nameAlign}) nameRow,
  ) {
    final barcode = SizedBox(
      width: px(layout.barcodeWidthMm),
      height: px(layout.barcodeHeightMm),
      child: barcodeBuilder(
        px(layout.barcodeWidthMm),
        px(layout.barcodeHeightMm),
      ),
    );

    Widget priceBlock({required TextAlign align}) {
      if (layout.priceLine == null) return const SizedBox.shrink();
      return lineText(layout.priceLine!, align: align);
    }

    Widget codeText() {
      if (!layout.showCodeText) return const SizedBox.shrink();
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          content.code,
          maxLines: 1,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Roboto',
            fontSize: px(layout.codeTextPt * ptToMm),
            height: 1.15,
            letterSpacing: 0.3,
            color: Colors.black,
          ),
        ),
      );
    }

    Widget expiryBlock() {
      if (layout.expiryValue == null) {
        return const SizedBox.shrink();
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (layout.expiryCaption != null)
            footerText(layout.expiryCaption!, align: TextAlign.right),
          if (layout.expiryValue != null)
            Text(
              layout.expiryValue!,
              maxLines: 1,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontFamily: 'Roboto',
                fontSize: px(layout.footerPt * ptToMm),
                height: 1.15,
                fontWeight: FontWeight.w700,
                color: Colors.black,
              ),
            ),
        ],
      );
    }

    final identity = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 70, child: nameRow(nameAlign: TextAlign.left)),
        SizedBox(width: px(0.6)),
        Expanded(
          flex: 30,
          child: layout.codeLocationText == null
              ? const SizedBox.shrink()
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    layout.codeLocationText!,
                    maxLines: 2,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontFamily: 'Roboto',
                      fontSize: px(
                        (layout.nameLine?.pt ?? layout.footerPt) * ptToMm,
                      ),
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: Colors.black,
                    ),
                  ),
                ),
        ),
      ],
    );

    final left = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final d in layout.detailLines) lineText(d, align: TextAlign.left),
        SizedBox(height: px(0.4)),
        barcode,
        codeText(),
      ],
    );

    final right = SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (layout.priceLine != null) priceBlock(align: TextAlign.right),
            if (layout.priceLine != null && layout.expiryValue != null)
              SizedBox(height: px(0.8)),
            expiryBlock(),
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (layout.shopLine != null)
          lineText(layout.shopLine!, align: TextAlign.left),
        identity,
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 70,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: px(layout.innerWidthMm * 0.70),
                    child: left,
                  ),
                ),
              ),
              SizedBox(width: px(0.6)),
              Expanded(flex: 30, child: right),
            ],
          ),
        ),
      ],
    );
  }
}
