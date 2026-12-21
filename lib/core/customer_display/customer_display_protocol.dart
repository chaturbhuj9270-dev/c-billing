import 'dart:convert';

/// Shared wire format for the customer QR display link.
///
/// Pairing and payment messages never carry ledger, stock, or bill-save data.
/// The display only renders the UPI string C-BILLINGS already generated.
abstract final class CustomerDisplayProtocol {
  static const String scheme = 'cbqr';
  static const String pairHost = 'pair';
  static const int wifiPort = 17890;
  static const int discoveryPort = 17891;
  static const String bleServiceUuid = '6b1d0001-c8b1-4a11-9f2e-cb1111110001';
  static const String bleWriteUuid = '6b1d0002-c8b1-4a11-9f2e-cb1111110001';
  static const String bleNotifyUuid = '6b1d0003-c8b1-4a11-9f2e-cb1111110001';
  static const String discoveryPrefix = 'CBQR1';

  static String pairingUri({
    required String shop,
    required String token,
    required String host,
    required int port,
  }) {
    return Uri(
      scheme: scheme,
      host: pairHost,
      queryParameters: {
        'v': '1',
        'shop': shop,
        'token': token,
        'host': host,
        'port': '$port',
        'svc': bleServiceUuid,
      },
    ).toString();
  }

  static CustomerDisplayPairing? parsePairing(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || uri.scheme != scheme || uri.host != pairHost) {
      return null;
    }
    final token = uri.queryParameters['token']?.trim() ?? '';
    final host = uri.queryParameters['host']?.trim() ?? '';
    final port = int.tryParse(uri.queryParameters['port'] ?? '') ?? 0;
    if (token.isEmpty || host.isEmpty || port <= 0) return null;
    final shop = uri.queryParameters['shop']?.trim();
    return CustomerDisplayPairing(
      shop: (shop == null || shop.isEmpty) ? 'C-BILLINGS' : shop,
      token: token,
      host: host,
      port: port,
      serviceUuid: uri.queryParameters['svc']?.trim().isNotEmpty == true
          ? uri.queryParameters['svc']!.trim()
          : bleServiceUuid,
    );
  }

  static String encode(CustomerDisplayMessage message) =>
      jsonEncode(message.toJson());

  static CustomerDisplayMessage? decode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return CustomerDisplayMessage.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      return null;
    }
  }

  static String discoveryPacket({
    required String token,
    required String host,
    required int port,
  }) =>
      '$discoveryPrefix|$token|$host|$port';

  static CustomerDisplayDiscovery? parseDiscovery(String raw) {
    final parts = raw.trim().split('|');
    if (parts.length != 4 || parts[0] != discoveryPrefix) return null;
    final port = int.tryParse(parts[3]) ?? 0;
    if (parts[1].isEmpty || parts[2].isEmpty || port <= 0) return null;
    return CustomerDisplayDiscovery(token: parts[1], host: parts[2], port: port);
  }

  /// Split a payload into BLE-safe chunks: `i/n:payload`.
  static List<String> chunk(String payload, {int maxChars = 140}) {
    if (payload.isEmpty) return const ['1/1:'];
    final size = maxChars < 16 ? 16 : maxChars;
    final total = (payload.length / size).ceil();
    return [
      for (var i = 0; i < total; i++)
        '${i + 1}/$total:${payload.substring(i * size, (i + 1) * size > payload.length ? payload.length : (i + 1) * size)}',
    ];
  }
}

class CustomerDisplayPairing {
  final String shop;
  final String token;
  final String host;
  final int port;
  final String serviceUuid;

  const CustomerDisplayPairing({
    required this.shop,
    required this.token,
    required this.host,
    required this.port,
    required this.serviceUuid,
  });

  CustomerDisplayPairing copyWith({String? host, int? port, String? shop}) {
    return CustomerDisplayPairing(
      shop: shop ?? this.shop,
      token: token,
      host: host ?? this.host,
      port: port ?? this.port,
      serviceUuid: serviceUuid,
    );
  }
}

class CustomerDisplayDiscovery {
  final String token;
  final String host;
  final int port;

  const CustomerDisplayDiscovery({
    required this.token,
    required this.host,
    required this.port,
  });
}

class CustomerDisplayMessage {
  final String type;
  final String token;
  final String? shop;
  final double? amount;
  final String? upi;
  final String? label;

  const CustomerDisplayMessage({
    required this.type,
    required this.token,
    this.shop,
    this.amount,
    this.upi,
    this.label,
  });

  bool get isShowQr =>
      type == 'show_qr' &&
      (upi?.startsWith('upi://pay?') ?? false) &&
      (amount ?? 0) > 0;

  Map<String, dynamic> toJson() => {
        'type': type,
        'token': token,
        if (shop != null) 'shop': shop,
        if (amount != null) 'amount': amount,
        if (upi != null) 'upi': upi,
        if (label != null) 'label': label,
      };

  factory CustomerDisplayMessage.fromJson(Map<String, dynamic> json) {
    final amountRaw = json['amount'];
    return CustomerDisplayMessage(
      type: '${json['type'] ?? ''}',
      token: '${json['token'] ?? ''}',
      shop: json['shop']?.toString(),
      amount: amountRaw is num
          ? amountRaw.toDouble()
          : double.tryParse('$amountRaw'),
      upi: json['upi']?.toString(),
      label: json['label']?.toString(),
    );
  }
}

/// Reassembles BLE chunks written by the peer.
class CustomerDisplayChunkBuffer {
  final Map<int, String> _parts = {};
  int? _total;

  String? add(String chunk) {
    final split = chunk.indexOf(':');
    if (split <= 0) return chunk;
    final header = chunk.substring(0, split);
    final slash = header.indexOf('/');
    if (slash <= 0) return chunk;
    final index = int.tryParse(header.substring(0, slash));
    final total = int.tryParse(header.substring(slash + 1));
    if (index == null || total == null || index < 1 || total < 1) return chunk;
    if (_total != total) {
      _parts.clear();
      _total = total;
    }
    _parts[index] = chunk.substring(split + 1);
    if (_parts.length != total) return null;
    final buffer = StringBuffer();
    for (var i = 1; i <= total; i++) {
      final part = _parts[i];
      if (part == null) return null;
      buffer.write(part);
    }
    _parts.clear();
    _total = null;
    return buffer.toString();
  }
}
