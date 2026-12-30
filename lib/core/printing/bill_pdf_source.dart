import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';

import '../../common_widgets/file_preview_page.dart';
import '../../features/shop/data/repositories/shop_repository.dart';
import '../../features/shop/domain/entities/shop.dart';
import '../database/local_import.dart';
import 'models/print_bill_data.dart';
import 'receipt_font.dart';
import 'report_branding_footer.dart';
import 'services/pdf_bill_service.dart';

/// Builds a bill or quotation PDF for a preview that is already open.
///
/// The first copy uses the shop details on this phone, so it never waits for
/// the network. The server is asked at the same time; when something printed
/// (for example the payment QR) has changed, the bill is built again before it
/// can be printed or shared. Feature: print-formats.
class BillPdfSource implements PdfPreviewSource {
  BillPdfSource({
    required this.billData,
    required ShopRepository shopRepository,
    PdfBillService? service,
  }) : _shops = shopRepository.getShopDetailsForPreview,
       _service = service ?? PdfBillService();

  @visibleForTesting
  BillPdfSource.test({
    required this.billData,
    required ({Future<Shop> first, Future<Shop> current}) Function() shops,
  }) : _shops = shops,
       _service = PdfBillService();

  /// Builds an unused sample while a billing screen opens, so the first bill
  /// finds everything ready: column settings, fonts, logo, shop pictures and
  /// the Marathi/Hindi shop texts. Pass no [shop] while it is still loading.
  static Future<void> warmUp([Shop shop = Shop.empty]) async {
    try {
      await ReceiptFont.theme();
      await ReportBrandingFooter.ensureLogoLoaded();
      await PdfBillService().buildPdfBytes(
        billData: PrintBillData(
          billNumber: '1',
          dateTime: DateTime.now(),
          items: const [
            PrintBillItem(name: 'A', quantity: 1, rate: 1, amount: 1),
          ],
          subtotal: 1,
          grandTotal: 1,
          pendingAmount: 1,
        ),
        shopDetails: shop,
      );
    } catch (e) {
      debugPrint('[BillPdfSource] warm up skipped: $e');
    }
  }

  final PrintBillData billData;
  final PdfBillService _service;
  final ({Future<Shop> first, Future<Shop> current}) Function() _shops;

  late Shop _shop;
  late Future<Shop> _current;
  late Uint8List _bytes;
  late bool _isPos;

  @override
  PdfPageFormat? pageFormat;

  @override
  Future<Uint8List> load() async {
    final shops = _shops();
    _current = shops.current;
    final format = await _service.resolvePrintPageFormat(billData);
    pageFormat = format;
    _isPos = format.width == PdfPageFormat.roll80.width;
    _shop = await shops.first;
    return _bytes = await _build(_shop);
  }

  @override
  Future<Uint8List?> refreshed() async {
    final shop = await _current;
    if (ShopRepository.printsSame(_shop, shop)) return null;
    _shop = shop;
    return _bytes = await _build(shop);
  }

  /// A Normal A4 bill does not depend on the chosen paper, and neither does a
  /// receipt on the roll it was built for.
  @override
  Future<Uint8List> bytesFor(PdfPageFormat format) async {
    if (!_isPos ||
        PdfBillService.posPageFormat(format) ==
            PdfBillService.posPageFormat(PdfPageFormat.roll80)) {
      return _bytes;
    }
    return _service.buildPdfBytesForPageFormat(
      billData: billData,
      shopDetails: _shop,
      pageFormat: format,
    );
  }

  @override
  Future<File> writeFile(Uint8List bytes) =>
      _service.writePdfFile(billData, bytes);

  // Before the first download after sign-in goes on, so the bill never waits.
  Future<Uint8List> _build(Shop shop) => LocalImport.first(
    () => _service.buildPdfBytes(billData: billData, shopDetails: shop),
  );
}
