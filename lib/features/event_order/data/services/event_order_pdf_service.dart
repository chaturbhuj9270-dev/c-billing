import 'dart:io';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show FontWeight;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';

import '../../domain/entities/event_order.dart';
import '../../domain/entities/order_item.dart';
import '../../../shop/domain/entities/shop.dart';
import '../../../../core/printing/indic_pdf_table.dart';
import '../../../../core/printing/indic_pdf_text.dart';
import '../../../../core/printing/models/print_bill_data.dart';
import '../../../../core/printing/report_branding_footer.dart';
import '../../../../core/printing/services/pdf_bill_service.dart';
import 'event_order_format_settings.dart';
import 'package:c_billing/core/theme/app_theme.dart';

// Service for generating PDF for Event Orders / Sales Orders
class EventOrderPdfService {
  static final EventOrderPdfService _instance =
      EventOrderPdfService._internal();
  factory EventOrderPdfService() => _instance;
  EventOrderPdfService._internal();

  bool _isGenerating = false;

  /// Devanagari cache for Normal A4 invoices (POS uses [PdfBillService]).
  IndicPdfTextCache? _indic;

  pw.Widget _t(
    String text, {
    pw.TextStyle? style,
    pw.TextAlign? textAlign,
    int? maxLines,
  }) {
    final cache = _indic;
    if (cache == null) {
      return pw.Text(
        text,
        style: style,
        textAlign: textAlign,
        maxLines: maxLines,
      );
    }
    return cache.text(
      text,
      style: style,
      textAlign: textAlign,
      maxLines: maxLines,
      asciiSafe: IndicPdfTable.pdfSafe,
    );
  }

  Future<IndicPdfTextCache> _warmA4Indic(EventOrder order, Shop shop) async {
    final shopUpper =
        shop.shopName.isNotEmpty ? shop.shopName.toUpperCase() : 'BUSINESS';
    final customerUpper = order.customerName.toUpperCase();
    final texts = <String>[
      shop.shopName,
      shopUpper,
      shop.address,
      order.orderName,
      '${order.orderName} (Main)',
      order.customerName,
      customerUpper,
      if (order.customerAddress != null) order.customerAddress!,
      for (final i in order.items) i.productName,
      for (final s in order.subEvents) s.name,
      for (final c in order.serviceCharges)
        if (c.description.trim().isNotEmpty) c.description,
    ];
    final cache = IndicPdfTextCache();
    await cache.warm(
      texts.map(IndicPdfTable.pdfSafe),
      fontSizes: const [7, 8, 9, 10, 11, 12, 13, 14],
      fontWeights: const [FontWeight.w400, FontWeight.w700],
    );
    _indic = cache;
    return cache;
  }

  // Reset the generating flag - useful for error recovery
  void resetGeneratingState() {
    _isGenerating = false;
  }

  // Check if PDF generation is in progress
  bool get isGenerating => _isGenerating;

  // Whether invoices are currently set to the POS (thermal) format.
  Future<bool> isPosFormat() async => EventOrderFormatSettings.isPosFormat(
    await EventOrderFormatSettings.getFormatType(),
  );

  // Paper hint for the system print dialog: 80mm roll for POS, A4 otherwise.
  Future<PdfPageFormat> resolvePrintPageFormat() async =>
      await isPosFormat() ? PdfPageFormat.roll80 : PdfPageFormat.a4;

  // Maps an event / sales order onto the billing print model so the POS
  // receipt and the billing "normal bill" layout can render it.
  PrintBillData createPrintData(EventOrder order, {String format = 'pos'}) {
    final isEvent = order.orderType == OrderType.event;
    final items = <PrintBillItem>[];

    if (order.eventCharges > 0) {
      items.add(
        PrintBillItem(
          name: 'Event Charges',
          quantity: 1,
          rate: order.eventCharges,
          amount: order.eventCharges,
        ),
      );
    }
    for (final sub in order.subEvents) {
      if (sub.charges > 0) {
        items.add(
          PrintBillItem(
            name: '${sub.name} (${DateFormat('dd MMM').format(sub.date)})',
            quantity: 1,
            rate: sub.charges,
            amount: sub.charges,
          ),
        );
      }
    }
    for (final charge in order.serviceCharges.where((c) => c.isValid)) {
      items.add(
        PrintBillItem(
          name: charge.description,
          quantity: 1,
          rate: charge.amount,
          amount: charge.amount,
        ),
      );
    }
    for (final item in order.items) {
      items.add(PrintBillItem.fromOrderItem(item));
    }

    // Same totals as the A4 invoice (includes named other service charges).
    final chargesTotal =
        order.eventCharges +
        order.subEvents.fold<double>(0.0, (t, e) => t + e.charges);
    final serviceChargesTotal = order.serviceCharges.fold<double>(
      0.0,
      (t, c) => t + (c.isValid ? c.amount : 0.0),
    );
    final itemsSubtotal = order.items.fold<double>(
      0.0,
      (t, i) => t + i.subtotal,
    );
    final itemsDiscount = order.items.fold<double>(
      0.0,
      (t, i) => t + i.discountAmount,
    );
    final cgst = order.items.fold<double>(0.0, (t, i) => t + i.cgstAmount);
    final sgst = order.items.fold<double>(0.0, (t, i) => t + i.sgstAmount);
    final itemsTotal = order.items.fold<double>(0.0, (t, i) => t + i.total);
    final grandTotal = chargesTotal + serviceChargesTotal + itemsTotal;
    final balanceDue = grandTotal - order.advanceAmount;

    // Effective tax rate on the taxed part of the order (items can differ).
    double rate(double amount, double Function(OrderItem) percentOf) {
      final base = order.items
          .where((i) => percentOf(i) > 0)
          .fold<double>(0.0, (t, i) => t + (i.subtotal - i.discountAmount));
      return base > 0 ? amount / base * 100 : 0.0;
    }

    return PrintBillData(
      billNumber: order.orderName,
      numberLabelText: isEvent ? 'Event' : 'Order',
      documentTitle: isEvent ? 'EVENT INVOICE' : 'ORDER INVOICE',
      formatOverride: format,
      dateTime: order.createdAt,
      eventOrderDate: order.eventDate,
      customerName: order.customerName,
      customerPhone: order.customerContact,
      items: items,
      subtotal: chargesTotal + itemsSubtotal,
      discountAmount: itemsDiscount > 0 ? itemsDiscount : null,
      grandTotal: grandTotal,
      notes: order.notes,
      paidAmount: order.advanceAmount,
      pendingAmount: balanceDue > 0 ? balanceDue : 0,
      qrAmountOverride: balanceDue > 0 ? balanceDue : 0,
      isGstApplied: cgst + sgst > 0,
      cgstPercent: rate(cgst, (i) => i.cgstPercent),
      sgstPercent: rate(sgst, (i) => i.sgstPercent),
      cgstAmount: cgst,
      sgstAmount: sgst,
      totalTaxAmount: cgst + sgst,
    );
  }

