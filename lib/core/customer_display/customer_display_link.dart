import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:bluetooth_low_energy/bluetooth_low_energy.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'customer_display_cloud.dart';
import 'customer_display_protocol.dart';
import 'lan_multicast.dart';

/// Cashier-side link that pushes an already-built UPI QR to a paired display.
///
/// Best-effort only. Failures never block bill save, payment, or ledger writes.
class CustomerDisplayLink extends ChangeNotifier {
  CustomerDisplayLink._() : _cloud = const CustomerDisplayCloud();
  @visibleForTesting
  CustomerDisplayLink.forTest(this._cloud);
  static final CustomerDisplayLink instance = CustomerDisplayLink._();

  static const _tokenKey = 'customer_display_token';
  static const _pairedKey = 'customer_display_paired';
  static const _shopKey = 'customer_display_shop';
  static const remoteQrKey = 'bill_remote_qr';

  HttpServer? _server;
  RawDatagramSocket? _discovery;
  Timer? _announceTimer;
  final List<WebSocket> _sockets = [];
  String? _token;
  String _shop = 'C-BILLINGS';
  String _host = '';
  List<String> _hosts = const [];
  int _port = 0;
  /// A phone that left the Wi-Fi is noticed within seconds, so the agent
  /// reconnects instead of looking paired while no QR can reach it.
  static const _ping = Duration(seconds: 5);
  static const _bleReply = Duration(seconds: 4);

  bool _bleStarting = false;
  bool _bleAdvertising = false;
  StreamSubscription<BluetoothLowEnergyStateChangedEventArgs>? _bleState;
  bool _paired = false;
  bool _remoteQrEnabled = false;
  bool _displayConnected = false;
  CustomerDisplayMessage? _lastShow;

  final CustomerDisplayCloud _cloud;
  String? _channel;
  bool _cloudReady = false;
  bool _loaded = false;
  int _seq = 0;
  Future<String?>? _starting;

  PeripheralManager? _ble;
  GATTCharacteristic? _notifyChar;
  final List<Central> _bleCentrals = [];
  StreamSubscription<CentralConnectionStateChangedEventArgs>? _bleLinks;
  Future<void> _bleQueue = Future<void>.value();
  StreamSubscription<GATTCharacteristicWriteRequestedEventArgs>? _bleWrites;
  StreamSubscription<GATTCharacteristicNotifyStateChangedEventArgs>? _bleNotify;
  final CustomerDisplayChunkBuffer _bleChunks = CustomerDisplayChunkBuffer();

  bool get isPaired => _paired;
  bool get isRemoteQrEnabled => _remoteQrEnabled;
  bool get isDisplayConnected => _displayConnected;
  /// The server accepted this device, so a QR can go over the internet.
  bool get isCloudReady => _cloudReady;

  /// A browser never learns that an agent is connected.
  bool get canUnpair => _paired || (kIsWeb && _cloudReady);
  String get shop => _shop;
  String? get pairingUri {
    final local = _host.isNotEmpty && _port > 0;
    if (_token == null || (!local && _channel == null)) return null;
    return CustomerDisplayProtocol.pairingUri(
      shop: _shop,
      token: _token!,
      host: local ? _host : '',
      port: _port,
      hosts: _hosts,
      cloud: _channel,
    );
  }

  /// Runs at every app start and sign-in, see syncAfterLogin in main.dart.
  Future<void> startIfPaired({String? shopName}) async {
    final prefs = await SharedPreferences.getInstance();
    _paired = prefs.getBool(_pairedKey) ?? false;
    final storedRemote = prefs.getBool(remoteQrKey);
    // Shops that already paired before the Remote QR toggle stay on.
    _remoteQrEnabled = storedRemote ?? _paired;
    if (storedRemote == null && _remoteQrEnabled) {
      await prefs.setBool(remoteQrKey, true);
    }
    _loaded = true;
    _token = prefs.getString(_tokenKey);
    _shop = shopName?.trim().isNotEmpty == true
        ? shopName!.trim()
        : (prefs.getString(_shopKey) ?? _shop);
    // An explicit Remote QR off must stay off after restart. Paired shops that
    // never saw the toggle still start, so an older pairing keeps working.
    if (_remoteQrEnabled || (storedRemote == null && _paired)) {
      await startServer(shopName: _shop);
    }
  }

