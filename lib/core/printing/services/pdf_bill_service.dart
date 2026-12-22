import 'dart:convert';
import 'dart:io';

import 'package:barcode/barcode.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show FontWeight;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../indic_pdf_text.dart';
import '../models/print_bill_data.dart';
import '../print_bill_labels.dart';
import '../receipt_text_layout.dart';
import '../report_branding_footer.dart';
import 'customer_due_resolver.dart';
import 'print_bill_custom_fields_enricher.dart';
import '../upi_payment_uri.dart';
import '../../../features/quotation/data/services/quotation_format_settings.dart';
import '../../../features/shop/domain/entities/shop.dart';
import '../../services/bill_report_settings_service.dart';
import '../../services/product_settings_service.dart';
import '../bill_print_column_widths.dart';
import '../bill_print_custom_columns.dart';
import '../pharmacy_print_columns.dart';
import '../../../features/billing/domain/utils/bill_report_custom_fields.dart';
import 'package:c_billing/core/theme/app_theme.dart';

// Service for generating PDF bills and sharing them
class PdfBillService {
  static final PdfBillService _instance = PdfBillService._internal();
  factory PdfBillService() => _instance;
  PdfBillService._internal();

  static final Set<String> _generatingBills = <String>{};

  /// Pre-rendered Devanagari (Marathi/Hindi from Gboard) for the current PDF.
  /// Re-assigned at the start of each page [build] (pdf saves lazily).
  IndicPdfTextCache? _indic;

  /// PDF chrome labels for the app language (English copy unchanged).
  /// Re-assigned in page [build] alongside [_indic].
  PrintBillLabels? _labels;

  PrintBillLabels get _billLabels =>
      _labels ?? PrintBillLabels.forLanguage('English');

  /// User/shop free text → PNG when Devanagari, else [pw.Text].
  /// Extra [pw.Text] flags (softWrap/overflow) are accepted and ignored for
  /// image glyphs so call sites can stay drop-in replacements.
  /// Also used for localized labels (HI/MR) so they are not Helvetica □□□.
  pw.Widget _t(
    String text, {
    pw.TextStyle? style,
    pw.TextAlign? textAlign,
    int? maxLines,
    double? maxWidth,
    bool? softWrap,
    pw.TextOverflow? overflow,
  }) {
    final cache = _indic;
    if (cache == null) {
      return pw.Text(
        text,
        style: style,
        textAlign: textAlign,
        maxLines: maxLines,
        softWrap: softWrap,
        overflow: overflow,
      );
    }
    return cache.text(
      text,
      style: style,
      textAlign: textAlign,
      maxLines: maxLines,
      maxWidth: maxWidth,
    );
  }

  Future<IndicPdfTextCache> _warmIndic(
    PrintBillData billData,
    Shop shop,
  ) async {
    final labels = PrintBillLabels.current();
    _labels = labels;
    final customer = billData.customerName;
    final qtyLabel =
        billData.printedTotalQuantity ==
            billData.printedTotalQuantity.roundToDouble()
        ? billData.printedTotalQuantity.toInt().toString()
        : billData.printedTotalQuantity.toStringAsFixed(2);
    final texts = <String>[
      shop.shopName,
      shop.address,
      if (shop.ownerName != null) shop.ownerName!,
      if (shop.accountHolderName != null) shop.accountHolderName!,
      if (shop.bankName != null) shop.bankName!,
      if (shop.termsAndConditions != null) shop.termsAndConditions!,
      if (customer != null) ...[
        customer,
        // Normal A4 bill uppercases the customer line — warm both keys.
        customer.trim().toUpperCase(),
      ],
      if (billData.notes != null) billData.notes!,
      for (final i in billData.items) ...[
        i.name,
        if (i.companyName != null) i.companyName!,
        // POS/thermal sub-lines + Normal A4 custom_* table cell values.
        ..._customFieldDetailLines(i),
        for (final col in _visibleCustomPrintColumns())
          BillPrintCustomColumns.tableCellValue(
            columnId: col.id,
            productCustomFields: i.customFields,
            definitions: ProductSettingsService.instance.activeCustomColumns,
          ),
        for (final col in _visibleCustomPrintColumns()) col.name,
      ],
      // Localized chrome (HI/MR labels need PNGs too).
      ...labels.warmTexts,
      // Composites used as a single _t() string (label + value).
      if (shop.ownerName != null && shop.ownerName!.isNotEmpty)
        '${labels.propPrefix}${shop.ownerName}',
      if (shop.phone.isNotEmpty) '${labels.phPrefix}${shop.phone}',
      if (shop.ownerName != null &&
          shop.ownerName!.isNotEmpty &&
          shop.phone.isNotEmpty)
        '${labels.propPrefix}${shop.ownerName}  ·  ${labels.phPrefix}${shop.phone}',
      if (shop.ownerName != null && shop.ownerName!.isNotEmpty)
        [
          '${labels.propPrefix}${shop.ownerName}',
          if (shop.phone.isNotEmpty) '${labels.phPrefix}${shop.phone}',
        ].join('  ·  '),
      if (shop.gstNumber != null && shop.gstNumber!.isNotEmpty)
        '${labels.gstinColon}${shop.gstNumber}',
      if (shop.hasDrugLicence) '${labels.dlColon}${shop.drugLicenceNo!.trim()}',
      if (billData.customerPhone != null && billData.customerPhone!.isNotEmpty)
        '${labels.mobilePrefix}${billData.customerPhone}',
      if (shop.accountNumber != null && shop.accountNumber!.isNotEmpty) ...[
        '${labels.noPrefix}${shop.accountNumber}',
        '${labels.acNoPrefix}${shop.accountNumber}',
      ],
      if (shop.ifscCode != null && shop.ifscCode!.isNotEmpty)
        '${labels.ifscPrefix}${shop.ifscCode}',
      '${labels.totalItems}: ${billData.items.length}',
      '${labels.qtyLabel}: $qtyLabel',
      '${labels.totalQty}: ${billData.printedTotalQuantity == billData.printedTotalQuantity.roundToDouble() ? billData.printedTotalQuantity.toInt() : billData.printedTotalQuantity.toStringAsFixed(2)}',
      '${labels.returned}:',
    ];
    final shopSize = posShopNameFontSize(shop.shopName);
    final cache = IndicPdfTextCache();
    // Warm at POS/Normal sizes so 8pt customer rows are not a giant 11pt PNG.
    await cache.warm(
      texts,
      fontSizes: {6, 7, 7.5, 8, 9, 10, 11, 12, 13, 14, 20, shopSize},
      fontWeights: const [FontWeight.w400, FontWeight.w700],
    );
    _indic = cache;
    return cache;
  }

  // POS (`pos`) or normal/tabular (`normal`) - uses quotation_type for quotations.
  Future<String> resolvePdfFormat(PrintBillData billData) async {
    if (billData.formatOverride != null) return billData.formatOverride!;
    final prefs = await SharedPreferences.getInstance();
    if (billData.isQuotation) {
      return prefs.getString(QuotationFormatSettings.keyQuotationType) ?? 'pos';
    }
    return prefs.getString('bill_type') ?? 'pos';
  }

  /// Paper size hint for system print dialog — 80mm roll for POS, A4 for normal.
  Future<PdfPageFormat> resolvePrintPageFormat(PrintBillData billData) async {
    final format = await resolvePdfFormat(billData);
    return format == 'normal' ? PdfPageFormat.a4 : PdfPageFormat.roll80;
  }

  Future<pw.Document> buildPdfDocument({
    required PrintBillData billData,
    required Shop shopDetails,
  }) async {
    final format = await resolvePdfFormat(billData);
    if (format == 'normal') {
      return generateNormalBillPdf(
        billData: billData,
        shopDetails: shopDetails,
      );
    }
    return generateBillPdf(billData: billData, shopDetails: shopDetails);
  }

  // Generate a PDF document from bill data (POS receipt format).
  // [pageFormat] lets system print use the selected paper (e.g. A4) while
  // keeping the same POS layout stretched to that width. Default is 80mm roll.
  Future<pw.Document> generateBillPdf({
    required PrintBillData billData,
    required Shop shopDetails,
    PdfPageFormat? pageFormat,
  }) async {
    final pdf = pw.Document();
    // Customer's total pending till date (local read; no-op for walk-ins).
    billData = await CustomerDueResolver.apply(billData);
    // Enabled Bill Print Settings custom_* columns → product field values.
    billData = await PrintBillCustomFieldsEnricher.apply(billData);

    // Check if customer details should be shown
    final prefs = await SharedPreferences.getInstance();
    final showCustomer = prefs.getBool('bill_show_customer_details') ?? true;
    final generateViaContact =
        prefs.getBool('bill_generate_via_contact') ?? false;

    final format = pageFormat ?? PdfPageFormat.roll80;
    // Keep roll height for long receipts even when printing on A4 width.
    final resolvedFormat = PdfPageFormat(
      format.width,
      format.height == double.infinity
          ? double.infinity
          : (format.height < PdfPageFormat.a4.height
                ? double.infinity
                : format.height),
      marginAll: 0,
    );

    // package:pdf builds pages lazily in Document.save(). Keep the cache via
    // a local capture — clearing _indic in finally here caused Marathi □□□
    // because _t() ran after the cache was already null.
    final indic = await _warmIndic(billData, shopDetails);
    final labels = _labels ?? PrintBillLabels.current();
    await ReportBrandingFooter.ensureLogoLoaded();
    pdf.addPage(
      pw.Page(
        pageFormat: resolvedFormat,
        margin: pw.EdgeInsets.symmetric(
          horizontal: resolvedFormat.width >= PdfPageFormat.a4.width * 0.9
              ? 36
              : 8,
          vertical: resolvedFormat.width >= PdfPageFormat.a4.width * 0.9
              ? 28
              : 10,
        ),
        build: (context) {
          _indic = indic;
          _labels = labels;
          return pw.LayoutBuilder(
            builder: (context, constraints) {
              final contentWidth =
                  constraints?.maxWidth ?? resolvedFormat.availableWidth;
              return pw.SizedBox(
                width: contentWidth,
                child: _buildBillContent(
                  billData,
                  shopDetails,
                  showCustomer,
                  generateViaContact,
                  contentWidth: contentWidth,
                ),
              );
            },
          );
        },
      ),
    );
    return pdf;
  }