  // Generate PDF document for an Event Order. Uses the format chosen in the
  // Event/Order settings: POS receipt (billing layout) or the A4 invoice.
  Future<pw.Document> generateEventOrderPdf({
    required EventOrder order,
    required Shop shopDetails,
  }) async {
    if (await isPosFormat()) {
      return PdfBillService().generateBillPdf(
        billData: createPrintData(order, format: 'pos'),
        shopDetails: shopDetails,
      );
    }
    return generateA4EventOrderPdf(order: order, shopDetails: shopDetails);
  }

  // POS receipt bytes for a specific paper size (system print dialog).
  Future<Uint8List> buildPosPdfBytes({
    required EventOrder order,
    required Shop shopDetails,
    required PdfPageFormat pageFormat,
  }) {
    return PdfBillService().buildPdfBytesForPageFormat(
      billData: createPrintData(order, format: 'pos'),
      shopDetails: shopDetails,
      pageFormat: pageFormat,
    );
  }

  // The original A4 event/order invoice ("Normal Bill").
  Future<pw.Document> generateA4EventOrderPdf({
    required EventOrder order,
    required Shop shopDetails,
  }) async {
    final pdf = pw.Document();
    final dateFormatter = DateFormat('dd MMM yyyy, hh:mm a');
    // Keep cache reachable through Document.save() page build (same as bills).
    final indic = await _warmA4Indic(order, shopDetails);
    await ReportBrandingFooter.ensureLogoLoaded();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(12),
        build: (context) {
          _indic = indic;
          return _buildOrderContent(order, shopDetails, dateFormatter);
        },
      ),
    );

    return pdf;
  }

  // Build the main content of the PDF - Compact Professional UI
  pw.Widget _buildOrderContent(
    EventOrder order,
    Shop shopDetails,
    DateFormat dateFormatter,
  ) {
    final isEvent = order.orderType == OrderType.event;
    final primaryColor = PdfColor.fromHex('#1A1A1A');
    final accentColor = PdfColor.fromHex('#4A4A4A');
    final lightBg = PdfColor.fromHex('#F8F9FA');
    final borderSide = pw.BorderSide(color: primaryColor, width: 0.8);
    final thinBorder = pw.BorderSide(
      color: PdfColor.fromInt(AppTheme.grey400.toARGB32()),
      width: 0.5,
    );

    // Calculate totals
    final subEventsTotal = order.subEvents.fold(
      0.0,
      (total, e) => total + e.charges,
    );
    final mainEventCharges = order.eventCharges;
    final allEventsTotal = mainEventCharges + subEventsTotal;
    final serviceChargesTotal = order.serviceCharges.fold(
      0.0,
      (total, c) => total + (c.isValid ? c.amount : 0.0),
    );
    final productsTotal = order.items.fold(
      0.0,
      (total, item) => total + item.total,
    );
    final grandTotal = allEventsTotal + serviceChargesTotal + productsTotal;
    final balanceDue = grandTotal - order.advanceAmount;

    return pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: primaryColor, width: 1.2),
          ),
          child: pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            children: [
          // ═══════════════════════════════════════════════════════════════ ROW 1: COMPACT HEADER (Logo | Shop Info | Invoice Type | GSTIN) ═════════════════════════════════════════════════...
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 10),
            decoration: pw.BoxDecoration(color: primaryColor),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                // Logo
                if (shopDetails.shopLogoBase64 != null &&
                    shopDetails.shopLogoBase64!.isNotEmpty)
                  _buildSafeImage(
                    base64String: shopDetails.shopLogoBase64!,
                    width: 36,
                    height: 36,
                    margin: const pw.EdgeInsets.only(right: 8),
                    decoration: pw.BoxDecoration(
                      color: PdfColor.fromInt(AppTheme.white.toARGB32()),
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    padding: const pw.EdgeInsets.all(2),
                  ),
                // Shop Info
                pw.Expanded(
                  flex: 4,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    mainAxisSize: pw.MainAxisSize.min,
                    children: [
                      _t(
                        shopDetails.shopName.isNotEmpty
                            ? shopDetails.shopName.toUpperCase()
                            : 'BUSINESS',
                        style: pw.TextStyle(
                          fontSize: 13,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColor.fromInt(AppTheme.white.toARGB32()),
                          letterSpacing: 0.8,
                        ),
                      ),
                      if (shopDetails.address.isNotEmpty)
                        _t(
                          shopDetails.address,
                          style: pw.TextStyle(
                            fontSize: 7,
                            color: PdfColor.fromInt(
                              AppTheme.grey300.toARGB32(),
                            ),
                          ),
                          maxLines: 1,
                        ),
                      pw.Row(
                        children: [
                          if (shopDetails.phone.isNotEmpty)
                            pw.Text(
                              shopDetails.phone,
                              style: pw.TextStyle(
                                fontSize: 7,
                                color: PdfColor.fromInt(
                                  AppTheme.grey300.toARGB32(),
                                ),
                              ),
                            ),
                          if (shopDetails.phone.isNotEmpty &&
                              shopDetails.email != null &&
                              shopDetails.email!.isNotEmpty)
                            pw.Text(
                              ' | ',
                              style: pw.TextStyle(
                                fontSize: 7,
                                color: PdfColor.fromInt(
                                  AppTheme.grey.toARGB32(),
                                ),
                              ),
                            ),
                          if (shopDetails.email != null &&
                              shopDetails.email!.isNotEmpty)
                            pw.Text(
                              shopDetails.email!,
                              style: pw.TextStyle(
                                fontSize: 7,
                                color: PdfColor.fromInt(
                                  AppTheme.grey300.toARGB32(),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Invoice Type Badge
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: pw.BoxDecoration(
                    color: PdfColor.fromInt(AppTheme.white.toARGB32()),
                    borderRadius: pw.BorderRadius.circular(3),
                  ),
                  child: pw.Text(
                    isEvent ? 'EVENT INVOICE' : 'ORDER INVOICE',
                    style: pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                      color: primaryColor,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                // GSTIN
                if (shopDetails.gstNumber != null &&
                    shopDetails.gstNumber!.isNotEmpty)
                  pw.Container(
                    margin: const pw.EdgeInsets.only(left: 8),
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(
                        color: PdfColor.fromInt(AppTheme.grey.toARGB32()),
                        width: 0.5,
                      ),
                      borderRadius: pw.BorderRadius.circular(2),
                    ),
                    child: pw.Column(
                      children: [
                        pw.Text(
                          'GSTIN',
                          style: pw.TextStyle(
                            fontSize: 5,
                            color: PdfColor.fromInt(
                              AppTheme.grey400.toARGB32(),
                            ),
                          ),
                        ),
                        pw.Text(
                          shopDetails.gstNumber!,
                          style: pw.TextStyle(
                            fontSize: 7,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColor.fromInt(AppTheme.white.toARGB32()),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          // ═══════════════════════════════════════════════════════════════ ROW 2: ORDER INFO BAR (Event/Order | Date | Status | Created) ═══════════════════════════════════════════════════...
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 10),
            decoration: pw.BoxDecoration(
              color: lightBg,
              border: pw.Border(bottom: thinBorder),
            ),
            child: pw.Row(
              children: [
                pw.Expanded(
                  flex: 3,
                  child: pw.Row(
                    children: [
                      pw.Text(
                        '${isEvent ? "Event" : "Order"}: ',
                        style: pw.TextStyle(
                          fontSize: 8,
                          color: PdfColor.fromInt(AppTheme.grey600.toARGB32()),
                        ),
                      ),
                      pw.Expanded(
                        child: _t(
                          order.orderName,
                          style: pw.TextStyle(
                            fontSize: 9,
                            fontWeight: pw.FontWeight.bold,
                          ),
                          maxLines: 1,
                        ),
                      ),
                    ],
                  ),
                ),
                pw.Container(
                  width: 1,
                  height: 12,
                  color: PdfColor.fromInt(AppTheme.grey400.toARGB32()),
                  margin: const pw.EdgeInsets.symmetric(horizontal: 8),
                ),
                pw.Expanded(
                  flex: 2,
                  child: pw.Text(
                    dateFormatter.format(order.eventDate),
                    style: const pw.TextStyle(fontSize: 8),
                    textAlign: pw.TextAlign.center,
                  ),
                ),
                pw.Container(
                  width: 1,
                  height: 12,
                  color: PdfColor.fromInt(AppTheme.grey400.toARGB32()),
                  margin: const pw.EdgeInsets.symmetric(horizontal: 8),
                ),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: pw.BoxDecoration(
                    color: _getStatusColor(order.status),
                    borderRadius: pw.BorderRadius.circular(2),
                  ),
                  child: pw.Text(
                    order.status.displayName.toUpperCase(),
                    style: pw.TextStyle(
                      fontSize: 7,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColor.fromInt(AppTheme.white.toARGB32()),
                    ),
                  ),
                ),
                pw.Container(
                  width: 1,
                  height: 12,
                  color: PdfColor.fromInt(AppTheme.grey400.toARGB32()),
                  margin: const pw.EdgeInsets.symmetric(horizontal: 8),
                ),
                pw.Text(
                  'Created: ${DateFormat('dd/MM/yy').format(order.createdAt)}',
                  style: pw.TextStyle(
                    fontSize: 7,
                    color: PdfColor.fromInt(AppTheme.grey600.toARGB32()),
                  ),
                ),
              ],
            ),
          ),

          // ═══════════════════════════════════════════════════════════════ ROW 3: CUSTOMER & OWNER INFO (2-Column Compact) ═══════════════════════════════════════════════════════════════
          pw.Container(
            decoration: pw.BoxDecoration(border: pw.Border(bottom: borderSide)),
            child: pw.Row(
              children: [
                // BILL TO
                pw.Expanded(
                  flex: 6,
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(8),
                    decoration: pw.BoxDecoration(
                      border: pw.Border(right: thinBorder),
                    ),
                    child: pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          decoration: pw.BoxDecoration(
                            color: accentColor,
                            borderRadius: pw.BorderRadius.circular(2),
                          ),
                          child: pw.Text(
                            'BILL TO',
                            style: pw.TextStyle(
                              fontSize: 6,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColor.fromInt(
                                AppTheme.white.toARGB32(),
                              ),
                            ),
                          ),
                        ),
                        pw.SizedBox(width: 8),
                        pw.Expanded(
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              _t(
                                order.customerName.toUpperCase(),
                                style: pw.TextStyle(
                                  fontSize: 10,
                                  fontWeight: pw.FontWeight.bold,
                                ),
                              ),
                              pw.Row(
                                children: [
                                  if (order.customerContact.isNotEmpty)
                                    pw.Text(
                                      order.customerContact,
                                      style: const pw.TextStyle(fontSize: 8),
                                    ),
                                  if (order.customerContact.isNotEmpty &&
                                      order.customerAddress != null &&
                                      order.customerAddress!.isNotEmpty)
                                    pw.Text(
                                      ' | ',
                                      style: pw.TextStyle(
                                        fontSize: 8,
                                        color: PdfColor.fromInt(
                                          AppTheme.grey.toARGB32(),
                                        ),
                                      ),
                                    ),
                                  if (order.customerAddress != null &&
                                      order.customerAddress!.isNotEmpty)
                                    pw.Expanded(
                                      child: pw.Text(
                                        order.customerAddress!,
                                        style: const pw.TextStyle(fontSize: 7),
                                        maxLines: 1,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // PROPRIETOR / LOCATION
                pw.Expanded(
                  flex: 4,
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(8),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.end,
                      crossAxisAlignment: pw.CrossAxisAlignment.center,
                      children: [
                        if (order.eventLocation != null &&
                            order.eventLocation!.isNotEmpty)
                          pw.Expanded(
                            child: pw.Text(
                              'Loc: ${order.eventLocation}',
                              style: pw.TextStyle(
                                fontSize: 7,
                                color: PdfColor.fromInt(
                                  AppTheme.grey700.toARGB32(),
                                ),
                              ),
                              maxLines: 1,
                              textAlign: pw.TextAlign.right,
                            ),
                          ),
                        if (shopDetails.ownerName != null &&
                            shopDetails.ownerName!.isNotEmpty)
                          pw.Container(
                            margin: const pw.EdgeInsets.only(left: 8),
                            padding: const pw.EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3,
                            ),
                            decoration: pw.BoxDecoration(
                              color: lightBg,
                              borderRadius: pw.BorderRadius.circular(2),
                            ),
                            child: pw.Text(
                              'Prop: ${shopDetails.ownerName}',
                              style: pw.TextStyle(
                                fontSize: 7,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ═══════════════════════════════════════════════════════════════ SECTION 4: EVENT DETAILS TABLE (Compact) ═══════════════════════════════════════════════════════════════
          if (isEvent && order.subEvents.isNotEmpty)
            _buildEventDetailsTableCompact(
              order,
              dateFormatter,
              borderSide,
              thinBorder,
            ),

          // ═══════════════════════════════════════════════════════════════ SECTION 5: PRODUCTS TABLE (Compact) ═══════════════════════════════════════════════════════════════
          if (order.items.isNotEmpty)
            _buildProductsTableCompact(order.items, borderSide, thinBorder),

          if (order.serviceCharges.any((c) => c.isValid))
            _buildServiceChargesTableCompact(order, borderSide, thinBorder),

          // ═══════════════════════════════════════════════════════════════ SECTION 6: SUMMARY ROW (Amount Words | Description | Totals) ════════════════════════════════════════════════════...
          pw.Container(
            decoration: pw.BoxDecoration(border: pw.Border(bottom: borderSide)),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // LEFT: Amount in Words + Notes + Terms
                pw.Expanded(
                  flex: 5,
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(8),
                    decoration: pw.BoxDecoration(
                      border: pw.Border(right: thinBorder),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Row(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              'Amount: ',
                              style: pw.TextStyle(
                                fontSize: 7,
                                color: PdfColor.fromInt(
                                  AppTheme.grey600.toARGB32(),
                                ),
                              ),
                            ),
                            pw.Expanded(
                              child: pw.Text(
                                _numberToWords(order.totalAmount),
                                style: pw.TextStyle(
                                  fontSize: 8,
                                  fontWeight: pw.FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (order.description != null &&
                            order.description!.isNotEmpty) ...[
                          pw.SizedBox(height: 4),
                          pw.Text(
                            'Desc: ${order.description}',
                            style: pw.TextStyle(
                              fontSize: 7,
                              color: PdfColor.fromInt(
                                AppTheme.grey700.toARGB32(),
                              ),
                            ),
                            maxLines: 2,
                          ),
                        ],
                        if (order.notes != null && order.notes!.isNotEmpty) ...[
                          pw.SizedBox(height: 3),
                          pw.Text(
                            'Notes: ${order.notes}',
                            style: pw.TextStyle(
                              fontSize: 7,
                              color: PdfColor.fromInt(
                                AppTheme.grey700.toARGB32(),
                              ),
                            ),
                            maxLines: 2,
                          ),
                        ],
                        if (shopDetails.termsAndConditions != null &&
                            shopDetails.termsAndConditions!.isNotEmpty) ...[
                          pw.SizedBox(height: 4),
                          pw.Text(
                            'T&C: ${shopDetails.termsAndConditions}',
                            style: pw.TextStyle(
                              fontSize: 6,
                              color: PdfColor.fromInt(
                                AppTheme.grey600.toARGB32(),
                              ),
                            ),
                            maxLines: 2,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                // RIGHT: Financial Summary (Compact)
                pw.Expanded(
                  flex: 5,
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(6),
                    child: pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        // Left column: breakdowns
                        pw.Expanded(
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              if (isEvent && mainEventCharges > 0)
                                _buildCompactSummaryLine(
                                  'Main Event',
                                  mainEventCharges,
                                ),
                              if (isEvent && order.subEvents.isNotEmpty)
                                _buildCompactSummaryLine(
                                  'Sub-Events',
                                  subEventsTotal,
                                ),
                              if (serviceChargesTotal > 0)
                                _buildCompactSummaryLine(
                                  'Other Services',
                                  serviceChargesTotal,
                                ),
                              if (order.items.isNotEmpty)
                                _buildCompactSummaryLine(
                                  'Products',
                                  productsTotal,
                                ),
                              _buildCompactSummaryLine(
                                'Advance',
                                order.advanceAmount,
                                color: PdfColor.fromInt(
                                  AppTheme.green700.toARGB32(),
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Right column: totals
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.end,
                          children: [
                            pw.Container(
                              padding: const pw.EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: pw.BoxDecoration(
                                color: PdfColor.fromInt(
                                  AppTheme.grey200.toARGB32(),
                                ),
                                borderRadius: pw.BorderRadius.circular(2),
                              ),
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.end,
                                children: [
                                  pw.Text(
                                    'GRAND TOTAL',
                                    style: pw.TextStyle(
                                      fontSize: 7,
                                      fontWeight: pw.FontWeight.bold,
                                    ),
                                  ),
                                  pw.Text(
                                    'Rs. ${grandTotal.toStringAsFixed(0)}',
                                    style: pw.TextStyle(
                                      fontSize: 11,
                                      fontWeight: pw.FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            pw.SizedBox(height: 4),
                            pw.Container(
                              padding: const pw.EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: pw.BoxDecoration(
                                color: balanceDue > 0
                                    ? PdfColor.fromInt(
                                        AppTheme.orange100.toARGB32(),
                                      )
                                    : PdfColor.fromInt(
                                        AppTheme.green100.toARGB32(),
                                      ),
                                borderRadius: pw.BorderRadius.circular(2),
                              ),
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.end,
                                children: [
                                  pw.Text(
                                    'BALANCE DUE',
                                    style: pw.TextStyle(
                                      fontSize: 6,
                                      fontWeight: pw.FontWeight.bold,
                                      color: balanceDue > 0
                                          ? PdfColor.fromInt(
                                              AppTheme.orange800.toARGB32(),
                                            )
                                          : PdfColor.fromInt(
                                              AppTheme.green800.toARGB32(),
                                            ),
                                    ),
                                  ),
                                  pw.Text(
                                    'Rs. ${balanceDue.toStringAsFixed(0)}',
                                    style: pw.TextStyle(
                                      fontSize: 10,
                                      fontWeight: pw.FontWeight.bold,
                                      color: balanceDue > 0
                                          ? PdfColor.fromInt(
                                              AppTheme.orange900.toARGB32(),
                                            )
                                          : PdfColor.fromInt(
                                              AppTheme.green900.toARGB32(),
                                            ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ═══════════════════════════════════════════════════════════════ FOOTER: Bank Details | Customer Signature | Owner Signature ═════════════════════════════════════════════════════...
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                // Bank Details + QR
                pw.Expanded(
                  flex: 3,
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(6),
                    decoration: pw.BoxDecoration(
                      color: lightBg,
                      borderRadius: pw.BorderRadius.circular(3),
                      border: pw.Border.all(
                        color: PdfColor.fromInt(AppTheme.grey400.toARGB32()),
                        width: 0.5,
                      ),
                    ),
                    child: pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        if (shopDetails.qrCodeBase64 != null &&
                            shopDetails.qrCodeBase64!.isNotEmpty)
                          pw.Container(
                            margin: const pw.EdgeInsets.only(right: 6),
                            child: pw.Column(
                              children: [
                                pw.Container(
                                  width: 40,
                                  height: 40,
                                  padding: const pw.EdgeInsets.all(2),
                                  decoration: pw.BoxDecoration(
                                    border: pw.Border.all(
                                      color: accentColor,
                                      width: 0.5,
                                    ),
                                    borderRadius: pw.BorderRadius.circular(2),
                                  ),
                                  child: _buildSafeImage(
                                    base64String: shopDetails.qrCodeBase64!,
                                    width: 36,
                                    height: 36,
                                  ),
                                ),
                                pw.Text(
                                  'Scan to Pay',
                                  style: pw.TextStyle(
                                    fontSize: 5,
                                    color: PdfColor.fromInt(
                                      AppTheme.grey600.toARGB32(),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if ((shopDetails.bankName != null &&
                                shopDetails.bankName!.isNotEmpty) ||
                            (shopDetails.accountNumber != null &&
                                shopDetails.accountNumber!.isNotEmpty))
                          pw.Expanded(
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Text(
                                  'Bank Details',
                                  style: pw.TextStyle(
                                    fontSize: 7,
                                    fontWeight: pw.FontWeight.bold,
                                    color: accentColor,
                                  ),
                                ),
                                if (shopDetails.bankName != null &&
                                    shopDetails.bankName!.isNotEmpty)
                                  pw.Text(
                                    shopDetails.bankName!,
                                    style: pw.TextStyle(
                                      fontSize: 7,
                                      fontWeight: pw.FontWeight.bold,
                                    ),
                                  ),
                                if (shopDetails.accountHolderName != null &&
                                    shopDetails.accountHolderName!.isNotEmpty)
                                  pw.Text(
                                    'Name: ${shopDetails.accountHolderName}',
                                    style: const pw.TextStyle(fontSize: 6),
                                  ),
                                if (shopDetails.accountNumber != null &&
                                    shopDetails.accountNumber!.isNotEmpty)
                                  pw.Text(
                                    'A/C: ${shopDetails.accountNumber}',
                                    style: const pw.TextStyle(fontSize: 6),
                                  ),
                                if (shopDetails.ifscCode != null &&
                                    shopDetails.ifscCode!.isNotEmpty)
                                  pw.Text(
                                    'IFSC: ${shopDetails.ifscCode}',
                                    style: const pw.TextStyle(fontSize: 6),
                                  ),
                              ],
                            ),
                          )
                        else if (shopDetails.qrCodeBase64 == null ||
                            shopDetails.qrCodeBase64!.isEmpty)
                          pw.Expanded(
                            child: pw.Center(
                              child: pw.Text(
                                'Bank Details Not Available',
                                style: pw.TextStyle(
                                  fontSize: 7,
                                  color: PdfColor.fromInt(
                                    AppTheme.grey.toARGB32(),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 6),
                // Customer Signature
                pw.Expanded(
                  flex: 2,
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(6),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.center,
                      children: [
                        pw.SizedBox(height: 20),
                        pw.Container(
                          width: 80,
                          decoration: pw.BoxDecoration(
                            border: pw.Border(
                              bottom: pw.BorderSide(
                                color: PdfColor.fromInt(
                                  AppTheme.grey.toARGB32(),
                                ),
                                width: 0.5,
                              ),
                            ),
                          ),
                        ),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          'Customer Signature',
                          style: pw.TextStyle(
                            fontSize: 7,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 6),
                // Owner Signature
                pw.Expanded(
                  flex: 2,
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(6),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.center,
                      children: [
                        if (shopDetails.signatureBase64 != null &&
                            shopDetails.signatureBase64!.isNotEmpty)
                          _buildSafeImage(
                            base64String: shopDetails.signatureBase64!,
                            width: 60,
                            height: 22,
                            margin: const pw.EdgeInsets.only(bottom: 4),
                          )
                        else
                          pw.SizedBox(height: 18),
                        pw.Container(
                          width: 80,
                          decoration: pw.BoxDecoration(
                            border: pw.Border(
                              bottom: pw.BorderSide(
                                color: PdfColor.fromInt(
                                  AppTheme.grey.toARGB32(),
                                ),
                                width: 0.5,
                              ),
                            ),
                          ),
                        ),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          'Authorized Signatory',
                          style: pw.TextStyle(
                            fontSize: 7,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
            ],
          ),
        ),
        ReportBrandingFooter.build(),
      ],
    );
  }

  // Get status color
  PdfColor _getStatusColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.confirmed:
        return PdfColor.fromInt(AppTheme.green700.toARGB32());
      case OrderStatus.pending:
        return PdfColor.fromInt(AppTheme.orange700.toARGB32());
      case OrderStatus.delivered:
        return PdfColor.fromInt(AppTheme.blue700.toARGB32());
      case OrderStatus.cancelled:
        return PdfColor.fromInt(AppTheme.red700.toARGB32());
      default:
        return PdfColor.fromInt(AppTheme.grey700.toARGB32());
    }
  }

  // Compact summary line helper
  pw.Widget _buildCompactSummaryLine(
    String label,
    double amount, {
    PdfColor? color,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 7,
              color: color ?? PdfColor.fromInt(AppTheme.grey700.toARGB32()),
            ),
          ),
          pw.Text(
            'Rs. ${amount.toStringAsFixed(0)}',
            style: pw.TextStyle(
              fontSize: 7,
              fontWeight: pw.FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // Build Compact Event Details Table
  pw.Widget _buildEventDetailsTableCompact(
    EventOrder order,
    DateFormat dateFormatter,
    pw.BorderSide borderSide,
    pw.BorderSide thinBorder,
  ) {
    final subEventsTotal = order.subEvents.fold(
      0.0,
      (total, e) => total + e.charges,
    );
    final mainEventCharges = order.eventCharges;
    final allEventsTotal = mainEventCharges + subEventsTotal;

    return pw.Container(
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          // Compact Header
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromInt(AppTheme.blue800.toARGB32()),
              border: pw.Border(bottom: thinBorder),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'EVENT DETAILS - ${order.orderName}',
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColor.fromInt(AppTheme.white.toARGB32()),
                  ),
                ),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: pw.BoxDecoration(
                    color: PdfColor.fromInt(AppTheme.white.toARGB32()),
                    borderRadius: pw.BorderRadius.circular(2),
                  ),
                  child: pw.Text(
                    '${order.subEvents.length} Sub-Event(s)',
                    style: pw.TextStyle(
                      fontSize: 7,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColor.fromInt(AppTheme.blue800.toARGB32()),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Table
          pw.Table(
            border: pw.TableBorder(
              horizontalInside: thinBorder,
              verticalInside: thinBorder,
              left: thinBorder,
              right: thinBorder,
            ),
            columnWidths: {
              0: const pw.FlexColumnWidth(0.4),
              1: const pw.FlexColumnWidth(3.5),
              2: const pw.FlexColumnWidth(2.0),
              3: const pw.FlexColumnWidth(1.3),
            },
            children: [
              // Header
              pw.TableRow(
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromInt(AppTheme.grey200.toARGB32()),
                ),
                children: [
                  _buildTableCellCompact('Sr', isHeader: true),
                  _buildTableCellCompact(
                    'Event / Sub-Event',
                    isHeader: true,
                    align: pw.TextAlign.left,
                  ),
                  _buildTableCellCompact('Date', isHeader: true),
                  _buildTableCellCompact(
                    'Charges',
                    isHeader: true,
                    align: pw.TextAlign.right,
                  ),
                ],
              ),
              // Main Event
              if (mainEventCharges > 0)
                pw.TableRow(
                  decoration: pw.BoxDecoration(
                    color: PdfColor.fromInt(AppTheme.amber50.toARGB32()),
                  ),
                  children: [
                    _buildTableCellCompact('1', isHeader: true),
                    _buildTableCellCompact(
                      '${order.orderName} (Main)',
                      isHeader: true,
                      align: pw.TextAlign.left,
                    ),
                    _buildTableCellCompact(
                      dateFormatter.format(order.eventDate),
                    ),
                    _buildTableCellCompact(
                      'Rs. ${mainEventCharges.toStringAsFixed(0)}',
                      isHeader: true,
                      align: pw.TextAlign.right,
                    ),
                  ],
                ),
              // Sub-Events
              ...order.subEvents.asMap().entries.map((entry) {
                final idx = entry.key;
                final subEvent = entry.value;
                final srNo = mainEventCharges > 0 ? idx + 2 : idx + 1;
                return pw.TableRow(
                  decoration: pw.BoxDecoration(
                    color: idx % 2 == 0
                        ? PdfColor.fromInt(AppTheme.white.toARGB32())
                        : PdfColor.fromInt(AppTheme.grey50.toARGB32()),
                  ),
                  children: [
                    _buildTableCellCompact('$srNo'),
                    _buildTableCellCompact(
                      subEvent.name,
                      align: pw.TextAlign.left,
                    ),
                    _buildTableCellCompact(dateFormatter.format(subEvent.date)),
                    _buildTableCellCompact(
                      'Rs. ${subEvent.charges.toStringAsFixed(0)}',
                      align: pw.TextAlign.right,
                    ),
                  ],
                );
              }),
              // Total
              pw.TableRow(
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromInt(AppTheme.blue100.toARGB32()),
                ),
                children: [
                  _buildTableCellCompact(''),
                  _buildTableCellCompact(
                    'EVENTS TOTAL',
                    isHeader: true,
                    align: pw.TextAlign.right,
                  ),
                  _buildTableCellCompact(''),
                  _buildTableCellCompact(
                    'Rs. ${allEventsTotal.toStringAsFixed(0)}',
                    isHeader: true,
                    align: pw.TextAlign.right,
                  ),
                ],
              ),
            ],
          ),
          pw.Container(
            width: double.infinity,
            decoration: pw.BoxDecoration(border: pw.Border(bottom: borderSide)),
          ),
        ],
      ),
    );
  }

  // Named other service charges (labour, delivery, etc.)
  pw.Widget _buildServiceChargesTableCompact(
    EventOrder order,
    pw.BorderSide borderSide,
    pw.BorderSide thinBorder,
  ) {
    final charges = order.serviceCharges.where((c) => c.isValid).toList();
    final total = charges.fold(0.0, (t, c) => t + c.amount);
    return pw.Container(
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromInt(AppTheme.purple.toARGB32()),
              border: pw.Border(bottom: thinBorder),
            ),
            child: pw.Text(
              'OTHER SERVICE CHARGES',
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: PdfColor.fromInt(AppTheme.white.toARGB32()),
              ),
            ),
          ),
          pw.Table(
            border: pw.TableBorder(
              horizontalInside: thinBorder,
              verticalInside: thinBorder,
              left: thinBorder,
              right: thinBorder,
            ),
            columnWidths: {
              0: const pw.FlexColumnWidth(0.4),
              1: const pw.FlexColumnWidth(5.5),
              2: const pw.FlexColumnWidth(1.3),
            },
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromInt(AppTheme.grey200.toARGB32()),
                ),
                children: [
                  _buildTableCellCompact('Sr', isHeader: true),
                  _buildTableCellCompact(
                    'Service',
                    isHeader: true,
                    align: pw.TextAlign.left,
                  ),
                  _buildTableCellCompact(
                    'Amount',
                    isHeader: true,
                    align: pw.TextAlign.right,
                  ),
                ],
              ),
              ...charges.asMap().entries.map((entry) {
                final idx = entry.key;
                final charge = entry.value;
                return pw.TableRow(
                  decoration: pw.BoxDecoration(
                    color: idx % 2 == 0
                        ? PdfColor.fromInt(AppTheme.white.toARGB32())
                        : PdfColor.fromInt(AppTheme.grey50.toARGB32()),
                  ),
                  children: [
                    _buildTableCellCompact('${idx + 1}'),
                    _buildTableCellCompact(
                      charge.description,
                      align: pw.TextAlign.left,
                    ),
                    _buildTableCellCompact(
                      'Rs. ${charge.amount.toStringAsFixed(0)}',
                      align: pw.TextAlign.right,
                    ),
                  ],
                );
              }),
              pw.TableRow(
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromInt(AppTheme.grey200.toARGB32()),
                ),
                children: [
                  _buildTableCellCompact(''),
                  _buildTableCellCompact(
                    'SERVICES TOTAL',
                    isHeader: true,
                    align: pw.TextAlign.right,
                  ),
                  _buildTableCellCompact(
                    'Rs. ${total.toStringAsFixed(0)}',
                    isHeader: true,
                    align: pw.TextAlign.right,
                  ),
                ],
              ),
            ],
          ),
          pw.Container(
            width: double.infinity,
            decoration: pw.BoxDecoration(border: pw.Border(bottom: borderSide)),
          ),
        ],
      ),
    );
  }

  // Build Compact Products Table
  pw.Widget _buildProductsTableCompact(
    List<OrderItem> items,
    pw.BorderSide borderSide,
    pw.BorderSide thinBorder,
  ) {
    final productsTotal = items.fold(0.0, (total, item) => total + item.total);

    return pw.Container(
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          // Compact Header
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromInt(AppTheme.green800.toARGB32()),
              border: pw.Border(bottom: thinBorder),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'PRODUCTS',
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColor.fromInt(AppTheme.white.toARGB32()),
                  ),
                ),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: pw.BoxDecoration(
                    color: PdfColor.fromInt(AppTheme.white.toARGB32()),
                    borderRadius: pw.BorderRadius.circular(2),
                  ),
                  child: pw.Text(
                    '${items.length} Item(s)',
                    style: pw.TextStyle(
                      fontSize: 7,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColor.fromInt(AppTheme.green800.toARGB32()),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Table
          pw.Table(
            border: pw.TableBorder(
              horizontalInside: thinBorder,
              verticalInside: thinBorder,
              left: thinBorder,
              right: thinBorder,
            ),
            columnWidths: {
              0: const pw.FlexColumnWidth(0.4),
              1: const pw.FlexColumnWidth(3.0),
              2: const pw.FlexColumnWidth(0.7),
              3: const pw.FlexColumnWidth(1.0),
              4: const pw.FlexColumnWidth(0.6),
              5: const pw.FlexColumnWidth(1.3),
            },
            children: [
              // Header
              pw.TableRow(
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromInt(AppTheme.grey200.toARGB32()),
                ),
                children: [
                  _buildTableCellCompact('Sr', isHeader: true),
                  _buildTableCellCompact(
                    'Product',
                    isHeader: true,
                    align: pw.TextAlign.left,
                  ),
                  _buildTableCellCompact('Qty', isHeader: true),
                  _buildTableCellCompact(
                    'Rate',
                    isHeader: true,
                    align: pw.TextAlign.right,
                  ),
                  _buildTableCellCompact('Disc', isHeader: true),
                  _buildTableCellCompact(
                    'Amount',
                    isHeader: true,
                    align: pw.TextAlign.right,
                  ),
                ],
              ),
              // Data rows
              ...items.asMap().entries.map((entry) {
                final idx = entry.key;
                final item = entry.value;
                return pw.TableRow(
                  decoration: pw.BoxDecoration(
                    color: idx % 2 == 0
                        ? PdfColor.fromInt(AppTheme.white.toARGB32())
                        : PdfColor.fromInt(AppTheme.grey50.toARGB32()),
                  ),
                  children: [
                    _buildTableCellCompact('${idx + 1}'),
                    _buildTableCellCompact(
                      item.productName,
                      align: pw.TextAlign.left,
                    ),
                    _buildTableCellCompact('${item.quantity}'),
                    _buildTableCellCompact(
                      'Rs. ${item.rate.toStringAsFixed(0)}',
                      align: pw.TextAlign.right,
                    ),
                    _buildTableCellCompact(
                      item.discountPercent > 0
                          ? '${item.discountPercent.toStringAsFixed(0)}%'
                          : '-',
                    ),
                    _buildTableCellCompact(
                      'Rs. ${item.total.toStringAsFixed(0)}',
                      align: pw.TextAlign.right,
                    ),
                  ],
                );
              }),
              // Total
              pw.TableRow(
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromInt(AppTheme.green100.toARGB32()),
                ),
                children: [
                  _buildTableCellCompact(''),
                  _buildTableCellCompact(
                    'PRODUCTS TOTAL',
                    isHeader: true,
                    align: pw.TextAlign.right,
                  ),
                  _buildTableCellCompact(''),
                  _buildTableCellCompact(''),
                  _buildTableCellCompact(''),
                  _buildTableCellCompact(
                    'Rs. ${productsTotal.toStringAsFixed(0)}',
                    isHeader: true,
                    align: pw.TextAlign.right,
                  ),
                ],
              ),
            ],
          ),
          pw.Container(
            width: double.infinity,
            decoration: pw.BoxDecoration(border: pw.Border(bottom: borderSide)),
          ),
        ],
      ),
    );
  }

  // Compact table cell (Indic-safe for Marathi product/event names)
  pw.Widget _buildTableCellCompact(
    String text, {
    bool isHeader = false,
    pw.TextAlign align = pw.TextAlign.center,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: _t(
        text,
        style: pw.TextStyle(
          fontSize: 8,
          fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
        textAlign: align,
      ),
    );
  }

  // Build image safely with base64 decoding error handling
  pw.Widget _buildSafeImage({
    required String base64String,
    double? width,
    double? height,
    pw.EdgeInsets? margin,
    pw.EdgeInsets? padding,
    pw.BoxDecoration? decoration,
    pw.BoxFit fit = pw.BoxFit.contain,
  }) {
    try {
      final bytes = base64Decode(base64String);
      if (bytes.isEmpty) {
        debugPrint('[EventOrderPdfService] Empty image bytes');
        return pw.SizedBox(width: width, height: height);
      }
      return pw.Container(
        width: width,
        height: height,
        margin: margin,
        padding: padding,
        decoration: decoration,
        child: pw.Image(pw.MemoryImage(bytes), fit: fit),
      );
    } catch (e) {
      debugPrint('[EventOrderPdfService] Error decoding image: $e');
      return pw.SizedBox(width: width, height: height);
    }
  }

  // Number to words converter
  String _numberToWords(double number) {
    final units = [
      '',
      'One',
      'Two',
      'Three',
      'Four',
      'Five',
      'Six',
      'Seven',
      'Eight',
      'Nine',
      'Ten',
      'Eleven',
      'Twelve',
      'Thirteen',
      'Fourteen',
      'Fifteen',
      'Sixteen',
      'Seventeen',
      'Eighteen',
      'Nineteen',
    ];
    final tens = [
      '',
      '',
      'Twenty',
      'Thirty',
      'Forty',
      'Fifty',
      'Sixty',
      'Seventy',
      'Eighty',
      'Ninety',
    ];

    if (number == 0) return 'Zero Rupees Only';

    int rupees = number.floor();
    int paise = ((number - rupees) * 100).round();

    String result = '';

    if (rupees >= 10000000) {
      result += '${units[rupees ~/ 10000000]} Crore ';
      rupees %= 10000000;
    }
    if (rupees >= 100000) {
      result += '${units[rupees ~/ 100000]} Lakh ';
      rupees %= 100000;
    }
    if (rupees >= 1000) {
      int thousands = rupees ~/ 1000;
      if (thousands < 20) {
        result += '${units[thousands]} Thousand ';
      } else {
        result +=
            '${tens[thousands ~/ 10]}${thousands % 10 > 0 ? " ${units[thousands % 10]}" : ""} Thousand ';
      }
      rupees %= 1000;
    }
    if (rupees >= 100) {
      result += '${units[rupees ~/ 100]} Hundred ';
      rupees %= 100;
    }
    if (rupees >= 20) {
      result += tens[rupees ~/ 10];
      if (rupees % 10 > 0) result += ' ${units[rupees % 10]}';
      result += ' ';
    } else if (rupees > 0) {
      result += '${units[rupees]} ';
    }

    result += 'Rupees';
    if (paise > 0) {
      result += ' and ';
      if (paise >= 20) {
        result += tens[paise ~/ 10];
        if (paise % 10 > 0) result += ' ${units[paise % 10]}';
      } else {
        result += units[paise];
      }
      result += ' Paise';
    }
    result += ' Only';

    return result.trim();
  }

  // Share the order as PDF via the system share sheet
  Future<void> shareOrderAsPdf({
    required EventOrder order,
    required Shop shopDetails,
  }) async {
    if (_isGenerating) {
      debugPrint(
        '[EventOrderPdfService] Already generating PDF, resetting flag and retrying...',
      );
      // Reset flag and allow retry instead of silently returning
      _isGenerating = false;
    }

    try {
      _isGenerating = true;
      debugPrint(
        '[EventOrderPdfService] Starting shareOrderAsPdf for: ${order.orderName}',
      );

      final pdf = await generateEventOrderPdf(
        order: order,
        shopDetails: shopDetails,
      );
      debugPrint('[EventOrderPdfService] PDF generated successfully');

      final bytes = await pdf.save();
      debugPrint(
        '[EventOrderPdfService] PDF bytes saved, size: ${bytes.length}',
      );

      // Write to temp file
      final dir = await getTemporaryDirectory();
      final isEvent = order.orderType == OrderType.event;
      final prefix = isEvent ? 'event' : 'order';
      final fileName =
          '${prefix}_${order.orderName.replaceAll(RegExp(r'[^\w\s]'), '_')}_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final file = File('${dir.path}/$fileName');
      await file.writeAsBytes(bytes);
      debugPrint(
        '[EventOrderPdfService] PDF written to temp file: ${file.path}',
      );

      debugPrint('[EventOrderPdfService] Calling Share.shareXFiles...');
      final result = await Share.shareXFiles(
        [XFile(file.path)],
        text:
            '${isEvent ? "Event" : "Order"}: ${order.orderName} - ${shopDetails.shopName}',
        subject:
            '${isEvent ? "Event Order" : "Sales Order"} from ${shopDetails.shopName}',
      );
      debugPrint('[EventOrderPdfService] Share result: ${result.status}');
    } catch (e, stackTrace) {
      debugPrint('[EventOrderPdfService] ERROR in shareOrderAsPdf: $e');
      debugPrint('[EventOrderPdfService] Stack trace: $stackTrace');
      rethrow;
    } finally {
      _isGenerating = false;
    }
  }

  // Preview and print PDF using system print dialog
  Future<void> printOrder({
    required EventOrder order,
    required Shop shopDetails,
  }) async {
    if (_isGenerating) {
      debugPrint(
        '[EventOrderPdfService] Already generating PDF, resetting flag and retrying...',
      );
      // Reset flag and allow retry instead of silently returning
      _isGenerating = false;
    }

    try {
      _isGenerating = true;
      final pdf = await generateEventOrderPdf(
        order: order,
        shopDetails: shopDetails,
      );

      final isEvent = order.orderType == OrderType.event;
      final pos = await isPosFormat();
      await Printing.layoutPdf(
        onLayout: (format) => pdf.save(),
        name: '${isEvent ? "Event" : "Order"}_${order.orderName}',
        format: pos ? PdfPageFormat.roll80 : PdfPageFormat.a4,
      );
    } finally {
      _isGenerating = false;
    }
  }

  // Save PDF to file
  Future<File> saveOrderPdf({
    required EventOrder order,
    required Shop shopDetails,
  }) async {
    debugPrint(
      '[EventOrderPdfService] saveOrderPdf started for: ${order.orderName}',
    );

    try {
      // Yield to allow UI to update
      await Future.delayed(Duration.zero);

      debugPrint('[EventOrderPdfService] Generating PDF document...');
      final pdf = await generateEventOrderPdf(
        order: order,
        shopDetails: shopDetails,
      );
      debugPrint('[EventOrderPdfService] PDF document generated successfully');

      // Yield again before heavy save operation
      await Future.delayed(Duration.zero);

      debugPrint('[EventOrderPdfService] Saving PDF bytes...');
      final bytes = await pdf.save();
      debugPrint(
        '[EventOrderPdfService] PDF bytes saved: ${bytes.length} bytes',
      );

      if (bytes.isEmpty) {
        throw Exception('PDF generation failed: empty bytes');
      }

      // Yield before file operations
      await Future.delayed(Duration.zero);

      debugPrint('[EventOrderPdfService] Getting temporary directory...');
      final dir = await getTemporaryDirectory();
      debugPrint('[EventOrderPdfService] Directory: ${dir.path}');

      final isEvent = order.orderType == OrderType.event;
      final prefix = isEvent ? 'event_invoice' : 'order_invoice';
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final safeOrderName = order.orderName
          .replaceAll(RegExp(r'[^\w\s]'), '')
          .replaceAll(' ', '_');
      final fileName = '${prefix}_${safeOrderName}_$timestamp.pdf';
      final file = File('${dir.path}/$fileName');

      debugPrint('[EventOrderPdfService] Writing file to: ${file.path}');
      await file.writeAsBytes(bytes, flush: true);

      // Verify file was written successfully
      if (!file.existsSync()) {
        throw Exception('Failed to write PDF file to storage');
      }

      final actualSize = file.lengthSync();
      if (actualSize == 0) {
        throw Exception('PDF file was written but is empty');
      }

      debugPrint(
        '[EventOrderPdfService] File written successfully: $actualSize bytes',
      );
      return file;
    } catch (e, stack) {
      debugPrint('[EventOrderPdfService] ERROR in saveOrderPdf: $e');
      debugPrint('[EventOrderPdfService] Stack trace: $stack');
      rethrow;
    }
  }
}