  /// Bill Settings Remote QR toggle. Turning it on starts the WiFi link
  /// and returns the pairing QR the agent app scans.
  Future<String?> setRemoteQrEnabled(bool enabled, {String? shopName}) async {
    _remoteQrEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(remoteQrKey, enabled);
    if (!enabled) {
      // Keep the pairing token. Turning Remote QR back on must let the same
      // agent reconnect instead of rejecting the saved token with HTTP 401.
      _lastShow = null;
      _displayConnected = false;
      _cloudReady = false;
      _channel = null;
      await _stopServer();
      notifyListeners();
      return null;
    }
    return startServer(shopName: shopName);
  }

  /// Starts the local link and returns the pairing QR payload.
  ///
  /// One start at a time: a second one would find the port taken and move to
  /// a port the agent does not know.
  Future<String?> startServer({String? shopName}) {
    if (shopName != null && shopName.trim().isNotEmpty) {
      _shop = shopName.trim();
    }
    return _starting ??= _start().whenComplete(() => _starting = null);
  }

  Future<String?> _start() async {
    final prefs = await SharedPreferences.getInstance();
    _token ??= prefs.getString(_tokenKey);
    if (_token == null || _token!.isEmpty) {
      _token = const Uuid().v4();
      await prefs.setString(_tokenKey, _token!);
    }
    await prefs.setString(_shopKey, _shop);

    // A browser cannot open a server; it only has the internet route.
    if (_server == null && !kIsWeb) {
      try {
        try {
          _server = await HttpServer.bind(
            InternetAddress.anyIPv4,
            CustomerDisplayProtocol.wifiPort,
          );
        } catch (_) {
          _server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
        }
        _port = _server!.port;
        _server!.listen(_onRequest, onError: (Object e) {
          debugPrint('[CustomerDisplay] server error: $e');
        });
      } catch (e) {
        debugPrint('[CustomerDisplay] bind failed: $e');
      }
    }
    if (_server != null) {
      await _refreshLanHosts();
      await _startDiscovery();
      unawaited(_startBle());
    }
    await _openChannel();
    notifyListeners();
    return pairingUri;
  }

