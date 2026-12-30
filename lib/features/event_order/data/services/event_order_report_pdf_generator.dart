import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../../../core/printing/report_layout.dart';
import '../../domain/entities/event_order.dart';
import '../../../shop/domain/entities/shop.dart';

// PDF Report generator for Event Orders / Sales Orders, in the shared report look.
class EventOrderReportPdfGenerator {
  EventOrderReportPdfGenerator._();

  static final _dateFmt = DateFormat('dd MMM yyyy');

  // Generate PDF bytes from a list of event orders.
  static Future<Uint8List> generate({
    required List<EventOrder> orders,
    Shop? shopDetails,
    String? filterDescription,
  }) async {
    double totalAmount = 0;
    double totalAdvance = 0;
    double totalDue = 0;
    for (final o in orders) {
      totalAmount += o.totalAmount;
      totalAdvance += o.advanceAmount;
      totalDue += o.remainingAmount;
    }
    int count(OrderStatus status) =>
        orders.where((o) => o.status == status).length;

    return ReportLayout.tableReport(
      title: 'Orders Report',
      description: filterDescription,
      shop: shopDetails,
      headers: const [
        'Sr',
        'Date',
        'Name',
        'Customer',
        'Contact',
        'Status',
        'Total',
        'Advance',
        'Due',
      ],
      rows: [
        for (final (i, o) in orders.indexed)
          [
            '${i + 1}',
            _dateFmt.format(o.eventDate),
            ReportLayout.clip(o.orderName, indic: 18),
            ReportLayout.clip(o.customerName, indic: 15),
            o.customerContact.isNotEmpty ? o.customerContact : '-',
            o.status.displayName,
            o.totalAmount.toStringAsFixed(2),
            o.advanceAmount.toStringAsFixed(2),
            o.remainingAmount.toStringAsFixed(2),
          ],
      ],
      flex: const {
        0: 0.45,
        1: 1.0,
        2: 2.2,
        3: 1.7,
        4: 1.2,
        5: 1.0,
        6: 1.1,
        7: 1.1,
        8: 1.1,
      },
      stats: [
        ReportStat('Orders', '${orders.length}'),
        ReportStat('Confirmed', '${count(OrderStatus.confirmed)}'),
        ReportStat('Pending', '${count(OrderStatus.pending)}'),
        ReportStat('Delivered', '${count(OrderStatus.delivered)}'),
        ReportStat('Cancelled', '${count(OrderStatus.cancelled)}'),
        ReportStat('Total', ReportLayout.rupees(totalAmount)),
        ReportStat(
          'Advance',
          ReportLayout.rupees(totalAdvance),
          tone: ReportTone.good,
        ),
        ReportStat(
          'Due',
          ReportLayout.rupees(totalDue),
          tone: totalDue > 0 ? ReportTone.bad : ReportTone.normal,
        ),
      ],
      totals: {
        6: ReportLayout.money(totalAmount),
        7: ReportLayout.money(totalAdvance),
        8: ReportLayout.money(totalDue),
      },
      closingTexts: [?shopDetails?.bankName],
      closing: (layout) => [_closing(layout)],
    );
  }

  // Bank details, payment QR and signature lines, once at the end.
  static pw.Widget _closing(ReportLayout layout) {
    final shop = layout.shop;
    final qr = _image(shop?.qrCodeBase64, 52, 52);
    final signature = _image(shop?.signatureBase64, 80, 24);
    final bank = [
      if (shop?.bankName case final v? when v.isNotEmpty) v,
      if (shop?.accountNumber case final v? when v.isNotEmpty) 'A/C: $v',
      if (shop?.ifscCode case final v? when v.isNotEmpty) 'IFSC: $v',
    ];

    pw.Widget signLine(String label, pw.Widget? image) => pw.SizedBox(
      width: 130,
      child: pw.Column(
        children: [
          image ?? pw.SizedBox(height: 24),
          pw.Container(
            margin: const pw.EdgeInsets.only(top: 2, bottom: 3),
            height: 0.6,
            color: PdfColors.grey500,
          ),
          layout.text(label, align: pw.TextAlign.center),
        ],
      ),
    );

    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 16),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          if (qr != null) ...[qr, pw.SizedBox(width: 8)],
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                if (bank.isNotEmpty) layout.text('Bank Details', bold: true),
                for (final line in bank) ...[
                  pw.SizedBox(height: 2),
                  layout.text(line),
                ],
              ],
            ),
          ),
          signLine('Customer Signature', null),
          pw.SizedBox(width: 24),
          signLine('Authorized Signatory', signature),
        ],
      ),
    );
  }

  static pw.Widget? _image(String? base64Image, double width, double height) {
    if (base64Image == null || base64Image.isEmpty) return null;
    try {
      return pw.Image(
        pw.MemoryImage(base64Decode(base64Image)),
        fit: pw.BoxFit.contain,
        width: width,
        height: height,
      );
    } catch (e) {
      debugPrint('[EventOrderReport] Failed to decode image: $e');
      return null;
    }
  }

  // Save PDF to file and return the file.
  static Future<File> saveToFile(Uint8List pdfBytes) async {
    final tempDir = await getTemporaryDirectory();
    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final file = File('${tempDir.path}/order_report_$timestamp.pdf');
    await file.writeAsBytes(pdfBytes);
    debugPrint('[EventOrderReport] Saved to: ${file.path}');
    return file;
  }
}
