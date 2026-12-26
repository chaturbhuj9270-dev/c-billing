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
    List<String> hosts = const [],
    String? cloud,
  }) {
    final extras = <String>{
      host.trim(),
      for (final candidate in hosts) candidate.trim(),
    }..removeWhere((value) => value.isEmpty);
    return Uri(
      scheme: scheme,
      host: pairHost,
      queryParameters: {
        'v': '1',
        'shop': shop,
        'token': token,
        // A browser cannot be reached directly: internet only.
        if (host.isNotEmpty) 'host': host,
        if (host.isNotEmpty) 'port': '$port',
        'cloud': ?cloud,
        'svc': bleServiceUuid,
        if (extras.length > 1) 'hosts': extras.join(','),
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
    final cloud = uri.queryParameters['cloud']?.trim() ?? '';
    final local = host.isNotEmpty && port > 0;
    if (token.isEmpty || (!local && cloud.isEmpty)) return null;
    final shop = uri.queryParameters['shop']?.trim();
    final hosts = <String>{
      if (host.isNotEmpty) host,
      for (final candidate in (uri.queryParameters['hosts'] ?? '').split(','))
        if (candidate.trim().isNotEmpty) candidate.trim(),
    }.toList();
    return CustomerDisplayPairing(
      shop: (shop == null || shop.isEmpty) ? 'C-BILLINGS' : shop,
      token: token,
      host: host,
      port: port,
      hosts: hosts,
      cloud: cloud.isEmpty ? null : cloud,
      serviceUuid: uri.queryParameters['svc']?.trim().isNotEmpty == true
          ? uri.queryParameters['svc']!.trim()
          : bleServiceUuid,
    );
  }

  /// Ranks cashier LAN addresses so a phone advertises Wi‑Fi or hotspot,
  /// not mobile data, when both are up.
  static List<String> rankLanHosts(
    Iterable<CustomerDisplayLanAddress> addresses,
  ) {
    final scored = <({String address, int score, int order})>[];
    var order = 0;
    final seen = <String>{};
    for (final entry in addresses) {
      final address = entry.address.trim();
      final name = entry.interfaceName.trim().toLowerCase();
      if (address.isEmpty ||
          address.startsWith('127.') ||
          address.startsWith('169.254.') ||
          !seen.add(address)) {
        continue;
      }
      scored.add((
        address: address,
        score: _lanScore(name, address),
        order: order++,
      ));
    }
    scored.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      return byScore != 0 ? byScore : a.order.compareTo(b.order);
    });
    return [for (final item in scored) item.address];
  }

  /// Broadcast address of the usual home, shop and hotspot network (/24).
  static String subnetBroadcast(String address) =>
      '${address.substring(0, address.lastIndexOf('.'))}.255';

  static int _lanScore(String name, String address) {
    final cellular = name.contains('rmnet') ||
        name.contains('ccmni') ||
        name.contains('pdp') ||
        name.contains('clat') ||
        name.contains('dummy') ||
        name.contains('tun') ||
        name.contains('ppp') ||
        name.contains('wg') ||
        name.contains('ipsec');
    var score = 0;
    if (name.contains('wlan') ||
        name.contains('wifi') ||
        name.contains('swlan') ||
        name.contains('softap') ||
        name.startsWith('ap')) {
      score += 120;
    } else if (name.startsWith('en') || name.contains('eth')) {
      score += 90;
    } else if (cellular) {
      score += 5;
    } else {
      score += 40;
    }
    if (address.startsWith('192.168.')) {
      score += 30;
    } else if (_isPrivate172(address)) {
      score += 20;
    } else if (address.startsWith('10.')) {
      score += 15;
    }
    return score;
  }

  static bool _isPrivate172(String address) {
    if (!address.startsWith('172.')) return false;
    final second = int.tryParse(address.split('.')[1]) ?? -1;
    return second >= 16 && second <= 31;
  }

  /// Plain ASCII JSON: a Marathi or Hindi shop name must not make a Bluetooth
  /// chunk longer in bytes than it is in characters, or get cut in half.
  static String encode(CustomerDisplayMessage message) =>
      jsonEncode(message.toJson()).replaceAllMapped(
        RegExp('[^\\x00-\\x7F]'),
        (m) => '\\u${m[0]!.codeUnitAt(0).toRadixString(16).padLeft(4, '0')}',
      );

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

  /// Payload characters per chunk when one Bluetooth packet holds [packet]
  /// bytes; leaves room for the `i/n:` header.
  static int chunkSizeFor(int packet) => (packet < 20 ? 20 : packet) - 8;

  /// Split a payload into BLE-safe chunks: `i/n:payload`.
  static List<String> chunk(String payload, {int maxChars = 140}) {
    if (payload.isEmpty) return const ['1/1:'];
    final size = maxChars < 8 ? 8 : maxChars;
    final total = (payload.length / size).ceil();
    return [
      for (var i = 0; i < total; i++)
        '${i + 1}/$total:${payload.substring(i * size, (i + 1) * size > payload.length ? payload.length : (i + 1) * size)}',
    ];
  }
}

class CustomerDisplayLanAddress {
  final String interfaceName;
  final String address;

  const CustomerDisplayLanAddress(this.interfaceName, this.address);
}

class CustomerDisplayPairing {
  final String shop;
  final String token;
  final String host;
  final int port;
  final String serviceUuid;
  final List<String> hosts;

  /// Internet channel, when the cashier has one.
  final String? cloud;

  const CustomerDisplayPairing({
    required this.shop,
    required this.token,
    required this.host,
    required this.port,
    required this.serviceUuid,
    this.hosts = const [],
    this.cloud,
  });

  /// False for a cashier in a browser.
  bool get isLocal => host.isNotEmpty && port > 0;

  List<String> get connectionHosts {
    final ordered = <String>[];
    for (final candidate in [host, ...hosts]) {
      final value = candidate.trim();
      if (value.isNotEmpty && !ordered.contains(value)) ordered.add(value);
    }
    return ordered;
  }

  CustomerDisplayPairing copyWith({
    String? host,
    int? port,
    String? shop,
    List<String>? hosts,
    String? cloud,
  }) {
    final nextHost = host ?? this.host;
    return CustomerDisplayPairing(
      shop: shop ?? this.shop,
      token: token,
      host: nextHost,
      port: port ?? this.port,
      serviceUuid: serviceUuid,
      hosts: hosts ?? this.hosts,
      cloud: cloud ?? this.cloud,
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

  /// Grows with every change on the cashier, so that a message that took the
  /// slower route cannot bring back an older state.
  final int? seq;

  /// Internet channel, sent with "hello" to agents paired without one.
  final String? cloud;

  const CustomerDisplayMessage({
    required this.type,
    required this.token,
    this.shop,
    this.amount,
    this.upi,
    this.label,
    this.seq,
    this.cloud,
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
        if (seq != null) 'seq': seq,
        if (cloud != null) 'cloud': cloud,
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
      seq: json['seq'] is num ? (json['seq'] as num).toInt() : null,
      cloud: json['cloud']?.toString(),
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
    // A new message starts here; parts of an unfinished one never mix into it.
    if (index == 1 || _total != total) {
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
