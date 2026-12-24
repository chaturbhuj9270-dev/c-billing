import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Lets Android receive and deliver the customer-display discovery broadcast.
class LanMulticast {
  static const _channel = MethodChannel('cbqr/network');

  static Future<void> acquire() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('acquireMulticast');
    } catch (e) {
      debugPrint('[CustomerDisplay] multicast lock skipped: $e');
    }
  }

  static Future<void> release() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('releaseMulticast');
    } catch (_) {}
  }
}
