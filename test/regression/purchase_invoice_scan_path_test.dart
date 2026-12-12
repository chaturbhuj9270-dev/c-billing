import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Static-path guards: scanner confirm must stock via processPurchase only,
/// never touch the customer ledger, and must not use Gemini.
void main() {
  group('purchase-invoice-scan path', () {
    late String pageSource;
    late String serviceSource;

    setUpAll(() {
      pageSource = File(
        'lib/features/inventory_management/presentation/pages/invoice_scanner_page.dart',
      ).readAsStringSync();
      serviceSource =
          File('lib/core/services/invoice_scanner_service.dart').readAsStringSync();
    });

    test('confirm uses InventoryIntegrationService.processPurchase', () {
      expect(pageSource, contains('InventoryIntegrationService.instance.processPurchase'));
    });

    test('does not write customer ledger', () {
      expect(pageSource.contains('CustomerTransactionOfflineController'), isFalse);
      expect(pageSource.contains('addBillTransaction'), isFalse);
      expect(pageSource.contains('receivePayment'), isFalse);
    });

    test('persists product customFieldsJson for new products', () {
      expect(pageSource, contains('customFieldsJson'));
      expect(pageSource, contains('InvoiceCustomFields.ensureColumnsAndValues'));
    });

    test('scanner service is free on-device OCR (no Gemini)', () {
      expect(serviceSource.contains('google_generative_ai'), isFalse);
      expect(serviceSource.contains('GenerativeModel'), isFalse);
      expect(serviceSource.contains('gemini'), isFalse);
      expect(serviceSource, contains('OnDeviceInvoiceOcr'));
      expect(serviceSource, contains('scanPdf'));
    });

    test('pubspec does not depend on google_generative_ai for this flow', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec.contains('google_generative_ai'), isFalse);
      expect(pubspec, contains('google_mlkit_text_recognition'));
      expect(pubspec, contains('file_picker'));
    });
  });
}