  /// Bytes for a specific paper size (system print dialog paper changes).
  Future<Uint8List> buildPdfBytesForPageFormat({
    required PrintBillData billData,
    required Shop shopDetails,
    required PdfPageFormat pageFormat,
  }) async {
    final format = await resolvePdfFormat(billData);
    final pdf = format == 'normal'
        ? await generateNormalBillPdf(
            billData: billData,
            shopDetails: shopDetails,
          )
        : await generateBillPdf(
            billData: billData,
            shopDetails: shopDetails,
            pageFormat: pageFormat,
          );
    final bytes = await pdf.save();
    if (bytes.isEmpty) {
      throw Exception('PDF generation failed: empty bytes');
    }
    return bytes;
  }

  // Generate a Normal/Tabular A4 bill PDF (Krushi Seva Kendra style — half A4 page, compact)
  Future<pw.Document> generateNormalBillPdf({
    required PrintBillData billData,
    required Shop shopDetails,
  }) async {
    final pdf = pw.Document();
    // Customer's total pending till date (local read; no-op for walk-ins).
    billData = await CustomerDueResolver.apply(billData);
    // Enabled Bill Print Settings custom_* columns → product field values.
    billData = await PrintBillCustomFieldsEnricher.apply(billData);

    // Check if customer details should be shown
    final prefs = await SharedPreferences.getInstance();
    final showCustomer = prefs.getBool('bill_show_customer_details') ?? true;

    // See generateBillPdf: page build runs at save() — capture cache locally.
    final indic = await _warmIndic(billData, shopDetails);
    final labels = _labels ?? PrintBillLabels.current();
    await ReportBrandingFooter.ensureLogoLoaded();
    // Use standard A4 - content will naturally occupy half page for small bills
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(20),
        build: (context) {
          _indic = indic;
          _labels = labels;
          return pw.Align(
            alignment: pw.Alignment.topCenter,
            child: _buildNormalBillContent(billData, shopDetails, showCustomer),
          );
        },
      ),
    );
    return pdf;
  }

  // Build content for Normal/Tabular bill (Modern professional design - full A4 utilization)
  pw.Widget _buildNormalBillContent(
    PrintBillData billData,
    Shop shopDetails,
    bool showCustomer,
  ) {
    final primaryColor = PdfColor.fromHex('#1A1A1A'); // Black
    final accentColor = PdfColor.fromHex('#4A4A4A'); // Dark grey
    final lightBg = PdfColor.fromHex('#F5F5F5'); // Light grey
    final borderColor = PdfColor.fromInt(AppTheme.grey400.toARGB32());
    final thinBorder = pw.BorderSide(color: borderColor, width: 0.5);

    return pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: primaryColor, width: 1.5),
          ),
          child: pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            children: [
              // ═══════════════════════════════════════════ HEADER - Logo, Shop Name, Contact Details ═══════════════════════════════════════════
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 16,
                ),
                decoration: pw.BoxDecoration(
                  gradient: pw.LinearGradient(
                    colors: [primaryColor, accentColor],
                    begin: pw.Alignment.centerLeft,
                    end: pw.Alignment.centerRight,
                  ),
                ),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    // Logo on left
                    if (shopDetails.shopLogoBase64 != null &&
                        shopDetails.shopLogoBase64!.isNotEmpty)
                      pw.Container(
                        width: 50,
                        height: 50,
                        margin: const pw.EdgeInsets.only(right: 12),
                        decoration: pw.BoxDecoration(
                          color: PdfColor.fromInt(AppTheme.white.toARGB32()),
                          borderRadius: pw.BorderRadius.circular(6),
                        ),
                        padding: const pw.EdgeInsets.all(4),
                        child: pw.Image(
                          pw.MemoryImage(
                            base64Decode(shopDetails.shopLogoBase64!),
                          ),
                          fit: pw.BoxFit.contain,
                        ),
                      ),
                    // Shop details in center
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          _t(
                            shopDetails.shopName.isNotEmpty
                                ? shopDetails.shopName.toUpperCase()
                                : 'STORE',
                            style: pw.TextStyle(
                              fontSize: 20,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColor.fromInt(
                                AppTheme.white.toARGB32(),
                              ),
                              letterSpacing: 1.2,
                            ),
                          ),
                          if (shopDetails.address.isNotEmpty) ...[
                            pw.SizedBox(height: 2),
                            _t(
                              shopDetails.address,
                              style: pw.TextStyle(
                                fontSize: 9,
                                color: PdfColor.fromInt(
                                  AppTheme.white.toARGB32(),
                                ),
                              ),
                            ),
                          ],
                          pw.SizedBox(height: 2),
                          pw.Row(
                            children: [
                              if (shopDetails.phone.isNotEmpty)
                                _t(
                                  '${_billLabels.phPrefix}${shopDetails.phone}',
                                  style: pw.TextStyle(
                                    fontSize: 9,
                                    color: PdfColor.fromInt(
                                      AppTheme.white.toARGB32(),
                                    ),
                                  ),
                                ),
                              if (shopDetails.phone.isNotEmpty &&
                                  shopDetails.email != null &&
                                  shopDetails.email!.isNotEmpty)
                                pw.Text(
                                  ' | ',
                                  style: pw.TextStyle(
                                    fontSize: 9,
                                    color: PdfColor.fromInt(
                                      AppTheme.white.toARGB32(),
                                    ),
                                  ),
                                ),
                              if (shopDetails.email != null &&
                                  shopDetails.email!.isNotEmpty)
                                pw.Text(
                                  shopDetails.email!,
                                  style: pw.TextStyle(
                                    fontSize: 9,
                                    color: PdfColor.fromInt(
                                      AppTheme.white.toARGB32(),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    // GST / DL on right
                    if ((shopDetails.gstNumber != null &&
                            shopDetails.gstNumber!.isNotEmpty) ||
                        shopDetails.hasDrugLicence)
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        children: [
                          if (shopDetails.gstNumber != null &&
                              shopDetails.gstNumber!.isNotEmpty)
                            pw.Container(
                              padding: const pw.EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: pw.BoxDecoration(
                                color: PdfColor.fromInt(
                                  AppTheme.white.toARGB32(),
                                ),
                                borderRadius: pw.BorderRadius.circular(4),
                              ),
                              child: pw.Column(
                                children: [
                                  _t(
                                    _billLabels.gstin,
                                    style: pw.TextStyle(
                                      fontSize: 7,
                                      fontWeight: pw.FontWeight.bold,
                                      color: primaryColor,
                                    ),
                                  ),
                                  pw.Text(
                                    shopDetails.gstNumber!,
                                    style: pw.TextStyle(
                                      fontSize: 9,
                                      fontWeight: pw.FontWeight.bold,
                                      color: primaryColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (shopDetails.hasDrugLicence) ...[
                            pw.SizedBox(height: 4),
                            pw.Text(
                              '${_billLabels.dlColon}${shopDetails.drugLicenceNo!.trim()}',
                              style: pw.TextStyle(
                                fontSize: 8,
                                fontWeight: pw.FontWeight.bold,
                                color: primaryColor,
                              ),
                            ),
                          ],
                        ],
                      ),
                  ],
                ),
              ),

              // ═══════════════════════════════════════════ TAX INVOICE TITLE ═══════════════════════════════════════════
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.symmetric(vertical: 6),
                color: lightBg,
                child: pw.Center(
                  child: pw.Text(
                    billData.documentHeaderTitle,
                    style: pw.TextStyle(
                      fontSize: 14,
                      fontWeight: pw.FontWeight.bold,
                      letterSpacing: 2.0,
                    ),
                  ),
                ),
              ),

              // ═══════════════════════════════════════════ CUSTOMER & INVOICE INFO (3-column layout) ═══════════════════════════════════════════
              pw.Container(
                decoration: pw.BoxDecoration(
                  border: pw.Border(
                    bottom: pw.BorderSide(color: primaryColor, width: 0.5),
                  ),
                ),
                child: pw.Row(
                  children: [
                    // Left: Customer Details
                    pw.Expanded(
                      flex: 5,
                      child: pw.Container(
                        padding: const pw.EdgeInsets.all(10),
                        decoration: pw.BoxDecoration(
                          border: pw.Border(right: thinBorder),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            _t(
                              _billLabels.billTo,
                              style: pw.TextStyle(
                                fontSize: 8,
                                fontWeight: pw.FontWeight.bold,
                                color: accentColor,
                              ),
                            ),
                            pw.SizedBox(height: 4),
                            _t(
                              showCustomer &&
                                      billData.customerName != null &&
                                      billData.customerName!.isNotEmpty
                                  ? billData.customerName!.trim().toUpperCase()
                                  : _billLabels.cash,
                              maxLines: 4,
                              softWrap: true,
                              style: pw.TextStyle(
                                fontSize: 11,
                                fontWeight: pw.FontWeight.bold,
                                height: 1.2,
                              ),
                            ),
                            if (billData.customerPhone != null &&
                                billData.customerPhone!.isNotEmpty) ...[
                              pw.SizedBox(height: 2),
                              _t(
                                '${_billLabels.mobilePrefix}${billData.customerPhone}',
                                style: const pw.TextStyle(fontSize: 9),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    // Center: Invoice Details
                    pw.Expanded(
                      flex: 4,
                      child: pw.Container(
                        padding: const pw.EdgeInsets.all(10),
                        decoration: pw.BoxDecoration(
                          border: pw.Border(right: thinBorder),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            _buildInfoLine(
                              billData.numberLabel,
                              billData.billNumber,
                              bold: true,
                            ),
                            pw.SizedBox(height: 3),
                            _buildInfoLine(
                              _billLabels.date,
                              _formatDateNormal(billData.dateTime),
                            ),
                            pw.SizedBox(height: 3),
                            _buildInfoLine(
                              _billLabels.time,
                              _formatTime(billData.dateTime),
                            ),
                            if (billData.eventOrderDate != null) ...[
                              pw.SizedBox(height: 3),
                              _buildInfoLine(
                                _billLabels.eventDate,
                                _formatDateNormal(billData.eventOrderDate!),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    // Right: Owner/Prop details
                    pw.Expanded(
                      flex: 3,
                      child: pw.Container(
                        padding: const pw.EdgeInsets.all(10),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.end,
                          children: [
                            if (shopDetails.ownerName != null &&
                                shopDetails.ownerName!.isNotEmpty) ...[
                              pw.Row(
                                mainAxisAlignment: pw.MainAxisAlignment.end,
                                children: [
                                  _t(
                                    _billLabels.propPrefix,
                                    style: pw.TextStyle(
                                      fontSize: 9,
                                      fontWeight: pw.FontWeight.bold,
                                    ),
                                  ),
                                  _t(
                                    shopDetails.ownerName!,
                                    style: pw.TextStyle(
                                      fontSize: 9,
                                      fontWeight: pw.FontWeight.bold,
                                    ),
                                    textAlign: pw.TextAlign.right,
                                  ),
                                ],
                              ),
                            ],
                            if (shopDetails.phone.isNotEmpty) ...[
                              pw.SizedBox(height: 2),
                              _t(
                                '${_billLabels.phPrefix}${shopDetails.phone}',
                                style: const pw.TextStyle(fontSize: 8),
                                textAlign: pw.TextAlign.right,
                              ),
                            ],
                            if (shopDetails.email != null &&
                                shopDetails.email!.isNotEmpty) ...[
                              pw.SizedBox(height: 2),
                              pw.Text(
                                shopDetails.email!,
                                style: const pw.TextStyle(fontSize: 8),
                                textAlign: pw.TextAlign.right,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // ═══════════════════════════════════════════ ITEMS TABLE ═══════════════════════════════════════════
              _buildDynamicItemsTable(
                billData,
                thinBorder,
                pw.BorderSide(color: primaryColor, width: 0.5),
                isPharmacy: shopDetails.isPharmacy,
              ),

              // ═══════════════════════════════════════════ SUMMARY SECTION - Amounts & Amount in Words ═══════════════════════════════════════════
              pw.Container(
                decoration: pw.BoxDecoration(
                  border: pw.Border(
                    bottom: pw.BorderSide(color: primaryColor, width: 0.5),
                  ),
                ),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    // Left: Amount in Words + Terms
                    pw.Expanded(
                      flex: 6,
                      child: pw.Container(
                        padding: const pw.EdgeInsets.all(10),
                        decoration: pw.BoxDecoration(
                          border: pw.Border(right: thinBorder),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            _t(
                              _billLabels.amountInWords,
                              style: pw.TextStyle(
                                fontSize: 8,
                                fontWeight: pw.FontWeight.bold,
                                color: accentColor,
                              ),
                            ),
                            pw.SizedBox(height: 2),
                            pw.Text(
                              _numberToWords(billData.grandTotal),
                              style: pw.TextStyle(
                                fontSize: 10,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.SizedBox(height: 8),
                            pw.Row(
                              children: [
                                _t(
                                  '${_billLabels.totalItems}: ${billData.items.length}',
                                  style: pw.TextStyle(
                                    fontSize: 9,
                                    fontWeight: pw.FontWeight.bold,
                                  ),
                                ),
                                pw.SizedBox(width: 20),
                                _t(
                                  '${_billLabels.totalQty}: ${billData.printedTotalQuantity == billData.printedTotalQuantity.roundToDouble() ? billData.printedTotalQuantity.toInt() : billData.printedTotalQuantity.toStringAsFixed(2)}',
                                  style: pw.TextStyle(
                                    fontSize: 9,
                                    fontWeight: pw.FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            if (billData.hasAnyReturns) ...[
                              pw.SizedBox(height: 4),
                              _t(
                                '${_billLabels.returned}: ${billData.totalReturnedQuantity == billData.totalReturnedQuantity.roundToDouble() ? billData.totalReturnedQuantity.toInt() : billData.totalReturnedQuantity.toStringAsFixed(2)} ${_billLabels.qtyLabel.toLowerCase()} (-Rs.${billData.totalReturnedAmount.toStringAsFixed(2)})',
                                style: pw.TextStyle(
                                  fontSize: 8,
                                  fontWeight: pw.FontWeight.bold,
                                  color: PdfColor.fromInt(
                                    AppTheme.orange800.toARGB32(),
                                  ),
                                ),
                              ),
                            ],
                            if (shopDetails.termsAndConditions != null &&
                                shopDetails.termsAndConditions!.isNotEmpty) ...[
                              pw.SizedBox(height: 8),
                              _t(
                                _billLabels.termsAndConditions,
                                style: pw.TextStyle(
                                  fontSize: 8,
                                  fontWeight: pw.FontWeight.bold,
                                  color: accentColor,
                                ),
                              ),
                              pw.SizedBox(height: 2),
                              _t(
                                _formatTermsAndConditions(
                                  shopDetails.termsAndConditions!,
                                ),
                                style: const pw.TextStyle(fontSize: 7),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    // Right: Financial Summary
                    pw.Expanded(
                      flex: 4,
                      child: pw.Container(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Column(
                          children: [
                            // Subtotal = every printed line (products + service +
                            // extra charges), shown first so the rows below add up.
                            _buildSummaryRow(
                              _billLabels.subTotal,
                              billData.subtotal,
                            ),
                            if (billData.hasDiscount)
                              _buildSummaryRow(
                                _billLabels.discount,
                                billData.discountAmount!,
                                suffix: billData.discountPercent != null
                                    ? ' (${billData.discountPercent!.toStringAsFixed(0)}%)'
                                    : '',
                              ),
                            if (billData.hasGst) ...[
                              if (billData.cgstAmount > 0)
                                _buildSummaryRow(
                                  'CGST (${billData.cgstPercent.toStringAsFixed(1)}%)',
                                  billData.cgstAmount,
                                  color: PdfColor.fromInt(
                                    AppTheme.orange800.toARGB32(),
                                  ),
                                ),
                              if (billData.sgstAmount > 0)
                                _buildSummaryRow(
                                  'SGST (${billData.sgstPercent.toStringAsFixed(1)}%)',
                                  billData.sgstAmount,
                                  color: PdfColor.fromInt(
                                    AppTheme.orange800.toARGB32(),
                                  ),
                                ),
                              if (billData.igstAmount > 0)
                                _buildSummaryRow(
                                  'IGST (${billData.igstPercent.toStringAsFixed(1)}%)',
                                  billData.igstAmount,
                                  color: PdfColor.fromInt(
                                    AppTheme.orange800.toARGB32(),
                                  ),
                                ),
                              if (billData.otherTaxAmount > 0)
                                _buildSummaryRow(
                                  '${billData.otherTaxName.isNotEmpty ? billData.otherTaxName : "TAX"} (${billData.otherTaxPercent.toStringAsFixed(1)}%)',
                                  billData.otherTaxAmount,
                                  color: PdfColor.fromInt(
                                    AppTheme.orange800.toARGB32(),
                                  ),
                                ),
                              _buildSummaryRow(
                                _billLabels.totalTax,
                                billData.totalTaxAmount,
                                bold: true,
                                color: PdfColor.fromInt(
                                  AppTheme.orange900.toARGB32(),
                                ),
                              ),
                            ],
                            if (billData.hasRoundOff)
                              _buildSummaryRow(
                                _billLabels.roundOff,
                                billData.roundOff,
                              ),
                            pw.Container(
                              margin: const pw.EdgeInsets.only(top: 4),
                              padding: const pw.EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 6,
                              ),
                              decoration: pw.BoxDecoration(
                                color: primaryColor,
                                borderRadius: pw.BorderRadius.circular(4),
                              ),
                              child: pw.Row(
                                mainAxisAlignment:
                                    pw.MainAxisAlignment.spaceBetween,
                                children: [
                                  _t(
                                    _billLabels.grandTotal,
                                    style: pw.TextStyle(
                                      fontSize: 10,
                                      fontWeight: pw.FontWeight.bold,
                                      color: PdfColor.fromInt(
                                        AppTheme.white.toARGB32(),
                                      ),
                                    ),
                                  ),
                                  pw.Text(
                                    'Rs. ${billData.grandTotal.toStringAsFixed(2)}',
                                    style: pw.TextStyle(
                                      fontSize: 12,
                                      fontWeight: pw.FontWeight.bold,
                                      color: PdfColor.fromInt(
                                        AppTheme.white.toARGB32(),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (billData.hasPaymentInfo) ...[
                              pw.SizedBox(height: 6),
                              _buildSummaryRow(
                                _billLabels.paidAmount,
                                billData.paidAmount ?? 0,
                                color: PdfColor.fromInt(
                                  AppTheme.green800.toARGB32(),
                                ),
                              ),
                              if (billData.hasPendingAmount)
                                _buildSummaryRow(
                                  _billLabels.balanceDueTitle,
                                  billData.pendingAmount!,
                                  bold: true,
                                  color: PdfColor.fromInt(
                                    AppTheme.red700.toARGB32(),
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // ═══════════════════════════════════════════ TOTAL DUE (if customer has running balance) ═══════════════════════════════════════════
              if (billData.hasTotalDue)
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  color: PdfColor.fromInt(AppTheme.orange50.toARGB32()),
                  child: pw.Column(
                    children: [
                      if (billData.previousDueAmount > 0) ...[
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            _t(
                              _billLabels.previousDue,
                              style: pw.TextStyle(
                                fontSize: 9,
                                color: PdfColor.fromInt(
                                  AppTheme.orange900.toARGB32(),
                                ),
                              ),
                            ),
                            pw.Text(
                              'Rs. ${billData.previousDueAmount.toStringAsFixed(2)}',
                              style: pw.TextStyle(
                                fontSize: 9,
                                color: PdfColor.fromInt(
                                  AppTheme.orange900.toARGB32(),
                                ),
                              ),
                            ),
                          ],
                        ),
                        pw.SizedBox(height: 3),
                      ],
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          _t(
                            _billLabels.totalDueAmountTillDate,
                            style: pw.TextStyle(
                              fontSize: 11,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColor.fromInt(
                                AppTheme.orange900.toARGB32(),
                              ),
                            ),
                          ),
                          pw.Text(
                            'Rs. ${billData.totalDueAmount!.toStringAsFixed(2)}',
                            style: pw.TextStyle(
                              fontSize: 12,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColor.fromInt(
                                AppTheme.orange900.toARGB32(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

              // ═══════════════════════════════════════════ FOOTER - Bank Details, QR Code, Signatures ═══════════════════════════════════════════
              pw.Container(
                padding: const pw.EdgeInsets.all(12),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    // Left: Bank Details + QR Code
                    pw.Expanded(
                      flex: 5,
                      child: pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          // QR Code — prefers UPI amount QR (same as Scan QR)
                          if (_hasBillPaymentQr(billData, shopDetails))
                            pw.Container(
                              margin: const pw.EdgeInsets.only(right: 12),
                              child: _buildBillPaymentQr(
                                billData: billData,
                                shopDetails: shopDetails,
                                size: 65,
                                accentColor: accentColor,
                                bordered: true,
                              ),
                            ),
                          // Bank Details
                          if ((shopDetails.bankName != null &&
                                  shopDetails.bankName!.isNotEmpty) ||
                              (shopDetails.accountNumber != null &&
                                  shopDetails.accountNumber!.isNotEmpty))
                            pw.Expanded(
                              child: pw.Container(
                                padding: const pw.EdgeInsets.all(8),
                                decoration: pw.BoxDecoration(
                                  color: lightBg,
                                  borderRadius: pw.BorderRadius.circular(4),
                                  border: pw.Border.all(
                                    color: borderColor,
                                    width: 0.5,
                                  ),
                                ),
                                child: pw.Column(
                                  crossAxisAlignment:
                                      pw.CrossAxisAlignment.start,
                                  children: [
                                    _t(
                                      _billLabels.bankDetails,
                                      style: pw.TextStyle(
                                        fontSize: 9,
                                        fontWeight: pw.FontWeight.bold,
                                        color: accentColor,
                                      ),
                                    ),
                                    pw.SizedBox(height: 4),
                                    if (shopDetails.bankName != null &&
                                        shopDetails.bankName!.isNotEmpty)
                                      _t(
                                        shopDetails.bankName!,
                                        style: pw.TextStyle(
                                          fontSize: 8,
                                          fontWeight: pw.FontWeight.bold,
                                        ),
                                      ),
                                    if (shopDetails.accountHolderName != null &&
                                        shopDetails
                                            .accountHolderName!
                                            .isNotEmpty)
                                      pw.Row(
                                        children: [
                                          _t(
                                            _billLabels.acNamePrefix,
                                            style: const pw.TextStyle(
                                              fontSize: 8,
                                            ),
                                          ),
                                          pw.Expanded(
                                            child: _t(
                                              shopDetails.accountHolderName!,
                                              style: const pw.TextStyle(
                                                fontSize: 8,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    if (shopDetails.accountNumber != null &&
                                        shopDetails.accountNumber!.isNotEmpty)
                                      _t(
                                        '${_billLabels.acNoPrefix}${shopDetails.accountNumber}',
                                        style: const pw.TextStyle(fontSize: 8),
                                      ),
                                    if (shopDetails.ifscCode != null &&
                                        shopDetails.ifscCode!.isNotEmpty)
                                      _t(
                                        '${_billLabels.ifscPrefix}${shopDetails.ifscCode}',
                                        style: const pw.TextStyle(fontSize: 8),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    // Right: Signatures
                    pw.Expanded(
                      flex: 4,
                      child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        children: [
                          // Customer Signature
                          pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.center,
                            children: [
                              pw.SizedBox(height: 25),
                              pw.Container(
                                width: 90,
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
                              _t(
                                _billLabels.customerSignature,
                                style: const pw.TextStyle(fontSize: 8),
                              ),
                            ],
                          ),
                          // Authorized Signature
                          pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.center,
                            children: [
                              pw.Row(
                                mainAxisSize: pw.MainAxisSize.min,
                                children: [
                                  pw.Text(
                                    'For ',
                                    style: pw.TextStyle(
                                      fontSize: 8,
                                      fontWeight: pw.FontWeight.bold,
                                    ),
                                  ),
                                  _t(
                                    shopDetails.shopName.isNotEmpty
                                        ? shopDetails.shopName.toUpperCase()
                                        : 'STORE',
                                    style: pw.TextStyle(
                                      fontSize: 8,
                                      fontWeight: pw.FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              pw.SizedBox(height: 3),
                              if (shopDetails.signatureBase64 != null &&
                                  shopDetails.signatureBase64!.isNotEmpty)
                                pw.Container(
                                  width: 70,
                                  height: 30,
                                  child: pw.Image(
                                    pw.MemoryImage(
                                      base64Decode(
                                        shopDetails.signatureBase64!,
                                      ),
                                    ),
                                    fit: pw.BoxFit.contain,
                                  ),
                                )
                              else
                                pw.SizedBox(height: 20),
                              pw.Container(
                                width: 90,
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
                              _t(
                                _billLabels.authorizedSignatory,
                                style: const pw.TextStyle(fontSize: 8),
                              ),
                            ],
                          ),
                        ],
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

  // Helper for info line in customer/invoice section
  pw.Widget _buildInfoLine(String label, String value, {bool bold = false}) {
    return pw.Row(
      children: [
        _t(
          '$label: ',
          style: pw.TextStyle(
            fontSize: 9,
            color: PdfColor.fromInt(AppTheme.grey700.toARGB32()),
          ),
        ),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 9,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      ],
    );
  }

  // Helper for summary rows
  pw.Widget _buildSummaryRow(
    String label,
    double amount, {
    bool bold = false,
    String suffix = '',
    PdfColor? color,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          _t(
            '$label$suffix',
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: color,
            ),
          ),
          pw.Text(
            amount.toStringAsFixed(2),
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // Convert number to words (Indian numbering system)
  String _numberToWords(double amount) {
    final rupees = amount.floor();
    final paise = ((amount - rupees) * 100).round();

    if (rupees == 0 && paise == 0) return 'Zero Rupees Only';

    final ones = [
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

    String twoDigits(int n) {
      if (n < 20) return ones[n];
      return '${tens[n ~/ 10]} ${ones[n % 10]}'.trim();
    }

    String threeDigits(int n) {
      if (n < 100) return twoDigits(n);
      return '${ones[n ~/ 100]} Hundred ${twoDigits(n % 100)}'.trim();
    }

    String result = '';
    if (rupees >= 10000000) {
      result += '${twoDigits(rupees ~/ 10000000)} Crore ';
      result += threeDigits((rupees % 10000000) ~/ 100000);
      if ((rupees % 10000000) ~/ 100000 > 0) result += ' Lakh ';
    } else if (rupees >= 100000) {
      result += '${twoDigits(rupees ~/ 100000)} Lakh ';
    }
    if (rupees >= 1000) {
      final thousands = (rupees % 100000) ~/ 1000;
      if (thousands > 0) result += '${twoDigits(thousands)} Thousand ';
    }
    final remainder = rupees % 1000;
    if (remainder > 0) result += threeDigits(remainder);

    result = result.trim();
    if (result.isEmpty) result = 'Zero';

    String finalResult = '$result Rupees';
    if (paise > 0) {
      finalResult += ' and ${twoDigits(paise)} Paise';
    }
    return '$finalResult Only';
  }

  List<({String id, String name})> _visibleCustomPrintColumns() {
    final settings = BillReportSettingsService.instance;
    return BillPrintCustomColumns.visibleFromSettings(
      settings.columns.map(
        (c) => (id: c.id, name: c.name, isVisible: c.isVisible),
      ),
    );
  }

  List<String> _customFieldDetailLines(PrintBillItem item) {
    final visible = _visibleCustomPrintColumns();
    if (visible.isEmpty) return const [];
    return BillPrintCustomColumns.detailLines(
      visibleCustomColumns: visible,
      productCustomFields: item.customFields,
      definitions: ProductSettingsService.instance.activeCustomColumns,
    );
  }

  // Compact table header cell
  pw.Widget _buildCompactHeaderCell(
    String text, {
    pw.TextAlign align = pw.TextAlign.center,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: _t(
        text,
        style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
        textAlign: align,
      ),
    );
  }

  // Compact table data cell
  pw.Widget _buildCompactCell(
    String text, {
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      child: pw.Text(
        text,
        style: const pw.TextStyle(fontSize: 8),
        textAlign: align,
      ),
    );
  }

  // Build dynamic items table based on visible columns from settings
  pw.Widget _buildDynamicItemsTable(
    PrintBillData billData,
    pw.BorderSide thinBorder,
    pw.BorderSide borderSide, {
    bool isPharmacy = false,
  }) {
    final settings = BillReportSettingsService.instance;
    final pharmacyCols = PharmacyPrintColumns.visible(
      items: billData.items,
      settingVisible: settings.isColumnVisible,
      isPharmacy: isPharmacy,
    );

    // Define column configurations (built-ins). custom_* added below.
    // Widths are proportional flex via BillPrintColumnWidths (not fixed px).
    final allColumns = <String, _ColumnConfig>{
      'sr_no': _ColumnConfig(_billLabels.sr, pw.TextAlign.center),
      'product_name': _ColumnConfig(_billLabels.particulars, pw.TextAlign.left),
      'hsn_code': _ColumnConfig(_billLabels.hsn, pw.TextAlign.center),
      'company': _ColumnConfig(_billLabels.company, pw.TextAlign.left),
      PharmacyPrintColumns.batchNo: _ColumnConfig(
        _billLabels.batch,
        pw.TextAlign.center,
      ),
      PharmacyPrintColumns.expiry: _ColumnConfig(
        _billLabels.exp,
        pw.TextAlign.center,
      ),
      PharmacyPrintColumns.mrp: _ColumnConfig(
        _billLabels.mrp,
        pw.TextAlign.right,
      ),
      'quantity': _ColumnConfig(_billLabels.qtyLabel, pw.TextAlign.center),
      'unit': _ColumnConfig(_billLabels.unit, pw.TextAlign.center),
      'rate': _ColumnConfig(_billLabels.rate, pw.TextAlign.right),
      'discount': _ColumnConfig(_billLabels.disc, pw.TextAlign.right),
      'tax': _ColumnConfig(_billLabels.tax, pw.TextAlign.right),
      'amount': _ColumnConfig(_billLabels.amount, pw.TextAlign.right),
    };

    // Settings order: every enabled built-in + custom_* becomes a real table
    // column (not only sub-lines). Pharmacy Batch/Expiry/MRP may be forced on.
    final invoiceColumns = BillPrintCustomColumns.visibleInvoiceTableColumns(
      settings.columns.map(
        (c) => (id: c.id, name: c.name, isVisible: c.isVisible),
      ),
      forceIncludeIds: pharmacyCols,
    );
    for (final col in invoiceColumns) {
      if (BillReportCustomFields.isCustomColumnId(col.id) &&
          !allColumns.containsKey(col.id)) {
        final header = col.name.trim().isEmpty ? col.id : col.name.trim();
        allColumns[col.id] = _ColumnConfig(header, pw.TextAlign.left);
      }
    }

    final visibleColumnIds = <String>[
      for (final col in invoiceColumns)
        if (allColumns.containsKey(col.id)) col.id,
    ];

    // Fallback: if no columns are visible, show default columns
    if (visibleColumnIds.isEmpty) {
      visibleColumnIds.addAll([
        'sr_no',
        'product_name',
        'quantity',
        'rate',
        'amount',
      ]);
    }

    // Proportional flex widths — scale with visible column count (1–6 + customs).
    final flexByIndex = BillPrintColumnWidths.flexByIndex(visibleColumnIds);
    final columnWidths = <int, pw.TableColumnWidth>{
      for (final e in flexByIndex.entries) e.key: pw.FlexColumnWidth(e.value),
    };

    // Build header row
    final headerCells = visibleColumnIds.map((colId) {
      final config = allColumns[colId]!;
      return _buildCompactHeaderCell(config.header, align: config.align);
    }).toList();

    // Build item rows
    final itemRows = <pw.TableRow>[];
    for (int index = 0; index < billData.items.length; index++) {
      final item = billData.items[index];

      final cells = visibleColumnIds.map((colId) {
        switch (colId) {
          case 'sr_no':
            return _buildCompactCell(
              '${index + 1}',
              align: pw.TextAlign.center,
            );
          case 'product_name':
            // Custom_* are real table columns on Normal A4 — no sub-lines here.
            return pw.Padding(
              padding: const pw.EdgeInsets.all(4),
              child: _t(
                item.name.isNotEmpty ? item.name : '-',
                style: const pw.TextStyle(fontSize: 9),
              ),
            );
          case 'hsn_code':
            return _buildCompactCell(
              (item.hsnCode != null && item.hsnCode!.isNotEmpty)
                  ? item.hsnCode!
                  : '-',
              align: pw.TextAlign.center,
            );
          case 'company':
            return _buildCompactCell(
              (item.companyName != null && item.companyName!.isNotEmpty)
                  ? item.companyName!
                  : '-',
              align: pw.TextAlign.left,
            );
          case PharmacyPrintColumns.batchNo:
          case PharmacyPrintColumns.expiry:
          case PharmacyPrintColumns.mrp:
            return _buildCompactCell(
              PharmacyPrintColumns.cell(item, colId),
              align: colId == PharmacyPrintColumns.mrp
                  ? pw.TextAlign.right
                  : pw.TextAlign.center,
            );
          case 'quantity':
            return _buildCompactCell(
              item.displayQuantity,
              align: pw.TextAlign.center,
            );
          case 'unit':
            return _buildCompactCell(
              item.displayUnitLabel,
              align: pw.TextAlign.center,
            );
          case 'rate':
            final r = item.displayRate;
            return _buildCompactCell(
              r > 0 ? r.toStringAsFixed(2) : '-',
              align: pw.TextAlign.right,
            );
          case 'discount':
            return _buildCompactCell(
              '-',
              align: pw.TextAlign.right,
            ); // Discount per item not available
          case 'tax':
            final taxAmt = item.cgstAmount + item.sgstAmount;
            return _buildCompactCell(
              taxAmt > 0 ? taxAmt.toStringAsFixed(2) : '-',
              align: pw.TextAlign.right,
            );
          case 'amount':
            return _buildCompactCell(
              item.amount > 0 ? item.amount.toStringAsFixed(2) : '-',
              align: pw.TextAlign.right,
            );
          default:
            if (BillReportCustomFields.isCustomColumnId(colId)) {
              return pw.Padding(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 3,
                ),
                child: _t(
                  BillPrintCustomColumns.tableCellValue(
                    columnId: colId,
                    productCustomFields: item.customFields,
                    definitions:
                        ProductSettingsService.instance.activeCustomColumns,
                  ),
                  style: const pw.TextStyle(fontSize: 8),
                ),
              );
            }
            return _buildCompactCell('-');
        }
      }).toList();

      itemRows.add(pw.TableRow(children: cells));

      // Add GST sub-row if tax column is visible and item has GST
      if (settings.isColumnVisible('tax') && item.hasItemGst) {
        final gstCells = visibleColumnIds.map((colId) {
          if (colId == 'product_name') {
            return pw.Padding(
              padding: const pw.EdgeInsets.only(
                left: 8,
                top: 0,
                bottom: 2,
                right: 4,
              ),
              child: pw.Row(
                children: [
                  if (item.cgstPercent > 0)
                    pw.Text(
                      'CGST(${item.cgstPercent.toStringAsFixed(1)}%): ${item.cgstAmount.toStringAsFixed(2)}',
                      style: pw.TextStyle(
                        fontSize: 7,
                        color: PdfColor.fromInt(AppTheme.orange800.toARGB32()),
                      ),
                    ),
                  if (item.cgstPercent > 0 && item.sgstPercent > 0)
                    pw.Text(
                      '  |  ',
                      style: pw.TextStyle(
                        fontSize: 7,
                        color: PdfColor.fromInt(AppTheme.grey600.toARGB32()),
                      ),
                    ),
                  if (item.sgstPercent > 0)
                    pw.Text(
                      'SGST(${item.sgstPercent.toStringAsFixed(1)}%): ${item.sgstAmount.toStringAsFixed(2)}',
                      style: pw.TextStyle(
                        fontSize: 7,
                        color: PdfColor.fromInt(AppTheme.orange800.toARGB32()),
                      ),
                    ),
                ],
              ),
            );
          }
          return _buildCompactCell('');
        }).toList();
        itemRows.add(pw.TableRow(children: gstCells));
      }
    }

    // Other charges as rows directly below product items
    if (billData.hasExtraCharges) {
      for (final charge in billData.extraCharges) {
        if (charge.amount <= 0) continue;
        final cells = visibleColumnIds.map((colId) {
          switch (colId) {
            case 'sr_no':
              return _buildCompactCell('', align: pw.TextAlign.center);
            case 'product_name':
              return pw.Padding(
                padding: const pw.EdgeInsets.all(4),
                child: pw.Text(
                  charge.label,
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              );
            case 'quantity':
              return _buildCompactCell('-', align: pw.TextAlign.center);
            case 'rate':
            case 'amount':
              return _buildCompactCell(
                charge.amount.toStringAsFixed(2),
                align: pw.TextAlign.right,
              );
            default:
              return _buildCompactCell('-');
          }
        }).toList();
        itemRows.add(pw.TableRow(children: cells));
      }
    }

    return pw.Table(
      border: pw.TableBorder(horizontalInside: thinBorder, bottom: borderSide),
      columnWidths: columnWidths,
      children: [
        pw.TableRow(
          decoration: pw.BoxDecoration(
            color: PdfColor.fromInt(AppTheme.grey200.toARGB32()),
          ),
          children: headerCells,
        ),
        ...itemRows,
      ],
    );
  }

  String _formatDateNormal(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year;
    return '$day/$month/$year';
  }

  String _formatTime(DateTime date) {
    final hour = date.hour > 12
        ? date.hour - 12
        : (date.hour == 0 ? 12 : date.hour);
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $period';
  }

  pw.Widget _buildBillContent(
    PrintBillData billData,
    Shop shopDetails,
    bool showCustomer,
    bool generateViaContact, {
    double? contentWidth,
  }) {
    // 80mm thermal receipt — stretch so QR|bank Row gets a real width bound.
    final receiptWidth = contentWidth ?? double.infinity;
    final muted = PdfColor.fromInt(AppTheme.grey600.toARGB32());
    final hasLogo =
        shopDetails.shopLogoBase64 != null &&
        shopDetails.shopLogoBase64!.isNotEmpty;
    final hasProp =
        shopDetails.ownerName != null && shopDetails.ownerName!.isNotEmpty;
    final qtyLabel =
        billData.printedTotalQuantity ==
            billData.printedTotalQuantity.roundToDouble()
        ? billData.printedTotalQuantity.toInt().toString()
        : billData.printedTotalQuantity.toStringAsFixed(2);

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        // Header: logo left; title + address centered in remaining width
        pw.Container(
          width: receiptWidth,
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              if (hasLogo) ...[
                pw.Container(
                  width: 36,
                  height: 36,
                  margin: const pw.EdgeInsets.only(right: 6),
                  child: pw.Image(
                    pw.MemoryImage(base64Decode(shopDetails.shopLogoBase64!)),
                    fit: pw.BoxFit.contain,
                  ),
                ),
              ],
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    // Long shop names shrink (never truncate) so the full name
                    // always prints; the PDF engine also splits overlong words.
                    _t(
                      shopDetails.shopName.isNotEmpty
                          ? shopDetails.shopName.toUpperCase()
                          : 'STORE',
                      textAlign: pw.TextAlign.center,
                      softWrap: true,
                      style: pw.TextStyle(
                        fontSize: posShopNameFontSize(shopDetails.shopName),
                        fontWeight: pw.FontWeight.bold,
                        letterSpacing: 0.2,
                        height: 1.15,
                      ),
                    ),
                    if (shopDetails.address.isNotEmpty) ...[
                      pw.SizedBox(height: 2),
                      _t(
                        shopDetails.address.replaceAll('\n', ' ').trim(),
                        textAlign: pw.TextAlign.center,
                        maxLines: 3,
                        softWrap: true,
                        style: const pw.TextStyle(fontSize: 7, height: 1.2),
                      ),
                    ],
                    if (hasProp || shopDetails.phone.isNotEmpty) ...[
                      pw.SizedBox(height: 2),
                      _t(
                        [
                          if (hasProp)
                            '${_billLabels.propPrefix}${shopDetails.ownerName}',
                          if (shopDetails.phone.isNotEmpty)
                            '${_billLabels.phPrefix}${shopDetails.phone}',
                        ].join('  ·  '),
                        textAlign: pw.TextAlign.center,
                        maxLines: 2,
                        softWrap: true,
                        style: const pw.TextStyle(fontSize: 7, height: 1.2),
                      ),
                    ],
                    if (shopDetails.gstNumber != null &&
                        shopDetails.gstNumber!.isNotEmpty) ...[
                      pw.SizedBox(height: 2),
                      _t(
                        '${_billLabels.gstinColon}${shopDetails.gstNumber}',
                        textAlign: pw.TextAlign.center,
                        maxLines: 1,
                        style: pw.TextStyle(
                          fontSize: 6,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ],
                    if (shopDetails.hasDrugLicence) ...[
                      pw.SizedBox(height: 1),
                      _t(
                        '${_billLabels.dlColon}${shopDetails.drugLicenceNo!.trim()}',
                        textAlign: pw.TextAlign.center,
                        maxLines: 1,
                        style: pw.TextStyle(
                          fontSize: 6,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),

        pw.SizedBox(height: 6),
        _buildDashedDivider(),
        pw.SizedBox(height: 5),

        if (billData.isQuotation || billData.documentTitle != null) ...[
          pw.Text(
            billData.documentHeaderTitle,
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              letterSpacing: 1.2,
            ),
            textAlign: pw.TextAlign.center,
          ),
          pw.SizedBox(height: 4),
          _buildDashedDivider(),
          pw.SizedBox(height: 5),
        ],

        // Bill meta
        pw.Container(
          width: receiptWidth,
          child: pw.Column(
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    '${billData.numberLabel}:',
                    style: const pw.TextStyle(fontSize: 8),
                  ),
                  pw.Text(
                    billData.billNumber,
                    style: pw.TextStyle(
                      fontSize: 8,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
              if (billData.employeeToken != null) ...[
                pw.SizedBox(height: 3),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    _t(
                      _billLabels.tokenColon,
                      style: const pw.TextStyle(fontSize: 8),
                    ),
                    pw.Text(
                      '${billData.employeeToken}',
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
              if (billData.quotationTitle != null &&
                  billData.quotationTitle!.isNotEmpty) ...[
                pw.SizedBox(height: 3),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    _t(
                      _billLabels.titleColon,
                      style: const pw.TextStyle(fontSize: 8),
                    ),
                    pw.Expanded(
                      child: pw.Text(
                        billData.quotationTitle!,
                        style: pw.TextStyle(
                          fontSize: 8,
                          fontWeight: pw.FontWeight.bold,
                        ),
                        textAlign: pw.TextAlign.right,
                      ),
                    ),
                  ],
                ),
              ],
              pw.SizedBox(height: 3),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  _t(
                    _billLabels.dateColon,
                    style: const pw.TextStyle(fontSize: 8),
                  ),
                  pw.Text(
                    _formatDate(billData.dateTime),
                    style: pw.TextStyle(
                      fontSize: 8,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
              if (billData.eventOrderDate != null) ...[
                pw.SizedBox(height: 3),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    _t(
                      _billLabels.eventDateColon,
                      style: const pw.TextStyle(fontSize: 8),
                    ),
                    pw.Text(
                      _formatDate(billData.eventOrderDate!),
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
              if (_shouldShowCustomerBlock(
                billData,
                showCustomer,
                generateViaContact,
              )) ...[
                pw.SizedBox(height: 3),
                ..._buildPosCustomerRows(
                  billData,
                  showCustomer,
                  generateViaContact,
                ),
              ],
            ],
          ),
        ),

        pw.SizedBox(height: 5),
        _buildDashedDivider(),
        pw.SizedBox(height: 5),

        // Items header
        pw.Container(
          width: receiptWidth,
          child: pw.Row(
            children: [
              pw.Expanded(
                flex: 5,
                child: _t(
                  _billLabels.item,
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.SizedBox(
                width: 52,
                child: _t(
                  _billLabels.qty,
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                  textAlign: pw.TextAlign.center,
                ),
              ),
              pw.SizedBox(
                width: 44,
                child: _t(
                  _billLabels.rate,
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                  textAlign: pw.TextAlign.right,
                ),
              ),
              pw.SizedBox(
                width: 48,
                child: _t(
                  _billLabels.amt,
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                  textAlign: pw.TextAlign.right,
                ),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 3),

        // Items
        ...billData.items.expand(
          (item) => [
            pw.Container(
              width: receiptWidth,
              padding: const pw.EdgeInsets.only(bottom: 3),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    flex: 5,
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        _t(
                          item.name,
                          style: pw.TextStyle(
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        if (item.companyName != null &&
                            item.companyName!.isNotEmpty)
                          _t(
                            item.companyName!,
                            style: pw.TextStyle(fontSize: 6, color: muted),
                          ),
                        if (item.hsnCode != null && item.hsnCode!.isNotEmpty)
                          pw.Text(
                            'HSN:${item.hsnCode}',
                            style: pw.TextStyle(fontSize: 6, color: muted),
                          ),
                        for (final line in _customFieldDetailLines(item))
                          _t(
                            line,
                            style: pw.TextStyle(fontSize: 6, color: muted),
                          ),
                      ],
                    ),
                  ),
                  pw.SizedBox(
                    width: 52,
                    child: pw.Text(
                      item.displayQuantity,
                      style: const pw.TextStyle(fontSize: 8),
                      textAlign: pw.TextAlign.center,
                    ),
                  ),
                  pw.SizedBox(
                    width: 44,
                    child: pw.Text(
                      item.displayRate.toStringAsFixed(2),
                      style: const pw.TextStyle(fontSize: 8),
                      textAlign: pw.TextAlign.right,
                    ),
                  ),
                  pw.SizedBox(
                    width: 48,
                    child: pw.Text(
                      item.amount.toStringAsFixed(2),
                      style: const pw.TextStyle(fontSize: 8),
                      textAlign: pw.TextAlign.right,
                    ),
                  ),
                ],
              ),
            ),
            if (item.hasReturns)
              pw.Padding(
                padding: const pw.EdgeInsets.only(left: 2, bottom: 2),
                child: pw.Text(
                  'Ret: -${item.returnedQuantity} qty (-Rs.${item.returnedAmount.toStringAsFixed(2)})',
                  style: pw.TextStyle(
                    fontSize: 6,
                    color: PdfColor.fromInt(AppTheme.orange800.toARGB32()),
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            if (item.hasItemGst)
              pw.Padding(
                padding: const pw.EdgeInsets.only(left: 2, bottom: 2),
                child: pw.Text(
                  'GST: CGST ${item.cgstPercent.toStringAsFixed(1)}%=${item.cgstAmount.toStringAsFixed(2)} | SGST ${item.sgstPercent.toStringAsFixed(1)}%=${item.sgstAmount.toStringAsFixed(2)}',
                  style: pw.TextStyle(fontSize: 5, color: muted),
                ),
              ),
          ],
        ),

        // Extra charge lines - directly below product items (no section label)
        if (billData.hasExtraCharges) ...[
          for (final charge in billData.extraCharges)
            if (charge.amount > 0)
              pw.Container(
                width: receiptWidth,
                padding: const pw.EdgeInsets.only(bottom: 2),
                child: pw.Row(
                  children: [
                    pw.Expanded(
                      flex: 5,
                      child: pw.Text(
                        charge.label,
                        style: pw.TextStyle(
                          fontSize: 8,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ),
                    pw.SizedBox(
                      width: 52,
                      child: pw.Text(
                        '-',
                        style: const pw.TextStyle(fontSize: 8),
                        textAlign: pw.TextAlign.center,
                      ),
                    ),
                    pw.SizedBox(
                      width: 44,
                      child: pw.Text(
                        charge.amount.toStringAsFixed(2),
                        style: const pw.TextStyle(fontSize: 8),
                        textAlign: pw.TextAlign.right,
                      ),
                    ),
                    pw.SizedBox(
                      width: 48,
                      child: pw.Text(
                        charge.amount.toStringAsFixed(2),
                        style: const pw.TextStyle(fontSize: 8),
                        textAlign: pw.TextAlign.right,
                      ),
                    ),
                  ],
                ),
              ),
        ],

        pw.SizedBox(height: 2),
        _buildDashedDivider(),
        pw.SizedBox(height: 5),

        // Totals
        pw.Container(
          width: receiptWidth,
          child: pw.Column(
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  _t(
                    '${_billLabels.totalItems}: ${billData.items.length}',
                    style: const pw.TextStyle(fontSize: 8),
                  ),
                  _t(
                    '${_billLabels.qtyLabel}: $qtyLabel',
                    style: const pw.TextStyle(fontSize: 8),
                  ),
                ],
              ),
              pw.SizedBox(height: 4),
              if (billData.hasAnyReturns) ...[
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    _t(
                      '${_billLabels.returned}:',
                      style: pw.TextStyle(
                        fontSize: 8,
                        color: PdfColor.fromInt(AppTheme.orange800.toARGB32()),
                      ),
                    ),
                    pw.Text(
                      '-Rs.${billData.totalReturnedAmount.toStringAsFixed(2)}',
                      style: pw.TextStyle(
                        fontSize: 8,
                        color: PdfColor.fromInt(AppTheme.orange800.toARGB32()),
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 2),
              ],
              _buildPOSTotalRow(_billLabels.subtotal, billData.subtotal),
              if (billData.discountAmount != null &&
                  billData.discountAmount! > 0) ...[
                pw.SizedBox(height: 2),
                _buildPOSTotalRow(
                  '${_billLabels.discount}${billData.discountPercent != null ? ' (${billData.discountPercent!.toStringAsFixed(0)}%)' : ''}',
                  billData.discountAmount!,
                ),
              ],
              if (billData.hasGst) ...[
                pw.SizedBox(height: 3),
                if (billData.cgstAmount > 0)
                  _buildPOSTotalRow(
                    'CGST (${billData.cgstPercent.toStringAsFixed(1)}%)',
                    billData.cgstAmount,
                  ),
                if (billData.sgstAmount > 0) ...[
                  pw.SizedBox(height: 1),
                  _buildPOSTotalRow(
                    'SGST (${billData.sgstPercent.toStringAsFixed(1)}%)',
                    billData.sgstAmount,
                  ),
                ],
                if (billData.igstAmount > 0) ...[
                  pw.SizedBox(height: 1),
                  _buildPOSTotalRow(
                    'IGST (${billData.igstPercent.toStringAsFixed(1)}%)',
                    billData.igstAmount,
                  ),
                ],
                if (billData.otherTaxAmount > 0) ...[
                  pw.SizedBox(height: 1),
                  _buildPOSTotalRow(
                    '${billData.otherTaxName.isNotEmpty ? billData.otherTaxName : "Tax"} (${billData.otherTaxPercent.toStringAsFixed(1)}%)',
                    billData.otherTaxAmount,
                  ),
                ],
                pw.SizedBox(height: 2),
                _buildPOSTotalRow(
                  _billLabels.totalTax,
                  billData.totalTaxAmount,
                  bold: true,
                ),
                if (billData.isTaxInclusive) ...[
                  pw.SizedBox(height: 2),
                  _t(
                    _billLabels.pricesInclusiveGst,
                    style: pw.TextStyle(
                      fontSize: 6,
                      fontStyle: pw.FontStyle.italic,
                      color: muted,
                    ),
                  ),
                ],
              ],
              if (billData.hasRoundOff) ...[
                pw.SizedBox(height: 2),
                _buildPOSTotalRow(_billLabels.roundOff, billData.roundOff),
              ],
            ],
          ),
        ),

        pw.SizedBox(height: 5),
        pw.Container(
          width: receiptWidth,
          height: 1.8,
          color: PdfColor.fromInt(AppTheme.black.toARGB32()),
        ),
        pw.SizedBox(height: 4),

        // Grand total
        pw.Container(
          width: receiptWidth,
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _t(
                _billLabels.grandTotal,
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text(
                'Rs.${billData.grandTotal.toStringAsFixed(2)}',
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 3),
        pw.Container(
          width: receiptWidth,
          child: pw.Text(
            '*${_numberToWords(billData.grandTotal)}*',
            style: pw.TextStyle(fontSize: 7, fontStyle: pw.FontStyle.italic),
            textAlign: pw.TextAlign.center,
          ),
        ),
        pw.SizedBox(height: 4),
        pw.Container(
          width: receiptWidth,
          height: 1.8,
          color: PdfColor.fromInt(AppTheme.black.toARGB32()),
        ),

        // Payment status
        if (billData.hasPaymentInfo) ...[
          pw.SizedBox(height: 6),
          pw.Container(
            width: receiptWidth,
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.8)),
            child: pw.Column(
              children: [
                if (billData.paidAmount != null)
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      _t(
                        _billLabels.paid,
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColor.fromInt(AppTheme.green800.toARGB32()),
                        ),
                      ),
                      pw.Text(
                        'Rs.${billData.paidAmount!.toStringAsFixed(2)}',
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColor.fromInt(AppTheme.green800.toARGB32()),
                        ),
                      ),
                    ],
                  ),
                if (billData.hasPendingAmount) ...[
                  pw.SizedBox(height: 3),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      _t(
                        _billLabels.balanceDue,
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColor.fromInt(AppTheme.red700.toARGB32()),
                        ),
                      ),
                      pw.Text(
                        'Rs.${billData.pendingAmount!.toStringAsFixed(2)}',
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColor.fromInt(AppTheme.red700.toARGB32()),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],

        if (billData.hasTotalDue) ...[
          pw.SizedBox(height: 4),
          pw.Container(
            width: receiptWidth,
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromInt(AppTheme.orange50.toARGB32()),
              border: pw.Border.all(
                color: PdfColor.fromInt(AppTheme.orange300.toARGB32()),
                width: 0.5,
              ),
            ),
            child: pw.Column(
              children: [
                if (billData.previousDueAmount > 0) ...[
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      _t(
                        _billLabels.previousDue,
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                      pw.Text(
                        'Rs.${billData.previousDueAmount.toStringAsFixed(2)}',
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 3),
                ],
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    _t(
                      _billLabels.totalDueTillDate,
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      'Rs.${billData.totalDueAmount!.toStringAsFixed(2)}',
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromInt(AppTheme.orange800.toARGB32()),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],

        pw.SizedBox(height: 6),
        _buildDashedDivider(),
        pw.SizedBox(height: 6),

        // QR (left) + bank (right). Scales up on wide paper (A4 print).
        if (_hasBillPaymentQr(billData, shopDetails) ||
            (shopDetails.bankName != null &&
                shopDetails.bankName!.isNotEmpty) ||
            (shopDetails.accountNumber != null &&
                shopDetails.accountNumber!.isNotEmpty))
          () {
            final wide = receiptWidth.isFinite && receiptWidth > 280;
            final qrSize = wide ? 84.0 : 56.0;
            final qrBox = wide ? 100.0 : 68.0;
            final titleSize = wide ? 10.0 : 7.0;
            final bodySize = wide ? 9.0 : 6.0;
            final captionSize = wide ? 8.0 : 5.5;
            return pw.Container(
              width: receiptWidth,
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  if (_hasBillPaymentQr(billData, shopDetails))
                    pw.Container(
                      width: qrBox,
                      margin: pw.EdgeInsets.only(right: wide ? 16 : 6),
                      child: _buildBillPaymentQr(
                        billData: billData,
                        shopDetails: shopDetails,
                        size: qrSize,
                        accentColor: PdfColors.black,
                        bordered: true,
                        captionSize: captionSize,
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
                          _t(
                            _billLabels.bankDetails,
                            style: pw.TextStyle(
                              fontSize: titleSize,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                          pw.SizedBox(height: wide ? 4 : 2),
                          if (shopDetails.bankName != null &&
                              shopDetails.bankName!.isNotEmpty)
                            _t(
                              shopDetails.bankName!,
                              style: pw.TextStyle(fontSize: bodySize),
                              maxLines: 2,
                            ),
                          if (shopDetails.accountHolderName != null &&
                              shopDetails.accountHolderName!.isNotEmpty)
                            pw.Row(
                              children: [
                                _t(
                                  _billLabels.acPrefix,
                                  style: pw.TextStyle(fontSize: bodySize),
                                ),
                                pw.Expanded(
                                  child: _t(
                                    shopDetails.accountHolderName!,
                                    style: pw.TextStyle(fontSize: bodySize),
                                    maxLines: 1,
                                  ),
                                ),
                              ],
                            ),
                          if (shopDetails.accountNumber != null &&
                              shopDetails.accountNumber!.isNotEmpty)
                            _t(
                              '${_billLabels.noPrefix}${shopDetails.accountNumber}',
                              style: pw.TextStyle(fontSize: bodySize),
                              maxLines: 1,
                            ),
                          if (shopDetails.ifscCode != null &&
                              shopDetails.ifscCode!.isNotEmpty)
                            _t(
                              '${_billLabels.ifscPrefix}${shopDetails.ifscCode}',
                              style: pw.TextStyle(fontSize: bodySize),
                              maxLines: 1,
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            );
          }(),

        // Terms — heading on its own line; each numbered point on a new line
        if (shopDetails.termsAndConditions != null &&
            shopDetails.termsAndConditions!.isNotEmpty) ...[
          pw.SizedBox(height: 6),
          pw.Container(
            width: receiptWidth,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _t(
                  _billLabels.termsAndConditions,
                  style: pw.TextStyle(
                    fontSize: 7,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 2),
                _t(
                  _formatTermsAndConditions(shopDetails.termsAndConditions!),
                  style: const pw.TextStyle(fontSize: 7),
                ),
              ],
            ),
          ),
        ],

        pw.SizedBox(height: 10),
        pw.Center(
          child: pw.Column(
            children: [
              _t(
                _billLabels.thankYou,
                style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 2),
              _t(
                _billLabels.pleaseVisitAgain,
                style: const pw.TextStyle(fontSize: 7),
              ),
            ],
          ),
        ),
        ReportBrandingFooter.build(),
        pw.SizedBox(height: 4),
      ],
    );
  }

  bool _shouldShowCustomerBlock(
    PrintBillData billData,
    bool showCustomer,
    bool generateViaContact,
  ) {
    final hasName =
        billData.customerName != null && billData.customerName!.isNotEmpty;
    final hasPhone =
        billData.customerPhone != null && billData.customerPhone!.isNotEmpty;
    if (generateViaContact) return hasPhone || (showCustomer && hasName);
    return showCustomer && (hasName || hasPhone);
  }

  List<pw.Widget> _buildPosCustomerRows(
    PrintBillData billData,
    bool showCustomer,
    bool generateViaContact,
  ) {
    final rows = <pw.Widget>[];
    void addRow(String label, String value) {
      if (rows.isNotEmpty) rows.add(pw.SizedBox(height: 2));
      rows.add(
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            _t(label, style: const pw.TextStyle(fontSize: 8)),
            pw.Expanded(
              child: _t(
                value,
                style: const pw.TextStyle(fontSize: 8),
                textAlign: pw.TextAlign.right,
              ),
            ),
          ],
        ),
      );
    }

    final hasName =
        billData.customerName != null && billData.customerName!.isNotEmpty;
    final hasPhone =
        billData.customerPhone != null && billData.customerPhone!.isNotEmpty;

    if (generateViaContact) {
      if (hasPhone) addRow(_billLabels.mobileColon, billData.customerPhone!);
      if (showCustomer && hasName) {
        addRow(_billLabels.customerColon, billData.customerName!);
      }
    } else if (showCustomer) {
      if (hasName) addRow(_billLabels.customerColon, billData.customerName!);
      if (hasPhone) addRow(_billLabels.mobileColon, billData.customerPhone!);
    }
    return rows;
  }

  // Build dashed divider for POS receipt (full width)
  pw.Widget _buildDashedDivider() {
    return pw.Container(
      width: double.infinity,
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: List.generate(
          50,
          (index) => pw.Expanded(
            child: pw.Container(
              height: 0.5,
              margin: const pw.EdgeInsets.symmetric(horizontal: 0.5),
              color: PdfColor.fromInt(AppTheme.grey700.toARGB32()),
            ),
          ),
        ),
      ),
    );
  }

  // Build total row for POS receipt
  pw.Widget _buildPOSTotalRow(
    String label,
    double amount, {
    bool bold = false,
  }) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        _t(
          label,
          style: pw.TextStyle(
            fontSize: 8,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
        pw.Text(
          'Rs.${amount.abs().toStringAsFixed(2)}${amount < 0 ? ' -' : ''}',
          style: pw.TextStyle(
            fontSize: 8,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      ],
    );
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year;
    final hour = date.hour > 12
        ? date.hour - 12
        : (date.hour == 0 ? 12 : date.hour);
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';
    return '$day/$month/$year $hour:$minute $period';
  }

  /// Puts each numbered term on its own line (e.g. "1. … 2. …" → multiline).
  String _formatTermsAndConditions(String raw) {
    var text = raw.trim().replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    // Break before "2.", "3.", … when stored as one paragraph.
    text = text.replaceAllMapped(
      RegExp(r'\s+(\d+)\.\s*'),
      (m) => '\n${m[1]}. ',
    );
    return text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .join('\n');
  }

  // PDF bytes without writing a file. Used by the web preview.
  Future<Uint8List> buildPdfBytes({
    required PrintBillData billData,
    required Shop shopDetails,
  }) async {
    final pdf = await buildPdfDocument(
      billData: billData,
      shopDetails: shopDetails,
    );
    final bytes = await pdf.save();
    if (bytes.isEmpty) {
      throw Exception('PDF generation failed: empty bytes');
    }
    return bytes;
  }

  // Save PDF to file and return the file path
  Future<File> savePdfToFile({
    required PrintBillData billData,
    required Shop shopDetails,
  }) async {
    final billId = billData.billNumber;

    // Prevent concurrent PDF generation for the same bill
    if (_generatingBills.contains(billId)) {
      debugPrint(
        '[PdfBillService] PDF generation already in progress for bill: $billId',
      );
      throw Exception('PDF generation already in progress for this bill');
    }

    _generatingBills.add(billId);

    try {
      debugPrint('[PdfBillService] savePdfToFile started for bill: $billId');

      final format = await resolvePdfFormat(billData);
      debugPrint('[PdfBillService] Document format: $format');

      debugPrint('[PdfBillService] Generating PDF document...');
      final pdf = await buildPdfDocument(
        billData: billData,
        shopDetails: shopDetails,
      );
      debugPrint('[PdfBillService] PDF document generated successfully');

      debugPrint('[PdfBillService] Saving PDF bytes...');
      final bytes = await pdf.save();
      debugPrint('[PdfBillService] PDF bytes saved: ${bytes.length} bytes');

      if (bytes.isEmpty) {
        throw Exception('PDF generation failed: empty bytes');
      }

      debugPrint('[PdfBillService] Getting application documents directory...');
      final dir = await getApplicationDocumentsDirectory();
      debugPrint('[PdfBillService] Directory: ${dir.path}');

      // Create a unique filename to avoid conflicts
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final prefix = billData.isQuotation ? 'quotation' : 'bill';
      final fileName =
          '${prefix}_${billData.billNumber.replaceAll('/', '_')}_$timestamp.pdf';
      final file = File('${dir.path}/$fileName');

      debugPrint('[PdfBillService] Writing file to: ${file.path}');
      await file.writeAsBytes(bytes, flush: true);

      // Verify file was written successfully
      if (!file.existsSync()) {
        throw Exception('Failed to write PDF file to storage');
      }

      final actualSize = file.lengthSync();
      if (actualSize == 0) {
        throw Exception('PDF file was written but is empty');
      }

      if (actualSize != bytes.length) {
        debugPrint(
          '[PdfBillService] WARNING: File size mismatch. Expected: ${bytes.length}, Actual: $actualSize',
        );
      }

      debugPrint(
        '[PdfBillService] File written successfully: $actualSize bytes',
      );

      return file;
    } catch (e, stack) {
      debugPrint('[PdfBillService] ERROR in savePdfToFile: $e');
      debugPrint('[PdfBillService] Stack trace: $stack');
      rethrow;
    } finally {
      _generatingBills.remove(billId);
    }
  }

  // Share the bill as PDF via the system share sheet
  Future<void> shareBillAsPdf({
    required PrintBillData billData,
    required Shop shopDetails,
  }) async {
    try {
      debugPrint(
        '[PdfBillService] Starting shareBillAsPdf for bill: ${billData.billNumber}',
      );

      final format = await resolvePdfFormat(billData);
      debugPrint('[PdfBillService] Document format: $format');

      final pdf = await buildPdfDocument(
        billData: billData,
        shopDetails: shopDetails,
      );
      debugPrint('[PdfBillService] PDF generated successfully');

      final bytes = await pdf.save();
      debugPrint('[PdfBillService] PDF bytes saved, size: ${bytes.length}');

      // Write to a temp file first - XFile.fromData is unreliable on some devices
      final dir = await getTemporaryDirectory();
      final prefix = billData.isQuotation ? 'quotation' : 'bill';
      final fileName =
          '${prefix}_${billData.billNumber.replaceAll('/', '_')}_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final file = File('${dir.path}/$fileName');
      await file.writeAsBytes(bytes);
      debugPrint('[PdfBillService] PDF written to temp file: ${file.path}');

      debugPrint('[PdfBillService] Calling Share.shareXFiles...');
      final result = await Share.shareXFiles(
        [XFile(file.path)],
        text:
            '${billData.isQuotation ? 'Quotation' : 'Bill'} ${billData.billNumber} - ${shopDetails.shopName}',
        subject:
            '${billData.isQuotation ? 'Quotation' : 'Bill'} from ${shopDetails.shopName}',
      );
      debugPrint('[PdfBillService] Share result: ${result.status}');
    } catch (e, stackTrace) {
      debugPrint('[PdfBillService] ERROR in shareBillAsPdf: $e');
      debugPrint('[PdfBillService] Stack trace: $stackTrace');
      rethrow;
    }
  }

  // Preview and print PDF using system print dialog
  Future<void> previewAndPrintPdf({
    required PrintBillData billData,
    required Shop shopDetails,
  }) async {
    final pdf = await buildPdfDocument(
      billData: billData,
      shopDetails: shopDetails,
    );

    final docLabel = billData.isQuotation ? 'Quotation' : 'Bill';
    await Printing.layoutPdf(
      onLayout: (format) => pdf.save(),
      name: '${docLabel}_${billData.billNumber}',
    );
  }

  // Show PDF preview in a dialog
  Future<void> showPdfPreview({
    required PrintBillData billData,
    required Shop shopDetails,
  }) async {
    final pdf = await buildPdfDocument(
      billData: billData,
      shopDetails: shopDetails,
    );

    final prefix = billData.isQuotation ? 'quotation' : 'bill';
    await Printing.sharePdf(
      bytes: await pdf.save(),
      filename: '${prefix}_${billData.billNumber.replaceAll('/', '_')}.pdf',
    );
  }

  double _billQrAmount(PrintBillData billData) {
    return billQrAmountToPay(
      qrAmountOverride: billData.qrAmountOverride,
      pendingAmount: billData.pendingAmount,
      paidAmount: billData.paidAmount,
      grandTotal: billData.grandTotal,
      returnedAmount: billData.totalReturnedAmount,
    );
  }

  /// True when we can render either a UPI amount QR or the uploaded shop QR.
  bool _hasBillPaymentQr(PrintBillData billData, Shop shopDetails) {
    if (!billData.isQuotation &&
        !billData.isReturnBill &&
        _billQrAmount(billData) <= 0) {
      return false;
    }
    final qrOverride = billData.qrAmountOverride;
    if (qrOverride != null && qrOverride <= 0) return false;
    return _upiAmountQrPayload(billData, shopDetails) != null ||
        (shopDetails.qrCodeBase64 != null &&
            shopDetails.qrCodeBase64!.isNotEmpty);
  }

  /// Builds the same amount-locked UPI URI used by Scan QR, when possible.
  String? _upiAmountQrPayload(PrintBillData billData, Shop shopDetails) {
    if (billData.isQuotation || billData.isReturnBill) return null;

    final upiId = shopDetails.upiId?.trim() ?? '';
    if (!looksLikeUpiId(upiId)) return null;

    final amount = _billQrAmount(billData);
    if (amount <= 0) return null;

    return buildUpiPaymentUri(
      upiId: upiId,
      payeeName: upiPayeeName(
        accountHolderName: shopDetails.accountHolderName,
        shopName: shopDetails.shopName,
      ),
      amount: amount,
      note: 'Bill ${billData.billNumber}',
      transactionRef:
          'BILL${billData.billNumber.replaceAll(RegExp(r'[^A-Za-z0-9]'), '')}',
    );
  }

  /// Prefer dynamic UPI QR with bill total (`am=`); fall back to uploaded shop QR.
  pw.Widget _buildBillPaymentQr({
    required PrintBillData billData,
    required Shop shopDetails,
    required double size,
    required PdfColor accentColor,
    bool bordered = false,
    double captionSize = 7,
  }) {
    final upiPayload = _upiAmountQrPayload(billData, shopDetails);
    final amount = _billQrAmount(billData);

    final pw.Widget? qrChild;
    if (upiPayload != null) {
      qrChild = pw.BarcodeWidget(
        barcode: Barcode.qrCode(),
        data: upiPayload,
        width: size - (bordered ? 4 : 0),
        height: size - (bordered ? 4 : 0),
        drawText: false,
      );
    } else {
      final bytes = _decodeShopImageBase64(shopDetails.qrCodeBase64);
      qrChild = bytes == null
          ? null
          : pw.Image(pw.MemoryImage(bytes), fit: pw.BoxFit.contain);
    }

    if (qrChild == null) {
      return pw.SizedBox();
    }

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Container(
          width: size,
          height: size,
          padding: bordered ? const pw.EdgeInsets.all(2) : pw.EdgeInsets.zero,
          decoration: bordered
              ? pw.BoxDecoration(
                  border: pw.Border.all(color: accentColor, width: 0.8),
                  borderRadius: pw.BorderRadius.circular(3),
                )
              : null,
          child: qrChild,
        ),
        pw.SizedBox(height: 1),
        _t(
          _billLabels.scanToPay,
          style: pw.TextStyle(fontSize: captionSize, color: accentColor),
          textAlign: pw.TextAlign.center,
          maxLines: 1,
        ),
        if (upiPayload != null)
          pw.Text(
            'Rs.${amount.toStringAsFixed(2)}',
            style: pw.TextStyle(
              fontSize: captionSize,
              fontWeight: pw.FontWeight.bold,
              color: accentColor,
            ),
            textAlign: pw.TextAlign.center,
            maxLines: 1,
          ),
      ],
    );
  }

  /// Decodes shop QR/logo base64, stripping optional `data:image/...;base64,` prefix.
  Uint8List? _decodeShopImageBase64(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      var value = raw.trim();
      final comma = value.indexOf(',');
      if (value.startsWith('data:') && comma != -1) {
        value = value.substring(comma + 1);
      }
      return base64Decode(value);
    } catch (e) {
      debugPrint('[PdfBillService] Failed to decode shop QR image: $e');
      return null;
    }
  }
}

// Helper class for column configuration (widths come from BillPrintColumnWidths)
class _ColumnConfig {
  final String header;
  final pw.TextAlign align;

  const _ColumnConfig(this.header, this.align);
}
