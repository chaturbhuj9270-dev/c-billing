/// Web stub — no dart:io DNS; treat as reachable when the OS reports a link.
Future<bool> lookupHostHasAddress(String host) async => true;
