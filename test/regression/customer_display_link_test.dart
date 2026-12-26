// Cashier side of the QR agent link, over real sockets. Feature: customer-qr-display.
import 'dart:async';
import 'dart:io';

import 'package:c_billing/core/customer_display/customer_display_cloud.dart';
import 'package:c_billing/core/customer_display/customer_display_link.dart';
import 'package:c_billing/core/customer_display/customer_display_protocol.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeCloud implements CustomerDisplayCloud {
  FakeCloud({this.id = 'channel-1', this.hang = false});
  String? id;
  final bool hang;
  final sent = <CustomerDisplayMessage>[];
  final forgotten = <String>[];

  @override
  Future<String?> channel() async => id;
  @override
  Future<void> send(String channel, String payload) async {
    sent.add(CustomerDisplayProtocol.decode(payload)!);
    if (hang) await Completer<void>().future;
  }

  @override
  Future<void> forget(String channel) async => forgotten.add(channel);
}

const upi = 'upi://pay?pa=shop@upi&pn=Shop&am=750.00&cu=INR';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // The test binding blocks sockets by default.
  setUp(() => HttpOverrides.global = null);

  late CustomerDisplayLink link;
  tearDown(() => link.setRemoteQrEnabled(false));

  Future<(WebSocket, List<CustomerDisplayMessage>)> agent(String token) async {
    final port = CustomerDisplayProtocol.parsePairing(link.pairingUri!)!.port;
    final socket = await WebSocket.connect('ws://127.0.0.1:$port?token=$token');
    final got = <CustomerDisplayMessage>[];
    socket.listen((e) => got.add(CustomerDisplayProtocol.decode('$e')!));
    return (socket, got);
  }

  Future<void> settle() => Future.delayed(const Duration(milliseconds: 150));

  test('after an app restart View QR reaches the paired agent', () async {
    // Paired earlier; Bill Settings was not opened since.
    SharedPreferences.setMockInitialValues({
      'customer_display_paired': true,
      'customer_display_token': 'tok',
      'bill_remote_qr': true,
    });
    final cloud = FakeCloud();
    link = CustomerDisplayLink.forTest(cloud);
    await link.showQr(amount: 750, upi: upi, label: 'Bill 7');
    final (socket, got) = await agent('tok');
    await settle();
    expect(got.map((m) => m.type), ['hello', 'show_qr']);
    expect(got.last.amount, 750);
    expect(got.last.upi, upi);
    expect(got.first.cloud, 'channel-1');

    await link.clear();
    await settle();
    expect(got.last.type, 'clear');
    expect(got.last.seq, greaterThan(got[1].seq!));
    // Same state on the internet route.
    expect(cloud.sent.last.type, 'clear');
    expect(cloud.sent.firstWhere((m) => m.type == 'show_qr').upi, upi);
    await socket.close();
  });

  test('two starts at once use one server', () async {
    SharedPreferences.setMockInitialValues({
      'customer_display_token': 'tok',
      'bill_remote_qr': true,
    });
    link = CustomerDisplayLink.forTest(FakeCloud());
    final uris = await Future.wait([
      link.startIfPaired().then((_) => link.pairingUri),
      link.showQr(amount: 5, upi: upi).then((_) => link.pairingUri),
      link.startServer(shopName: 'Shop'),
    ]);
    final ports = {
      for (final uri in uris) CustomerDisplayProtocol.parsePairing(uri!)!.port,
    };
    expect(ports, hasLength(1));
    final pairing = CustomerDisplayProtocol.parsePairing(link.pairingUri!)!;
    expect(pairing.port, ports.single);
    expect(pairing.cloud, 'channel-1');
  });

  test('no internet: View QR does not wait for it', () async {
    SharedPreferences.setMockInitialValues({'bill_remote_qr': true});
    link = CustomerDisplayLink.forTest(FakeCloud(hang: true));
    await link.showQr(amount: 5, upi: upi).timeout(const Duration(seconds: 5));
    expect(link.isCloudReady, isFalse);
  });

  test('off means off, also for a shop that paired before', () async {
    SharedPreferences.setMockInitialValues({
      'customer_display_paired': true,
      'customer_display_token': 'tok',
      'bill_remote_qr': false,
    });
    final cloud = FakeCloud();
    link = CustomerDisplayLink.forTest(cloud);
    await link.showQr(amount: 5, upi: upi);
    expect(link.pairingUri, isNull);
    expect(cloud.sent, isEmpty);
  });

  test('disconnecting the agent gives up the old channel', () async {
    SharedPreferences.setMockInitialValues({'bill_remote_qr': true});
    final cloud = FakeCloud();
    link = CustomerDisplayLink.forTest(cloud);
    await link.startIfPaired();
    await settle();
    expect(link.isCloudReady, isTrue);
    cloud.id = 'channel-2';
    await link.unpair();
    expect(cloud.forgotten, ['channel-1']);
    expect(link.pairingUri, contains('channel-2'));
  });

  test('a browser pairs with the internet route only', () {
    final uri = CustomerDisplayProtocol.pairingUri(
      shop: 'Shop',
      token: 'tok',
      host: '',
      port: 0,
      cloud: 'channel-1',
    );
    final pairing = CustomerDisplayProtocol.parsePairing(uri)!;
    expect(pairing.isLocal, isFalse);
    expect(pairing.cloud, 'channel-1');
    expect(pairing.connectionHosts, isEmpty);
    expect(CustomerDisplayProtocol.parsePairing('cbqr://pair?token=t'), isNull);
  });

  test('every start and sign-in opens the link', () {
    final main = File('lib/main.dart').readAsStringSync();
    final start = main.substring(main.indexOf('Future<void> syncAfterLogin()'));
    expect(
      start.substring(0, start.indexOf('\n}')),
      contains('CustomerDisplayLink.instance.startIfPaired()'),
    );
  });

  test('the display code never touches bills or the ledger', () {
    for (final file in Directory('lib/core/customer_display').listSync()) {
      final source = File(file.path).readAsStringSync();
      expect(source, isNot(contains('OfflineController')), reason: file.path);
      expect(source, isNot(contains('LocalDatabase')), reason: file.path);
    }
  });
}
