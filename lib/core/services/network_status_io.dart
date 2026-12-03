import 'dart:io';

/// Real DNS lookup used on IO platforms (Android / iOS / desktop).
Future<bool> lookupHostHasAddress(String host) async {
  final result = await InternetAddress.lookup(host);
  return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
}
