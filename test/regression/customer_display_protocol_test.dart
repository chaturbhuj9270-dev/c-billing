import 'dart:convert';
import 'dart:io';

import 'package:c_billing/core/customer_display/customer_display_protocol.dart';
import 'package:c_billing/features/billing/presentation/widgets/bill_payment_qr_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pairing and show_qr round-trip without changing the UPI payload', () {
    final uri = CustomerDisplayProtocol.pairingUri(
      shop: 'Shop',
      token: 'tok',
      host: '10.0.0.4',
      port: 1900,
    );
    final pairing = CustomerDisplayProtocol.parsePairing(uri);
    expect(pairing?.token, 'tok');
    expect(pairing?.port, 1900);
    expect(pairing?.connectionHosts, ['10.0.0.4']);
    expect(CustomerDisplayProtocol.wifiPort, 17890);

    final multi = CustomerDisplayProtocol.parsePairing(
      CustomerDisplayProtocol.pairingUri(
        shop: 'Shop',
        token: 'tok',
        host: '192.168.1.20',
        port: 17890,
        hosts: const ['192.168.1.20', '10.55.0.2'],
      ),
    );
    expect(multi?.connectionHosts, ['192.168.1.20', '10.55.0.2']);
    expect(
      CustomerDisplayProtocol.rankLanHosts(const [
        CustomerDisplayLanAddress('rmnet0', '10.55.0.2'),
        CustomerDisplayLanAddress('wlan0', '192.168.1.20'),
      ]).first,
      '192.168.1.20',
    );

    const upi = 'upi://pay?pa=shop@upi&pn=Shop&am=750.00&cu=INR';
    final message = CustomerDisplayProtocol.decode(
      CustomerDisplayProtocol.encode(
        const CustomerDisplayMessage(
          type: 'show_qr',
          token: 'tok',
          amount: 750,
          upi: upi,
        ),
      ),
    );
    expect(message?.isShowQr, isTrue);
    expect(message?.upi, upi);
  });

  test('Bluetooth chunks fit one packet and survive a lost part', () {
    CustomerDisplayMessage show(double amount) => CustomerDisplayMessage(
      type: 'show_qr',
      token: '541f6230-f99d-4b43-88e9-051225a0441b',
      shop: 'श्री गणेश मेडिकल',
      amount: amount,
      upi: 'upi://pay?pa=shop@upi&pn=Shop&am=$amount&cu=INR',
    );
    // 20 bytes is the smallest packet, 182 what most phones agree on.
    for (final packet in [20, 182]) {
      List<String> chunks(double amount) => CustomerDisplayProtocol.chunk(
        CustomerDisplayProtocol.encode(show(amount)),
        maxChars: CustomerDisplayProtocol.chunkSizeFor(packet),
      );
      for (final chunk in chunks(101)) {
        expect(utf8.encode(chunk).length, lessThanOrEqualTo(packet));
      }
      final buffer = CustomerDisplayChunkBuffer();
      // The first message loses its last part; the next must arrive whole.
      for (final chunk in chunks(101).take(chunks(101).length - 1)) {
        expect(buffer.add(chunk), isNull);
      }
      String? complete;
      for (final chunk in chunks(202)) {
        complete = buffer.add(chunk);
      }
      final message = CustomerDisplayProtocol.decode(complete!);
      expect(message?.amount, 202);
      expect(message?.shop, 'श्री गणेश मेडिकल');
    }
    expect(
      CustomerDisplayProtocol.subnetBroadcast('192.168.43.1'),
      '192.168.43.255',
    );
  });

  test('display push does not change billAmountToPay', () {
    final draft = buildDraftBillForPaymentQr(
      finalAmount: 999,
      totalAmount: 999,
      totalQuantity: 1,
      pendingAmount: 750,
    );
    expect(billAmountToPay(draft), 750);

    final sheet = File(
      'lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart',
    ).readAsStringSync();
    expect(sheet.contains('billAmountToPay(bill)'), isTrue);
    expect(sheet.contains('CustomerDisplayLink.instance.showQr'), isTrue);
    expect(sheet.contains('CustomerTransactionOfflineController'), isTrue);
    final link = File(
      'lib/core/customer_display/customer_display_link.dart',
    ).readAsStringSync();
    expect(link.contains('CustomerTransactionOfflineController'), isFalse);
    expect(link.contains('addPaymentTransaction'), isFalse);
    // A name renames an Android phone and blocks advertising from the second
    // start on, so another phone could never find this one.
    expect(link.contains("name: Platform.isAndroid ? null : 'CBQR'"), isTrue);
    expect(link.contains('socket.pingInterval = _ping'), isTrue);
    expect(link.contains('bill_remote_qr'), isTrue);
    expect(link.contains('setRemoteQrEnabled'), isTrue);
    final remoteToggle = link.substring(
      link.indexOf('Future<String?> setRemoteQrEnabled'),
      link.indexOf('Future<String?> startServer'),
    );
    expect(remoteToggle.contains('unpair()'), isFalse);
    expect(remoteToggle.contains('_stopServer()'), isTrue);
    expect(link.contains('_announceDiscovery'), isTrue);
    expect(link.contains('await _localIpv4()'), isTrue);
    expect(link.contains('rankLanHosts'), isTrue);
    expect(link.contains('LanMulticast.acquire'), isTrue);

    final settings = File(
      'lib/features/billing/presentation/pages/bill_settings_page.dart',
    ).readAsStringSync();
    expect(settings.contains('setRemoteQrEnabled'), isTrue);
    expect(settings.contains('_localizations.enableRemoteQr'), isTrue);
    expect(settings.contains('showRemoteQrPairingSheet'), isTrue);
    final pairing = File(
      'lib/features/billing/presentation/widgets/remote_qr_pairing_sheet.dart',
    ).readAsStringSync();
    expect(pairing.contains('BarcodeWidget'), isTrue);
    expect(pairing.contains('remoteQrHelpMessage'), isTrue);
    expect(pairing.contains('CustomerTransactionOfflineController'), isFalse);
  });
}
