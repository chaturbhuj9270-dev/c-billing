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
import '../receipt_font.dart';
import '../receipt_item_details.dart';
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

  /// Set only while [_warmPosIndic] collects the receipt's Marathi/Hindi text.
  Map<({double size, bool bold}), Set<String>>? _indicProbe;

  /// "₹", or "Rs." when the receipt font is missing.
  String _posCurrency = 'Rs.';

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
    final probe = _indicProbe;
    if (probe != null) {
      if (IndicPdfText.needsImage(text)) {
        final key = (
          size: style?.fontSize ?? 11.0,
          bold: style?.fontWeight == pw.FontWeight.bold,
        );
        probe.putIfAbsent(key, () => {}).add(text);
      }
      return pw.SizedBox();
    }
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

  /// Pre-renders the Marathi/Hindi text of a receipt. The receipt is laid out
  /// once only to note which texts it draws and at which size, so nothing can
  /// be missed and nothing unused is rendered.
  Future<IndicPdfTextCache> _warmPosIndic(pw.Widget Function() content) async {
    final wanted = <({double size, bool bold}), Set<String>>{};
    _indicProbe = wanted;
    try {
      content();
    } finally {
      _indicProbe = null;
    }
    final cache = IndicPdfTextCache(forThermal: true);
    for (final MapEntry(:key, value: texts) in wanted.entries) {
      await cache.warm(
        texts,
        maxWidth: 1000, // already wrapped to the paper width
        fontSize: key.size,
        fontWeight: key.bold ? FontWeight.w700 : FontWeight.w400,
      );
    }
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
    final wide = resolvedFormat.width >= PdfPageFormat.a4.width * 0.9;
    final margin = pw.EdgeInsets.symmetric(
      horizontal: wide ? 36 : 8,
      vertical: wide ? 28 : 10,
    );
    final contentWidth = resolvedFormat.width - margin.horizontal;
    final labels = PrintBillLabels.current();
    final theme = await ReceiptFont.theme();
    // Helvetica has no ₹ sign.
    final currency = theme == null ? 'Rs.' : '₹';
    pw.Widget content() {
      _labels = labels;
      _posCurrency = currency;
      return _buildBillContent(
        billData,
        shopDetails,
        showCustomer,
        generateViaContact,
        contentWidth: contentWidth,
      );
    }

    final indic = await _warmPosIndic(content);
    pdf.addPage(
      pw.Page(
        pageTheme: pw.PageTheme(
          pageFormat: resolvedFormat,
          margin: margin,
          theme: theme,
        ),
        build: (context) {
          _indic = indic;
          return pw.SizedBox(width: contentWidth, child: content());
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
                              amountInWords(billData.grandTotal),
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
                                receiptTermsLines(
                                  shopDetails.termsAndConditions!,
                                ).join('\n'),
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
                              if (billData.showPendingAmount)
                                _buildSummaryRow(
                                  _billLabels.balanceDueTitle,
                                  billData.pendingAmount ?? 0,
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

  // ── POS receipt type sizes (pt on an 80 mm roll) ──
  static const double _posBody = 8.6;
  static const double _posSmall = 7.4;
  static const double _posTotal = 11.5;

  pw.TextStyle _posStyle({double size = _posBody, bool bold = false}) =>
      pw.TextStyle(
        fontSize: size,
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      );

  /// Receipt paragraph. Long Marathi/Hindi text wraps at full size.
  pw.Widget _posText(
    String text,
    double width, {
    double size = _posBody,
    bool bold = false,
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    final style = _posStyle(size: size, bold: bold);
    if (!IndicPdfText.needsImage(text) || !width.isFinite) {
      return _t(text, style: style, textAlign: align);
    }
    final lines = IndicPdfText.wrap(
      text,
      maxWidth: width,
      fontSize: size,
      fontWeight: IndicPdfText.flutterWeight(style.fontWeight),
    );
    return pw.Column(
      crossAxisAlignment: switch (align) {
        pw.TextAlign.center => pw.CrossAxisAlignment.center,
        pw.TextAlign.right => pw.CrossAxisAlignment.end,
        _ => pw.CrossAxisAlignment.start,
      },
      children: [
        for (final line in lines) _t(line, style: style, textAlign: align),
      ],
    );
  }

  /// "Label ........ 60.00"
  pw.Widget _posRow(
    String left,
    String right, {
    double size = _posBody,
    bool bold = false,
  }) {
    final style = _posStyle(size: size, bold: bold);
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 1.2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Flexible(child: _t(left, style: style)),
          pw.SizedBox(width: 6),
          _t(right, style: style),
        ],
      ),
    );
  }

  /// Item table row; the numeric columns share fixed right edges.
  pw.Widget _posItemRow(
    pw.Widget name,
    String qty,
    String rate,
    String amount, {
    bool bold = false,
  }) {
    final style = _posStyle(bold: bold);
    // Aligned boxes: a Marathi/Hindi image does not fill its column by itself.
    pw.Widget cell(String text, double width) => pw.Container(
      width: width,
      alignment: pw.Alignment.topRight,
      child: _t(text, style: style, textAlign: pw.TextAlign.right),
    );
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: pw.Container(alignment: pw.Alignment.topLeft, child: name),
        ),
        cell(qty, _posQtyWidth),
        cell(rate, _posRateWidth),
        cell(amount, _posAmountWidth),
      ],
    );
  }

  static const double _posQtyWidth = 32;
  static const double _posRateWidth = 43;
  static const double _posAmountWidth = 45;

  pw.Widget _buildBillContent(
    PrintBillData billData,
    Shop shopDetails,
    bool showCustomer,
    bool generateViaContact, {
    required double contentWidth,
  }) {
    final width = contentWidth;
    final labels = _billLabels;
    final logo = _decodeShopImageBase64(shopDetails.shopLogoBase64);
    final owner = shopDetails.ownerName?.trim() ?? '';
    final gstin = shopDetails.gstNumber?.trim() ?? '';
    final taxParts = receiptTaxParts(
      billData,
      taxableLabel: labels.receiptTaxable,
      taxLabel: labels.tax,
    );

    pw.Widget centered(
      String text, {
      double size = _posBody,
      bool bold = false,
    }) => _posText(
      text,
      width,
      size: size,
      bold: bold,
      align: pw.TextAlign.center,
    );

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        // Shop
        if (logo != null)
          pw.Container(
            height: 36,
            margin: const pw.EdgeInsets.only(bottom: 3),
            child: pw.Image(pw.MemoryImage(logo), fit: pw.BoxFit.contain),
          ),
        // Long shop names shrink and wrap (never truncate).
        centered(
          shopDetails.shopName.isNotEmpty
              ? shopDetails.shopName.toUpperCase()
              : 'STORE',
          size: _posShopNameSize(shopDetails.shopName),
          bold: true,
        ),
        if (shopDetails.address.trim().isNotEmpty)
          centered(shopDetails.address.replaceAll('\n', ' ').trim()),
        if (owner.isNotEmpty || shopDetails.phone.isNotEmpty)
          centered(
            [
              if (owner.isNotEmpty) '${labels.propPrefix}$owner',
              if (shopDetails.phone.isNotEmpty)
                '${labels.phPrefix}${shopDetails.phone}',
            ].join(' · '),
          ),
        if (gstin.isNotEmpty || shopDetails.hasDrugLicence)
          centered(
            [
              if (gstin.isNotEmpty) '${labels.gstinColon}$gstin',
              if (shopDetails.hasDrugLicence)
                '${labels.receiptDlNo}${shopDetails.drugLicenceNo!.trim()}',
            ].join(' · '),
            size: _posSmall,
          ),

        // Document title
        pw.Container(
          margin: const pw.EdgeInsets.only(top: 4, bottom: 5),
          padding: const pw.EdgeInsets.symmetric(vertical: 2),
          color: PdfColors.black,
          child: pw.Text(
            billData.receiptTitle,
            textAlign: pw.TextAlign.center,
            style: _posStyle(
              size: 9,
              bold: true,
            ).copyWith(color: PdfColors.white),
          ),
        ),

        // Number, date and customer
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            _t(
              billData.numberLabelText == null && !billData.isQuotation
                  ? labels.receiptBill
                  : '${billData.numberLabel}:',
              style: _posStyle(),
            ),
            pw.SizedBox(width: 2.5),
            pw.Expanded(
              child: pw.Padding(
                padding: const pw.EdgeInsets.only(right: 6),
                child: _t(billData.billNumber, style: _posStyle(bold: true)),
              ),
            ),
            pw.Text(_formatDate(billData.dateTime), style: _posStyle()),
          ],
        ),
        if (billData.employeeToken != null)
          _posRow(labels.tokenColon, '${billData.employeeToken}'),
        if (billData.quotationTitle?.trim().isNotEmpty ?? false)
          _posText(
            '${labels.titleColon} ${billData.quotationTitle!.trim()}',
            width,
          ),
        if (billData.eventOrderDate != null)
          _posRow(labels.eventDateColon, _formatDate(billData.eventOrderDate!)),
        ..._buildPosCustomerRow(
          billData,
          showCustomer,
          generateViaContact,
          width,
        ),

        // Items
        _buildDashedDivider(),
        _posItemRow(
          _t(labels.receiptItem, style: _posStyle(bold: true)),
          labels.receiptQty,
          labels.receiptRate,
          labels.amount,
          bold: true,
        ),
        _buildDashedDivider(),
        for (final (index, item) in billData.items.indexed) ...[
          if (index > 0) pw.SizedBox(height: 3),
          _posItemRow(
            _posText(
              item.name,
              width - _posQtyWidth - _posRateWidth - _posAmountWidth,
              bold: true,
            ),
            item.printedQuantityText,
            item.displayRate.toStringAsFixed(2),
            item.amount.toStringAsFixed(2),
          ),
          for (final line in [
            receiptItemDetails(
              item,
              billData,
              isPharmacy: shopDetails.isPharmacy,
              hsnLabel: labels.hsn,
              batchLabel: labels.batch,
              expLabel: labels.exp,
              mrpLabel: labels.mrp,
            ),
            ..._customFieldDetailLines(item),
          ])
            if (line.isNotEmpty) _posText(line, width, size: _posSmall),
          if (item.hasReturns)
            _posText(
              '${labels.returned}: ${formatReceiptQty(item.returnedQuantity)}'
              ' (-${item.returnedAmount.toStringAsFixed(2)})',
              width,
              size: _posSmall,
              bold: true,
            ),
        ],
        // Extra charge lines sit directly below the products.
        for (final charge in billData.extraCharges)
          if (charge.amount > 0)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 3),
              child: _posItemRow(
                _posText(
                  charge.label,
                  width - _posQtyWidth - _posRateWidth - _posAmountWidth,
                  bold: true,
                ),
                '',
                '',
                charge.amount.toStringAsFixed(2),
              ),
            ),

        // Totals: Subtotal - Discount + tax on top + Round off = TOTAL
        _buildDashedDivider(),
        _posRow(
          '${labels.receiptItems}: ${billData.items.length} · '
              '${labels.receiptQty}: '
              '${formatReceiptQty(billData.printedTotalQuantity)}',
          '${labels.subtotal} ${billData.subtotal.toStringAsFixed(2)}',
        ),
        if (billData.hasAnyReturns)
          _posRow(
            labels.returned,
            '-${billData.totalReturnedAmount.toStringAsFixed(2)}',
          ),
        if (billData.hasDiscount)
          _buildPOSTotalRow(
            '${labels.discount}${(billData.discountPercent ?? 0) > 0 ? ' (${formatReceiptPercent(billData.discountPercent!)}%)' : ''}',
            billData.discountAmount!,
          ),
        if (billData.hasGst && !billData.isTaxInclusive)
          _buildPOSTotalRow(labels.totalTax, billData.totalTaxAmount),
        if (billData.hasRoundOff)
          _buildPOSTotalRow(labels.roundOff, billData.roundOff),
        pw.Container(
          margin: const pw.EdgeInsets.only(top: 4, bottom: 3),
          padding: const pw.EdgeInsets.symmetric(vertical: 3),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              top: pw.BorderSide(width: 1.1),
              bottom: pw.BorderSide(width: 1.1),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _t(
                labels.receiptTotal,
                style: _posStyle(size: _posTotal, bold: true),
              ),
              pw.Text(
                '$_posCurrency${billData.grandTotal.toStringAsFixed(2)}',
                style: _posStyle(size: _posTotal, bold: true),
              ),
            ],
          ),
        ),
        pw.Text(
          receiptAmountInWords(billData.grandTotal),
          style: _posStyle(size: _posSmall),
          textAlign: pw.TextAlign.right,
        ),

        // Payment
        if (billData.hasPaymentInfo) ...[
          pw.SizedBox(height: 2),
          _posRow(
            labels.receiptPaid,
            (billData.paidAmount ?? 0).toStringAsFixed(2),
          ),
          if (billData.showPendingAmount)
            _posRow(
              labels.receiptBalanceDue,
              (billData.pendingAmount ?? 0).toStringAsFixed(2),
              bold: true,
            ),
        ],
        if (billData.hasTotalDue) ...[
          if (billData.previousDueAmount > 0)
            _posRow(
              labels.receiptPreviousDue,
              billData.previousDueAmount.toStringAsFixed(2),
            ),
          _posRow(
            labels.receiptTotalDue,
            billData.totalDueAmount!.toStringAsFixed(2),
          ),
        ],

        // Tax
        if (taxParts.isNotEmpty) ...[
          _buildDashedDivider(),
          pw.Wrap(
            alignment: pw.WrapAlignment.spaceBetween,
            spacing: 6,
            children: [
              for (final part in taxParts)
                _t(part, style: _posStyle(size: _posSmall)),
            ],
          ),
          if (billData.isTaxInclusive)
            _t(
              labels.receiptPricesIncludeGst,
              style: _posStyle(size: _posSmall),
            ),
        ],

        ..._buildPosPaymentBlock(billData, shopDetails, width),

        // Terms: each numbered point on its own line
        if (shopDetails.termsAndConditions?.trim().isNotEmpty ?? false) ...[
          _buildDashedDivider(),
          for (final line in receiptTermsLines(shopDetails.termsAndConditions!))
            _posText(line, width, size: _posSmall),
          pw.SizedBox(height: 5),
        ] else
          _buildDashedDivider(),

        centered(labels.thankYou, size: 9, bold: true),
        centered(labels.receiptVisitAgain),
        centered(ReportBrandingFooter.receiptLine, size: _posSmall),
        pw.SizedBox(height: 4),
      ],
    );
  }

  /// The receipt's condensed letters are narrow, so the name can be larger
  /// than the shared size and still fit 80 mm paper.
  double _posShopNameSize(String name) => posShopNameFontSize(name) * 1.4;

  /// Customer name on the left, phone on the right.
  List<pw.Widget> _buildPosCustomerRow(
    PrintBillData billData,
    bool showCustomer,
    bool generateViaContact,
    double width,
  ) {
    final name = showCustomer ? billData.customerName?.trim() ?? '' : '';
    final phone = showCustomer || generateViaContact
        ? billData.customerPhone?.trim() ?? ''
        : '';
    if (name.isEmpty && phone.isEmpty) return const [];
    if (name.isEmpty) return [_posText(phone, width)];
    return [
      pw.SizedBox(height: 1.2),
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: _posText(name, phone.isEmpty ? width : width - 62),
          ),
          if (phone.isNotEmpty) ...[
            pw.SizedBox(width: 6),
            pw.Text(phone, style: _posStyle()),
          ],
        ],
      ),
    ];
  }

  /// Payment QR (left) and bank account (right).
  List<pw.Widget> _buildPosPaymentBlock(
    PrintBillData billData,
    Shop shopDetails,
    double width,
  ) {
    final hasQr = _hasBillPaymentQr(billData, shopDetails);
    String clean(String? value) => value?.trim() ?? '';
    final bank = clean(shopDetails.bankName);
    final account = clean(shopDetails.accountNumber);
    final hasBank = bank.isNotEmpty || account.isNotEmpty;
    if (!hasQr && !hasBank) return const [];

    // Larger QR when the receipt is printed on wide paper (A4).
    final qrSize = width > 280 ? 96.0 : 72.0;
    final bankWidth = hasQr ? width - qrSize - 9 : width;
    return [
      _buildDashedDivider(),
      pw.Row(
        children: [
          if (hasQr) ...[
            pw.SizedBox(
              width: qrSize,
              child: _buildPosPaymentQr(billData, shopDetails, qrSize),
            ),
            pw.SizedBox(width: 9),
          ],
          if (hasBank)
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (bank.isNotEmpty)
                    _posText(bank, bankWidth, size: 7.8, bold: true),
                  for (final (label, value) in [
                    (
                      _billLabels.receiptAcPrefix,
                      clean(shopDetails.accountHolderName),
                    ),
                    (_billLabels.noPrefix, account),
                    (_billLabels.ifscPrefix, clean(shopDetails.ifscCode)),
                  ])
                    if (value.isNotEmpty)
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(top: 1),
                        child: _posText('$label$value', bankWidth, size: 7.8),
                      ),
                ],
              ),
            ),
        ],
      ),
    ];
  }

  pw.Widget _buildPosPaymentQr(
    PrintBillData billData,
    Shop shopDetails,
    double size,
  ) {
    final upiPayload = _upiAmountQrPayload(billData, shopDetails);
    final shopQr = upiPayload == null
        ? _decodeShopImageBase64(shopDetails.qrCodeBase64)
        : null;
    if (upiPayload == null && shopQr == null) return pw.SizedBox();
    return pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Container(
          width: size,
          height: size,
          padding: const pw.EdgeInsets.all(3.5),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(width: 0.9),
            borderRadius: pw.BorderRadius.circular(4),
          ),
          child: upiPayload != null
              ? pw.BarcodeWidget(
                  barcode: Barcode.qrCode(),
                  data: upiPayload,
                  drawText: false,
                )
              : pw.Image(pw.MemoryImage(shopQr!), fit: pw.BoxFit.contain),
        ),
        pw.SizedBox(height: 2),
        // An uploaded shop QR carries no amount, so none is claimed.
        _posText(
          upiPayload == null
              ? _billLabels.receiptScanToPay
              : '${_billLabels.receiptScanToPay} '
                    '$_posCurrency${formatReceiptQrAmount(_billQrAmount(billData))}',
          size,
          bold: true,
          align: pw.TextAlign.center,
        ),
      ],
    );
  }

  /// Black dashed rule with its own spacing.
  pw.Widget _buildDashedDivider() => pw.Container(
    height: 9,
    child: pw.CustomPaint(
      size: const PdfPoint(double.infinity, 9),
      painter: (canvas, size) {
        // Whole dashes only, so both ends line up with the text.
        const gap = 2.0;
        final count = ((size.x + gap) / 5).round();
        final dash = (size.x + gap) / count - gap;
        canvas.setFillColor(PdfColors.black);
        for (var i = 0; i < count; i++) {
          canvas.drawRect(i * (dash + gap), size.y / 2 - 0.35, dash, 0.7);
        }
        canvas.fillPath();
      },
    ),
  );

  // Amounts below Subtotal; a negative round off keeps its sign in front.
  pw.Widget _buildPOSTotalRow(String label, double amount) =>
      _posRow(label, amount.toStringAsFixed(2));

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
