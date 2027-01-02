import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;

import 'receipt_font.dart';

/// Renders Hindi / Marathi (Devanagari) for [package:pdf].
///
/// The PDF library's built-in Helvetica / Poppins fonts have no Devanagari
/// glyphs (Gboard Marathi names print as □□□). Complex-script shaping is also
/// missing, so we draw the string with Flutter's text engine and embed a PNG.
class IndicPdfText {
  IndicPdfText._();

  /// Devanagari block used by Hindi and Marathi (Gboard).
  static final RegExp _devanagari = RegExp(r'[\u0900-\u097F]');

  /// Default line-height factor used when rasterizing and when capping
  /// [pw.Image] height so Indic glyphs match surrounding [pw.Text].
  static const double defaultLineHeight = 1.25;

  static bool needsImage(String text) => _devanagari.hasMatch(text);

  /// PDF-pt display height for an Indic PNG so it matches Helvetica at
  /// [fontSize] (with optional [height] multiplier from [pw.TextStyle]).
  static double displayHeightFor(
    double fontSize, {
    double height = defaultLineHeight,
  }) =>
      fontSize * height;

  /// Cache key: same string at different sizes/weights must not collide.
  static String cacheKey(
    String text,
    double fontSize,
    FontWeight fontWeight,
  ) =>
      '${text.trim()}|${fontSize.toStringAsFixed(2)}|${fontWeight.value}';

  /// Map [pw.FontWeight] → Flutter [FontWeight] for rasterization.
  static FontWeight flutterWeight(pw.FontWeight? weight) {
    if (weight == pw.FontWeight.bold) return FontWeight.w700;
    return FontWeight.w400;
  }

  /// Splits receipt [text] into lines that fit [maxWidth] at [fontSize]. Each line is
  /// drawn as its own image, so long Marathi/Hindi text keeps its full size
  /// instead of being shrunk into one line.
  static List<String> wrap(
    String text, {
    required double maxWidth,
    required double fontSize,
    FontWeight fontWeight = FontWeight.w400,
  }) {
    double widthOf(String s) {
      final painter = TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(
            fontFamily: ReceiptFont.family,
            fontFamilyFallback: ReceiptFont.indicFallback,
            fontSize: fontSize,
            fontWeight: fontWeight,
          ),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    final lines = <String>[];
    var line = '';
    for (final word in text.trim().split(RegExp(r'\s+'))) {
      final next = line.isEmpty ? word : '$line $word';
      if (line.isNotEmpty && widthOf(next) > maxWidth) {
        lines.add(line);
        line = word;
      } else {
        line = next;
      }
    }
    if (line.isNotEmpty) lines.add(line);
    return lines;
  }

  /// Moves a receipt line that holds only Devanagari down to the baseline of
  /// the Latin letters. It sits higher, so the signs above the letters were cut
  /// off and the words stood above the numbers next to them.
  static double _baselineShift(TextPainter painter, double fontSize) {
    const latinBaseline = 0.985; // IBM Plex Sans Condensed, line height 1.25
    final lines = painter.computeLineMetrics();
    if (lines.length != 1) return 0;
    return (latinBaseline * fontSize - lines.first.baseline)
        .clamp(0.0, fontSize * 0.15)
        .toDouble();
  }

  /// Rasterize [text] with Flutter shaping. Returns null on failure.
  static Future<Uint8List?> renderPng(
    String text, {
    double maxWidth = 400,
    double fontSize = 11,
    FontWeight fontWeight = FontWeight.w400,
    Color color = const Color(0xFF212121),
    double pixelRatio = 2.5,
    double height = defaultLineHeight,
    String? fontFamily,
    List<String>? fontFamilyFallback,
  }) async {
    try {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: color,
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback,
            fontSize: fontSize,
            fontWeight: fontWeight,
            height: height,
          ),
        ),
        textDirection: ui.TextDirection.ltr,
        maxLines: 8,
        ellipsis: '…',
      )..layout(maxWidth: maxWidth);
      final w = (painter.width * pixelRatio).ceil().clamp(1, 4000);
      final h = (painter.height * pixelRatio).ceil().clamp(1, 4000);
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..scale(pixelRatio);
      painter.paint(
        canvas,
        Offset(0, fontFamily == null ? 0 : _baselineShift(painter, fontSize)),
      );
      final image = await recorder.endRecording().toImage(w, h);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    } catch (e, st) {
      debugPrint('[IndicPdfText] render failed: $e\n$st');
      return null;
    }
  }
}

