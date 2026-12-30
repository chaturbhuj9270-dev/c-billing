import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../billing/offline/controllers/bill_offline_controller.dart';
import '../../../billing/offline/entities/bill_entity.dart';
import '../../../event_order/domain/entities/event_order.dart';
import '../../../event_order/offline/controllers/event_order_offline_controller.dart';
import '../../../event_order/offline/entities/event_order_entity.dart';
import '../../../shop/domain/entities/shop.dart';
import '../../../../core/printing/report_layout.dart';
import '../../../../core/printing/upi_payment_uri.dart';

/// One unpaid bill in the report.
class PendingBillRow {
  final String billNo;
  final DateTime date;
  final double total;
  final double paid;
  final double pending;

  const PendingBillRow({
    required this.billNo,
    required this.date,
    required this.total,
    required this.paid,
    required this.pending,
  });
}

/// One event / sales order with a balance due.
class PendingEventRow {
  final String name;
  final DateTime date;
  final double total;
  final double paid;
  final double pending;

  const PendingEventRow({
    required this.name,
    required this.date,
    required this.total,
    required this.paid,
    required this.pending,
  });
}

/// Pending-amount statement for one customer.
///
/// READ-ONLY: it only reads bills / event orders and takes the customer's
/// pending total from the ledger value the customer list already shows. It
/// never writes ledger entries or changes any balance.
class CustomerPendingReport {
  final String customerName;
  final String phone;
  final DateTime generatedAt;
  final List<PendingBillRow> bills;
  final List<PendingEventRow> events;

  /// Total pending exactly as shown on the customer card (ledger value).
  final double totalPending;

  const CustomerPendingReport({
    required this.customerName,
    required this.phone,
    required this.generatedAt,
    required this.bills,
    required this.events,
    required this.totalPending,
  });

  double get billsListedTotal => bills.fold(0.0, (t, b) => t + b.pending);
  double get eventsListedTotal => events.fold(0.0, (t, e) => t + e.pending);

  /// Part of the pending total that is not an open bill / event (for example
  /// an opening balance or a manual adjustment) so the statement always adds
  /// up to the ledger.
  double get otherAmount => totalPending - billsListedTotal - eventsListedTotal;

  bool get hasOther => otherAmount.abs() >= 0.01;
}

class CustomerPendingReportService {
  CustomerPendingReportService._();
  static final CustomerPendingReportService instance =
      CustomerPendingReportService._();

  static final DateFormat _dateFmt = DateFormat('dd MMM yyyy');

  /// A slow / blocked local query must never keep the report loader spinning;
  /// the statement then still adds up to the ledger through the "Other" row.
  static const Duration _queryTimeout = Duration(seconds: 8);

  /// Rupee amount for messages: no decimals when whole.
  static String formatAmount(double amount) {
    return amount == amount.roundToDouble()
        ? amount.toStringAsFixed(0)
        : amount.toStringAsFixed(2);
  }

  static String formatDate(DateTime date) => _dateFmt.format(date);

  /// Amount for the WhatsApp text with thousands separators (2,500 / 1,25,000).
  static String formatAmountGrouped(double amount) {
    final whole = formatAmount(amount.abs());
    final parts = whole.split('.');
    var digits = parts[0];
    final sign = amount < 0 ? '-' : '';
    if (digits.length <= 3) {
      return '$sign$whole';
    }
    final last3 = digits.substring(digits.length - 3);
    var rest = digits.substring(0, digits.length - 3);
    final groups = <String>[];
    while (rest.length > 2) {
      groups.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) groups.insert(0, rest);
    final grouped = '${groups.join(',')},$last3';
    return parts.length > 1 ? '$sign$grouped.${parts[1]}' : '$sign$grouped';
  }

  /// Builds the report for a customer map from the customer list.
  Future<CustomerPendingReport> load(Map<String, dynamic> customer) async {
    final name = '${customer['firstName'] ?? ''} ${customer['lastName'] ?? ''}'
        .trim();
    final serverId = (customer['serverId'] ?? '').toString();
    final localId = (customer['localId'] ?? '').toString();
    final listId = (customer['id'] ?? '').toString();
    final total = (customer['currentPendingAmount'] as num?)?.toDouble() ?? 0.0;

    final billIds = <String>{
      listId,
      serverId,
      localId,
      if (int.tryParse(localId) != null) 'local_$localId',
    }..removeWhere((id) => id.isEmpty);

    final eventIds = <String>{
      serverId,
      if (int.tryParse(localId) != null) 'local_$localId',
    }..removeWhere((id) => id.isEmpty);

    // One SQL query each, filtered to this customer's open rows. Loading every
    // bill / event (with items) per id made the report slow and time out.
    final results = await Future.wait([
      BillOfflineController.instance
          .getOpenBillsByCustomerIds(billIds)
          .timeout(_queryTimeout)
          .catchError((Object e) {
            debugPrint('[PendingReport] bills failed: $e');
            return <BillEntity>[];
          }),
      EventOrderOfflineController.instance
          .getOpenEventOrdersByCustomerIds(eventIds)
          .timeout(_queryTimeout)
          .catchError((Object e) {
            debugPrint('[PendingReport] events failed: $e');
            return <EventOrderEntity>[];
          }),
    ]);

    final bills = <int, PendingBillRow>{};
    for (final bill in results[0] as List<BillEntity>) {
      if (bill.pendingAmount <= 0.009) continue;
      bills[bill.id] = PendingBillRow(
        billNo: '#${bill.id}',
        date: bill.billDate,
        total: bill.finalAmount,
        paid: bill.paidAmount,
        pending: bill.pendingAmount,
      );
    }

    final events = <int, PendingEventRow>{};
    for (final order in results[1] as List<EventOrderEntity>) {
      if (order.status == OrderStatus.cancelled.index ||
          order.status == OrderStatus.convertedToBill.index) {
        continue;
      }
      if (order.remainingAmount <= 0.009) continue;
      events[order.id] = PendingEventRow(
        name: order.orderName,
        date: order.eventDate,
        total: order.totalAmount,
        paid: order.advanceAmount,
        pending: order.remainingAmount,
      );
    }

    final billRows = bills.values.toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final eventRows = events.values.toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    return CustomerPendingReport(
      customerName: name,
      phone: (customer['contact'] ?? '').toString(),
      generatedAt: DateTime.now(),
      bills: billRows,
      events: eventRows,
      totalPending: total,
    );
  }

