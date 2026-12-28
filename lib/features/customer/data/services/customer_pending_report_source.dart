import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';

import '../../../../common_widgets/file_preview_page.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../shop/data/repositories/shop_repository.dart';
import '../../../shop/domain/entities/shop.dart';
import 'customer_pending_report_service.dart';

/// Builds a customer's pending statement for a preview that is already open.
///
/// Like a bill, the first copy uses the shop details this phone has; when the
/// server copy differs the statement is built again before it can be printed
/// or shared. Read-only. Feature: customer-pending-report.
class CustomerPendingReportSource implements PdfPreviewSource {
  CustomerPendingReportSource({
    required this.customer,
    required this.localizations,
  }) : _shops = ShopRepository().getShopDetailsForPreview,
       _load = CustomerPendingReportService.instance.load;

  @visibleForTesting
  CustomerPendingReportSource.test({
    required this.localizations,
    required ({Future<Shop> first, Future<Shop> current}) Function() shops,
    required Future<CustomerPendingReport> Function(Map<String, dynamic>) load,
  }) : customer = const {},
       _shops = shops,
       _load = load;

  final Map<String, dynamic> customer;
  final AppLocalizations localizations;
  final ({Future<Shop> first, Future<Shop> current}) Function() _shops;
  final Future<CustomerPendingReport> Function(Map<String, dynamic>) _load;

  late CustomerPendingReport _report;
  late Shop _shop;
  late Future<Shop> _current;
  late Uint8List _bytes;

  /// Reminder text, also printed inside the PDF so the single attachment
  /// carries it even when WhatsApp drops a caption. Known after [load].
  String get message {
    final name = _shop.shopName.trim();
    return localizations.customerPendingWhatsAppMessage(
      _report.customerName,
      name.isNotEmpty ? name : (_shop.ownerName ?? '').trim(),
      CustomerPendingReportService.formatAmountGrouped(_report.totalPending),
      CustomerPendingReportService.formatDate(_report.generatedAt),
    );
  }

  @override
  PdfPageFormat get pageFormat => PdfPageFormat.a4;

  @override
  Future<Uint8List> load() async {
    final shops = _shops();
    _current = shops.current;
    _report = await _load(customer);
    return _build(await shops.first);
  }

  @override
  Future<Uint8List?> refreshed() async {
    final shop = await _current;
    return ShopRepository.printsSame(_shop, shop) ? null : _build(shop);
  }

  @override
  Future<Uint8List> bytesFor(PdfPageFormat format) async => _bytes;

  @override
  Future<File> writeFile(Uint8List bytes) async {
    final name = _report.customerName
        .replaceAll(RegExp(r'[^\w\s]'), '')
        .trim()
        .replaceAll(RegExp(r'\s+'), '_');
    final dir = await Directory.systemTemp.createTemp('pending_report_');
    final file = File(
      '${dir.path}/Pending_Report_${name.isEmpty ? 'Customer' : name}.pdf',
    );
    return file.writeAsBytes(bytes);
  }

  Future<Uint8List> _build(Shop shop) async {
    _shop = shop;
    return _bytes = await CustomerPendingReportService.instance.buildPdf(
      _report,
      shop,
      message: message,
    );
  }
}