/// Notes which Devanagari texts a layout draws, and at which size and weight.
///
/// Lay the content out once while the probe is active, then [warm] renders
/// exactly those images: nothing missed, nothing unused.
class IndicPdfTextProbe {
  final Map<({double size, bool bold}), Set<String>> _wanted = {};

  void note(String text, pw.TextStyle? style) {
    if (!IndicPdfText.needsImage(text)) return;
    final key = (
      size: style?.fontSize ?? 11.0,
      bold: style?.fontWeight == pw.FontWeight.bold,
    );
    _wanted.putIfAbsent(key, () => {}).add(text);
  }

  Future<IndicPdfTextCache> warm({
    bool forThermal = false,
    double maxWidth = 420,
  }) async {
    final cache = IndicPdfTextCache(forThermal: forThermal);
    await Future.wait([
      for (final MapEntry(:key, value: texts) in _wanted.entries)
        cache.warm(
          texts,
          maxWidth: maxWidth,
          fontSize: key.size,
          fontWeight: key.bold ? FontWeight.w700 : FontWeight.w400,
        ),
    ]);
    return cache;
  }
}

/// Pre-renders Devanagari strings once, then builds sync [pw.Widget]s in PDF
/// page builders (which cannot await).
class IndicPdfTextCache {
  IndicPdfTextCache({this.forThermal = false});

  /// Thermal paper prints black dots only: draw pure black at a higher
  /// resolution so small letters are not greyed out or blurred.
  final bool forThermal;

  String _sharedKey(String key) => forThermal ? 'thermal|$key' : key;

  /// Process-wide PNG reuse so a second report does not rasterize the same
  /// Marathi/Hindi labels again. Keys match [IndicPdfText.cacheKey].
  static final Map<String, Uint8List> _sharedPng = {};
  static const int _sharedLimit = 1200;

  /// Keyed by [IndicPdfText.cacheKey] (text + fontSize + weight).
  final Map<String, Uint8List> _png = {};

  /// Fallback when a call site asks for a size that was not warmed (e.g. GST
  /// tally warms at 8pt but paints some rows at 7.5). Height is still capped
  /// to the requested [pw.TextStyle.fontSize].
  final Map<String, Uint8List> _anySize = {};

  /// How many times [text] returned a PNG image (for regression tests).
  @visibleForTesting
  static int debugImageHits = 0;

  /// Last resolved display height used for an Indic image (tests).
  @visibleForTesting
  static double? debugLastDisplayHeight;

  /// Pre-render every unique Devanagari string in [texts].
  ///
  /// Pass [fontSizes] / [fontWeights] so POS rows at 8pt and shop titles at
  /// 11pt+ each get a matching raster (avoids huge glyphs from a single 11pt
  /// PNG placed with [BoxFit.contain] and no height cap).
  Future<void> warm(
    Iterable<String> texts, {
    double maxWidth = 420,
    double fontSize = 11,
    FontWeight fontWeight = FontWeight.w400,
    Iterable<double>? fontSizes,
    Iterable<FontWeight>? fontWeights,
  }) async {
    final unique = <String>{};
    for (final raw in texts) {
      final t = raw.trim();
      if (t.isEmpty || !IndicPdfText.needsImage(t)) continue;
      unique.add(t);
    }
    if (unique.isEmpty) return;

    final sizes = <double>{
      ...(fontSizes ?? const <double>[]),
      fontSize,
    };
    final weights = <FontWeight>{
      ...(fontWeights ?? const <FontWeight>[]),
      fontWeight,
    };

    final pending = <({String key, String text, double size, FontWeight weight})>[];
    for (final size in sizes) {
      for (final weight in weights) {
        for (final t in unique) {
          final key = IndicPdfText.cacheKey(t, size, weight);
          if (_png.containsKey(key)) continue;
          final shared = _sharedPng[_sharedKey(key)];
          if (shared != null) {
            _png[key] = shared;
            _anySize[t] = shared;
            continue;
          }
          pending.add((key: key, text: t, size: size, weight: weight));
        }
      }
    }

    // A few rasters at a time. Each PNG is identical to the previous
    // one-at-a-time render; only the wait is shorter.
    const batch = 4;
    for (var i = 0; i < pending.length; i += batch) {
      final slice = pending.skip(i).take(batch);
      final rendered = await Future.wait(
        slice.map(
          (job) => IndicPdfText.renderPng(
            job.text,
            maxWidth: maxWidth,
            fontSize: job.size,
            fontWeight: job.weight,
            color: forThermal
                ? const Color(0xFF000000)
                : const Color(0xFF212121),
            pixelRatio: forThermal ? 5 : 2.5,
            fontFamily: forThermal ? ReceiptFont.family : null,
            fontFamilyFallback: forThermal ? ReceiptFont.indicFallback : null,
          ),
        ),
      );
      var index = 0;
      for (final job in slice) {
        final bytes = rendered[index++];
        if (bytes == null) continue;
        _png[job.key] = bytes;
        _anySize[job.text] = bytes;
        if (_sharedPng.length >= _sharedLimit) {
          _sharedPng.remove(_sharedPng.keys.first);
        }
        _sharedPng[_sharedKey(job.key)] = bytes;
      }
    }
  }