  /// A4 statement PDF. [message] (the reminder text sent to the customer) is
  /// printed in a box under the customer details so the single PDF attachment
  /// carries the message too (WhatsApp drops the caption of a shared PDF).
  Future<Uint8List> buildPdf(
    CustomerPendingReport report,
    Shop shop, {
    String? message,
  }) async {
    final note = (message ?? '').trim().replaceAll('\u20B9', 'Rs.');
    String cell(double v) => ReportLayout.money(v);

    final billHeaders = ['Bill', 'Date', 'Bill Total', 'Received', 'Pending'];
    final billRows = [
      for (final b in report.bills)
        [b.billNo, formatDate(b.date), cell(b.total), cell(b.paid), cell(b.pending)],
    ];
    final orderHeaders = ['Order', 'Date', 'Total', 'Advance', 'Pending'];
    final orderRows = [
      for (final e in report.events)
        [e.name, formatDate(e.date), cell(e.total), cell(e.paid), cell(e.pending)],
    ];
    const flex = {0: 2.4, 1: 1.2, 2: 1.2, 3: 1.2, 4: 1.2};
    final customerLabel = report.customerName.isEmpty
        ? '-'
        : report.customerName;
    final total = ReportLayout.rupees(report.totalPending);

    final layout = await ReportLayout.prepare(
      title: 'Pending Amount Statement',
      description: 'As on ${formatDate(report.generatedAt)}',
      shop: shop,
      tables: [billHeaders, ...billRows, orderHeaders, ...orderRows],
      texts: [customerLabel, note],
      cellSize: 9,
    );

    final upi = (shop.upiId ?? '').trim();
    final showQr = upi.isNotEmpty && report.totalPending > 0;
    final qrData = showQr
        ? buildUpiPaymentUri(
            upiId: upi,
            payeeName: upiPayeeName(
              accountHolderName: shop.accountHolderName,
              shopName: shop.shopName,
            ),
            amount: report.totalPending,
            note: 'Pending dues',
          )
        : null;

    return layout.save(
      content: [
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            layout.text('Statement for', color: PdfColors.grey700),
            pw.SizedBox(height: 2),
            layout.text(customerLabel, size: 14, bold: true),
            if (report.phone.isNotEmpty) ...[
              pw.SizedBox(height: 2),
              layout.text(report.phone),
            ],
          ],
        ),
        pw.SizedBox(height: 10),
        layout.statStrip([
          if (report.bills.isNotEmpty)
            ReportStat('Pending Bills', '${report.bills.length}'),
          if (report.events.isNotEmpty)
            ReportStat('Pending Orders', '${report.events.length}'),
          ReportStat('Total Pending', total, tone: ReportTone.bad),
        ]),
        if (note.isNotEmpty)
          pw.Container(
            padding: const pw.EdgeInsets.fromLTRB(10, 8, 10, 8),
            decoration: pw.BoxDecoration(
              border: pw.Border(
                left: pw.BorderSide(color: ReportLayout.accent, width: 2),
              ),
            ),
            child: layout.text(note, size: 10, lineSpacing: 2),
          ),
        if (report.bills.isNotEmpty) ...[
          layout.sectionTitle('Pending Bills'),
          layout.sectionTable(billHeaders, billRows, flex: flex),
        ],
        if (report.events.isNotEmpty) ...[
          layout.sectionTitle('Pending Orders'),
          layout.sectionTable(orderHeaders, orderRows, flex: flex),
        ],
        if (report.hasOther) ...[
          layout.sectionTitle('Other'),
          layout.sectionTable(
            const ['Description', 'Amount'],
            [
              ['Opening balance / adjustments', cell(report.otherAmount)],
            ],
            flex: const {0: 6, 1: 1.2},
          ),
        ],
        pw.SizedBox(height: 14),
        // The amount to pay stays on one page with the QR that pays it.
        pw.Inseparable(
          child: pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: ReportLayout.accent, width: 1),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Row(
              children: [
                if (qrData != null) ...[
                  pw.BarcodeWidget(
                    barcode: pw.Barcode.qrCode(),
                    data: qrData,
                    width: 80,
                    height: 80,
                  ),
                  pw.SizedBox(width: 12),
                  pw.Expanded(
                    child: layout.text(
                      'Scan to pay $total via UPI\n$upi',
                      size: 9,
                    ),
                  ),
                ] else
                  pw.Spacer(),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    layout.text('TOTAL PENDING', bold: true),
                    pw.SizedBox(height: 3),
                    layout.text(
                      total,
                      size: 16,
                      bold: true,
                      color: PdfColors.red800,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        pw.SizedBox(height: 12),
        layout.text(
          'Kindly clear the pending amount at the earliest. Thank you!',
          color: PdfColors.grey700,
        ),
      ],
    );
  }
}