  Future<void> markPaired() async {
    _paired = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_pairedKey, true);
    notifyListeners();
  }

  Future<void> unpair() async {
    await clear();
    final channel = _channel;
    if (channel != null) unawaited(_forgetChannel(channel));
    _channel = null;
    _cloudReady = false;
    _paired = false;
    _displayConnected = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pairedKey);
    await prefs.remove(_tokenKey);
    _token = null;
    await _stopServer();
    // Remote QR stays on so Bill Settings can show a fresh connection QR.
    if (_remoteQrEnabled) {
      await startServer(shopName: _shop);
      return;
    }
    notifyListeners();
  }

  /// Push the UPI QR already shown on the cashier sheet. Never throws.
  Future<void> showQr({
    required double amount,
    required String upi,
    String? label,
  }) async {
    if (amount <= 0 || !upi.startsWith('upi://pay?')) return;
    try {
      if (!_loaded) await startIfPaired();
      if (!_remoteQrEnabled && _sockets.isEmpty) return;
      if (_server == null || _channel == null) await startServer();
      final message = CustomerDisplayMessage(
        type: 'show_qr',
        token: _token ?? '',
        shop: _shop,
        amount: amount,
        upi: upi,
        label: label,
        seq: _nextSeq(),
      );
      _lastShow = message;
      await _broadcast(message);
    } catch (e) {
      debugPrint('[CustomerDisplay] showQr skipped: $e');
    }
  }

  Future<void> clear() async {
    if (!_remoteQrEnabled && !_paired && _sockets.isEmpty) return;
    try {
      _lastShow = null;
      await _broadcast(
        CustomerDisplayMessage(
          type: 'clear',
          token: _token ?? '',
          shop: _shop,
          seq: _nextSeq(),
        ),
      );
    } catch (e) {
      debugPrint('[CustomerDisplay] clear skipped: $e');
    }
  }

  Future<void> _onRequest(HttpRequest request) async {
    if (!WebSocketTransformer.isUpgradeRequest(request)) {
      request.response.statusCode = HttpStatus.forbidden;
      await request.response.close();
      return;
    }
    final token = request.uri.queryParameters['token'] ?? '';
    if (_token == null || token != _token) {
      request.response.statusCode = HttpStatus.unauthorized;
      await request.response.close();
      return;
    }
    final socket = await WebSocketTransformer.upgrade(request);
    socket.pingInterval = _ping;
    _sockets.add(socket);
    _displayConnected = true;
    await markPaired();
    socket.add(
      CustomerDisplayProtocol.encode(
        _hello(),
      ),
    );
    final last = _lastShow;
    if (last != null) socket.add(CustomerDisplayProtocol.encode(last));
    socket.listen(
      (_) {},
      onDone: () {
        _sockets.remove(socket);
        _displayConnected = _sockets.isNotEmpty || _bleCentrals.isNotEmpty;
        notifyListeners();
      },
      onError: (_) {
        _sockets.remove(socket);
        _displayConnected = _sockets.isNotEmpty || _bleCentrals.isNotEmpty;
        notifyListeners();
      },
    );
    notifyListeners();
  }

  Future<void> _broadcast(CustomerDisplayMessage message) async {
    final payload = CustomerDisplayProtocol.encode(message);
    // Not awaited: without internet the answer may never come.
    unawaited(_sendCloud(payload));
    for (final socket in List<WebSocket>.from(_sockets)) {
      try {
        socket.add(payload);
      } catch (_) {
        _sockets.remove(socket);
      }
    }
    await _notifyBle(payload);
    _displayConnected = _sockets.isNotEmpty || _bleCentrals.isNotEmpty;
    notifyListeners();
  }

  int _nextSeq() {
    final now = DateTime.now().millisecondsSinceEpoch;
    return _seq = now > _seq ? now : _seq + 1;
  }

  CustomerDisplayMessage _hello() => CustomerDisplayMessage(
    type: 'hello',
    token: _token ?? '',
    shop: _shop,
    seq: _seq,
    cloud: _channel,
  );

  /// Opens the internet route once per account and app start. The first message
  /// removes a QR that a closed app left behind.
  Future<void> _openChannel() async {
    try {
      final channel = await _cloud.channel();
      if (channel == _channel) return;
      _channel = channel;
      _cloudReady = false;
      if (channel == null) return;
      if (_lastShow == null) _nextSeq();
      unawaited(
        _sendCloud(CustomerDisplayProtocol.encode(_lastShow ?? _hello())),
      );
    } catch (e) {
      debugPrint('[CustomerDisplay] internet route skipped: $e');
    }
  }

  Future<void> _sendCloud(String payload) async {
    final channel = _channel;
    if (channel == null) return;
    var ready = true;
    try {
      await _cloud.send(channel, payload);
    } catch (e) {
      debugPrint('[CustomerDisplay] internet route failed: $e');
      ready = false;
    }
    if (channel != _channel || ready == _cloudReady) return;
    _cloudReady = ready;
    notifyListeners();
  }

  Future<void> _forgetChannel(String channel) async {
    try {
      await _cloud.forget(channel);
    } catch (e) {
      debugPrint('[CustomerDisplay] channel not removed: $e');
    }
  }

  Future<void> _startDiscovery() async {
    if (_discovery != null) return;
    try {
      await LanMulticast.acquire();
      _discovery = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        CustomerDisplayProtocol.discoveryPort,
        reuseAddress: true,
      );
      _discovery!.broadcastEnabled = true;
      _announceTimer?.cancel();
      _announceTimer = Timer.periodic(const Duration(seconds: 2), (_) {
        unawaited(_announceDiscovery());
      });
      unawaited(_announceDiscovery());
    } catch (e) {
      debugPrint('[CustomerDisplay] discovery unavailable: $e');
    }
  }

  /// Refresh LAN IP each tick so agents do not keep a stale host after hotspot/Wi‑Fi change.
  Future<void> _announceDiscovery() async {
    final token = _token;
    if (token == null || _port <= 0) return;
    await _refreshLanHosts();
    final host = _host;
    if (host.isEmpty) return;
    final packet = utf8.encode(
      CustomerDisplayProtocol.discoveryPacket(
        token: token,
        host: host,
        port: _port,
      ),
    );
    // A phone sends 255.255.255.255 over mobile data when that is its main
    // connection, so each Wi-Fi / hotspot network is addressed as well.
    for (final target in {
      '255.255.255.255',
      for (final lan in _hosts) CustomerDisplayProtocol.subnetBroadcast(lan),
    }) {
      try {
        _discovery?.send(
          packet,
          InternetAddress(target),
          CustomerDisplayProtocol.discoveryPort,
        );
      } catch (_) {}
    }
  }

  Future<void> _startBle() async {
    if (kIsWeb || _bleStarting) return;
    _bleStarting = true;
    try {
      _ble ??= PeripheralManager();
      final ble = _ble!;
      _bleState ??= ble.stateChanged.listen((event) {
        if (event.state != BluetoothLowEnergyState.poweredOn) {
          // Bluetooth was switched off: advertising has to start again later.
          _bleAdvertising = false;
          _bleCentrals.clear();
          _displayConnected = _sockets.isNotEmpty;
          notifyListeners();
        } else if (!_bleAdvertising && _server != null) {
          unawaited(_startBle());
        }
      });
      if (_bleAdvertising && ble.state == BluetoothLowEnergyState.poweredOn) {
        return;
      }
      if (Platform.isAndroid &&
          ble.state == BluetoothLowEnergyState.unauthorized) {
        await ble.authorize();
      }
      if (ble.state != BluetoothLowEnergyState.poweredOn) {
        try {
          await ble.stateChanged
              .firstWhere(
                (event) =>
                    event.state == BluetoothLowEnergyState.poweredOn ||
                    event.state == BluetoothLowEnergyState.unauthorized,
              )
              .timeout(const Duration(seconds: 5));
        } catch (_) {}
        if (Platform.isAndroid &&
            ble.state == BluetoothLowEnergyState.unauthorized) {
          await ble.authorize();
        }
      }
      if (ble.state != BluetoothLowEnergyState.poweredOn) return;
      await ble.removeAllServices();
      final writeChar = GATTCharacteristic.mutable(
        uuid: UUID.fromString(CustomerDisplayProtocol.bleWriteUuid),
        properties: [
          GATTCharacteristicProperty.write,
          GATTCharacteristicProperty.writeWithoutResponse,
        ],
        permissions: [GATTCharacteristicPermission.write],
        descriptors: [],
      );
      final notifyChar = GATTCharacteristic.mutable(
        uuid: UUID.fromString(CustomerDisplayProtocol.bleNotifyUuid),
        properties: [
          GATTCharacteristicProperty.notify,
          GATTCharacteristicProperty.read,
        ],
        permissions: [GATTCharacteristicPermission.read],
        descriptors: [],
      );
      _notifyChar = notifyChar;
      await ble.addService(
        GATTService(
          uuid: UUID.fromString(CustomerDisplayProtocol.bleServiceUuid),
          isPrimary: true,
          includedServices: [],
          characteristics: [writeChar, notifyChar],
        ),
      );
      await _bleWrites?.cancel();
      _bleWrites = ble.characteristicWriteRequested.listen((event) async {
        try {
          await ble.respondWriteRequest(event.request);
        } catch (_) {}
        final chunk = utf8.decode(event.request.value, allowMalformed: true);
        final complete = _bleChunks.add(chunk);
        if (complete == null) return;
        final message = CustomerDisplayProtocol.decode(complete);
        if (message == null || message.token != _token) return;
        if (!_bleCentrals.contains(event.central)) {
          _bleCentrals.add(event.central);
        }
        if (message.type == 'ping') {
          await _notifyBle(
            CustomerDisplayProtocol.encode(
              CustomerDisplayMessage(type: 'pong', token: _token ?? ''),
            ),
          );
          return;
        }
        await markPaired();
        _displayConnected = true;
        notifyListeners();
        if (message.type == 'hello') {
          await _notifyBle(
            CustomerDisplayProtocol.encode(
              _hello(),
            ),
          );
          final last = _lastShow;
          if (last != null) {
            await _notifyBle(CustomerDisplayProtocol.encode(last));
          }
        }
      });
      await _bleNotify?.cancel();
      _bleNotify = ble.characteristicNotifyStateChanged.listen((event) {
        if (!event.state) {
          _dropCentral(event.central);
        } else if (!_bleCentrals.contains(event.central)) {
          _bleCentrals.add(event.central);
          _displayConnected = true;
          notifyListeners();
        }
      });
      await _bleLinks?.cancel();
      // Only Android reports this; elsewhere the getter throws.
      if (Platform.isAndroid) {
        _bleLinks = ble.connectionStateChanged.listen((event) {
          if (event.state != ConnectionState.disconnected) return;
          _dropCentral(event.central);
        });
      }
      await ble.startAdvertising(
        Advertisement(
          // On Android a name renames the whole phone, and the plugin then waits
          // for a rename that never comes when the phone already has it: from
          // the second start on, the agent could not find this phone. The agent
          // looks for the service id.
          name: Platform.isAndroid ? null : 'CBQR',
          serviceUUIDs: [
            UUID.fromString(CustomerDisplayProtocol.bleServiceUuid),
          ],
        ),
      );
      _bleAdvertising = true;
    } catch (e) {
      debugPrint('[CustomerDisplay] Bluetooth advertise skipped: $e');
    } finally {
      _bleStarting = false;
    }
  }

  void _dropCentral(Central central) {
    if (!_bleCentrals.remove(central)) return;
    _displayConnected = _sockets.isNotEmpty || _bleCentrals.isNotEmpty;
    notifyListeners();
  }

  /// One message at a time: chunks of "clear" and "show_qr" must not mix.
  Future<void> _notifyBle(String payload) =>
      _bleQueue = _bleQueue.then((_) => _sendBle(payload));

  Future<void> _sendBle(String payload) async {
    final ble = _ble;
    final characteristic = _notifyChar;
    if (ble == null || characteristic == null || _bleCentrals.isEmpty) return;
    for (final central in List<Central>.from(_bleCentrals)) {
      try {
        final maxLen = await ble.getMaximumNotifyLength(central);
        final chunks = CustomerDisplayProtocol.chunk(
          payload,
          maxChars: CustomerDisplayProtocol.chunkSizeFor(maxLen),
        );
        for (final chunk in chunks) {
          await ble
              .notifyCharacteristic(
                central,
                characteristic,
                value: Uint8List.fromList(utf8.encode(chunk)),
              )
              .timeout(_bleReply);
        }
      } catch (e) {
        debugPrint('[CustomerDisplay] BLE notify failed: $e');
        _bleCentrals.remove(central);
      }
    }
  }

  Future<void> _refreshLanHosts() async {
    final nextHost = await _localIpv4();
    if (nextHost == null || nextHost.isEmpty) return;
    final ranked = await _localIpv4Candidates();
    final changed = nextHost != _host || ranked.join(',') != _hosts.join(',');
    _hosts = ranked;
    _host = nextHost;
    if (changed) {
      debugPrint('[CustomerDisplay] LAN hosts: $_hosts');
      notifyListeners();
    }
  }

  Future<String?> _localIpv4() async {
    final ranked = await _localIpv4Candidates();
    return ranked.isEmpty ? null : ranked.first;
  }

  Future<List<String>> _localIpv4Candidates() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLinkLocal: false,
      );
      return CustomerDisplayProtocol.rankLanHosts([
        for (final iface in interfaces)
          for (final addr in iface.addresses)
            CustomerDisplayLanAddress(iface.name, addr.address),
      ]);
    } catch (e) {
      debugPrint('[CustomerDisplay] IP lookup failed: $e');
    }
    return const [];
  }

  Future<void> _stopServer() async {
    _announceTimer?.cancel();
    _announceTimer = null;
    _discovery?.close();
    _discovery = null;
    unawaited(LanMulticast.release());
    for (final socket in List<WebSocket>.from(_sockets)) {
      await socket.close();
    }
    _sockets.clear();
    await _server?.close(force: true);
    _server = null;
    _bleCentrals.clear();
    _bleAdvertising = false;
    try {
      await _ble?.stopAdvertising();
      await _ble?.removeAllServices();
    } catch (_) {}
  }
}
