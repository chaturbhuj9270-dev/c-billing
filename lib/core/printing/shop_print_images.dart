import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../../features/shop/domain/entities/shop.dart';

/// Makes the shop's logo, signature and QR safe and quick to print.
///
/// An unreadable image used to abort the whole bill, and a large PNG is decoded
/// in Dart on every print. Images are checked once, reduced to print size and
/// reused. Only the copy handed to the PDF changes, never the saved shop.
abstract final class ShopPrintImages {
  static const int _pictureSide = 400;

  /// QR codes stay larger so they always scan.
  static const int _qrSide = 800;

  /// Prepared image by "side|original"; null when it cannot be read.
  static final Map<String, String?> _prepared = {};

  static Future<Shop> prepare(Shop shop) async {
    final images = await Future.wait([
      _prepare(shop.shopLogoBase64, _pictureSide),
      _prepare(shop.signatureBase64, _pictureSide),
      _prepare(shop.qrCodeBase64, _qrSide),
    ]);
    return shop.copyWith(
      shopLogoBase64: images[0],
      setShopLogoBase64: true,
      signatureBase64: images[1],
      setSignatureBase64: true,
      qrCodeBase64: images[2],
      setQrCodeBase64: true,
    );
  }

  static Future<String?> _prepare(String? raw, int maxSide) async {
    if (raw == null || raw.trim().isEmpty) return null;
    final key = '$maxSide|$raw';
    if (_prepared.containsKey(key)) return _prepared[key];

    String? result;
    try {
      var value = raw.trim();
      final comma = value.indexOf(',');
      if (value.startsWith('data:') && comma != -1) {
        value = value.substring(comma + 1);
      }
      value = value.replaceAll(RegExp(r'\s'), '');
      final bytes = base64Decode(value);
      final small = await shrink(bytes, maxSide);
      result = identical(small, bytes) ? value : base64Encode(small);
    } catch (e) {
      debugPrint('[ShopPrintImages] unreadable shop image skipped: $e');
    }
    // One shop's images only; an edited image must not pile up.
    if (_prepared.length >= 6) _prepared.remove(_prepared.keys.first);
    return _prepared[key] = result;
  }

  /// PNG no larger than [maxSide], or [bytes] itself when it is already a
  /// JPEG/PNG of that size. Throws when [bytes] is not a readable image.
  static Future<Uint8List> shrink(Uint8List bytes, int maxSide) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final source = await ui.ImageDescriptor.encoded(buffer);
    final longest = math.max(source.width, source.height);
    final scale = longest > maxSide ? maxSide / longest : 1.0;
    final codec = await source.instantiateCodec(
      targetWidth: math.max(1, (source.width * scale).round()),
      targetHeight: math.max(1, (source.height * scale).round()),
    );
    final image = (await codec.getNextFrame()).image;
    try {
      final printable =
          bytes.length > 3 &&
          ((bytes[0] == 0xFF && bytes[1] == 0xD8) ||
              (bytes[0] == 0x89 && bytes[1] == 0x50));
      if (scale == 1.0 && printable) return bytes;
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw Exception('image could not be converted');
      return data.buffer.asUint8List();
    } finally {
      image.dispose();
      codec.dispose();
      source.dispose();
      buffer.dispose();
    }
  }
}