  /// Prefer a PNG for Devanagari; otherwise a normal [pw.Text].
  /// Non-Devanagari still goes through [asciiSafe] so ₹ etc. stay printable.
  ///
  /// Honors [style.fontSize] / [style.fontWeight]: looks up a matching cache
  /// entry and caps image height to [IndicPdfText.displayHeightFor] so glyphs
  /// match surrounding Helvetica labels.
  pw.Widget text(
    String raw, {
    pw.TextStyle? style,
    pw.TextAlign? textAlign,
    int? maxLines,
    double? maxWidth,
    String Function(String)? asciiSafe,
  }) {
    final t = raw.trim().isEmpty ? raw : raw;
    final safe = asciiSafe != null ? asciiSafe(t) : t;
    if (!IndicPdfText.needsImage(t)) {
      return pw.Text(
        safe,
        style: style,
        textAlign: textAlign,
        maxLines: maxLines,
      );
    }

    final fontSize = style?.fontSize ?? 11.0;
    final lineHeight = style?.height ?? IndicPdfText.defaultLineHeight;
    final weight = IndicPdfText.flutterWeight(style?.fontWeight);
    final trimmed = t.trim();
    final png = _png[IndicPdfText.cacheKey(trimmed, fontSize, weight)] ??
        _anySize[trimmed];

    if (png == null) {
      // Fallback: strip Indic rather than emit □□□ boxes.
      final stripped = t.replaceAll(RegExp(r'[\u0900-\u097F]'), '').trim();
      return pw.Text(
        stripped.isEmpty
            ? '-'
            : (asciiSafe != null ? asciiSafe(stripped) : stripped),
        style: style,
        textAlign: textAlign,
        maxLines: maxLines,
      );
    }

    debugImageHits++;
    final displayHeight = IndicPdfText.displayHeightFor(
      fontSize,
      height: lineHeight,
    );
    debugLastDisplayHeight = displayHeight;

    final alignment = textAlign == pw.TextAlign.right
        ? pw.Alignment.centerRight
        : textAlign == pw.TextAlign.center
            ? pw.Alignment.center
            : pw.Alignment.centerLeft;

    // BoxFit.fitHeight alone sets width = height * aspect and overflows
    // pw.Row / Expanded (pdf Flex asserts childSize <= maxChildExtent). Cap
    // width from PNG IHDR + layout constraints; use contain inside the box.
    final natural = _naturalSize(png, displayHeight);

    return pw.LayoutBuilder(
      builder: (context, constraints) {
        final constraintMax = constraints?.maxWidth;
        final cap = maxWidth ??
            (constraintMax != null && constraintMax.isFinite
                ? constraintMax
                : null);
        final width = cap == null
            ? natural.width
            : (natural.width < cap ? natural.width : cap);
        return pw.SizedBox(
          width: width,
          height: displayHeight,
          child: pw.Image(
            pw.MemoryImage(png),
            width: width,
            height: displayHeight,
            fit: pw.BoxFit.contain,
            alignment: alignment,
          ),
        );
      },
    );
  }

  /// PDF-pt size for [png] at [displayHeight], preserving aspect ratio.
  static Size _naturalSize(Uint8List png, double displayHeight) {
    final px = _pngPixelSize(png);
    if (px == null || px.height <= 0) {
      return Size(displayHeight * 4, displayHeight);
    }
    final aspect = px.width / px.height;
    return Size(displayHeight * aspect, displayHeight);
  }

  /// Read IHDR width/height from a PNG byte buffer.
  static Size? _pngPixelSize(Uint8List png) {
    if (png.length < 24) return null;
    if (png[0] != 0x89 || png[1] != 0x50) return null;
    final w = (png[16] << 24) | (png[17] << 16) | (png[18] << 8) | png[19];
    final h = (png[20] << 24) | (png[21] << 16) | (png[22] << 8) | png[23];
    if (w <= 0 || h <= 0) return null;
    return Size(w.toDouble(), h.toDouble());
  }
}
