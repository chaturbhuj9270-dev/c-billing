import 'dart:convert';
import 'dart:io';

import 'package:barcode/barcode.dart';
import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../a4_invoice_pages.dart';
import '../gst_rate_summary.dart';
import '../indic_pdf_text.dart';
import '../models/print_bill_data.dart';
import '../print_bill_labels.dart';
import '../receipt_font.dart';
import '../receipt_item_details.dart';
import '../receipt_text_layout.dart';
import '../report_branding_footer.dart';
import 'customer_due_resolver.dart';
import 'print_bill_custom_fields_enricher.dart';
import '../shop_print_images.dart';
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

  static int _fileCounter = 0;

  /// Pre-rendered Devanagari (Marathi/Hindi from Gboard) for the current PDF.
  /// Re-assigned at the start of each page [build] (pdf saves lazily).
  IndicPdfTextCache? _indic;

  /// PDF chrome labels for the app language (English copy unchanged).
  /// Re-assigned in page [build] alongside [_indic].
  PrintBillLabels? _labels;

  /// Set only while [_warmIndic] collects the bill's Marathi/Hindi text.
  IndicPdfTextProbe? _indicProbe;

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
      probe.note(text, style);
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

  /// Pre-renders the Marathi/Hindi text of a bill. The bill is laid out once
  /// only to note which texts it draws and at which size, so nothing can be
  /// missed and nothing unused is rendered.
  Future<IndicPdfTextCache> _warmIndic(
    void Function() content, {
    bool forThermal = false,
  }) {
    final probe = IndicPdfTextProbe();
    _indicProbe = probe;
    try {
      content();
    } finally {
      _indicProbe = null;
    }
    // Receipt lines are already wrapped to the paper width.
    return probe.warm(
      forThermal: forThermal,
      maxWidth: forThermal ? 1000 : 420,
    );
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

  /// Page a POS receipt is drawn on for the chosen paper. Keeps roll height for
  /// long receipts even when printing on A4 width.
  static PdfPageFormat posPageFormat(PdfPageFormat format) => PdfPageFormat(
    format.width,
    format.height < PdfPageFormat.a4.height ? double.infinity : format.height,
    marginAll: 0,
  );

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
    shopDetails = await ShopPrintImages.prepare(shopDetails);

    // Check if customer details should be shown
    final prefs = await SharedPreferences.getInstance();
    final showCustomer = prefs.getBool('bill_show_customer_details') ?? true;
    final generateViaContact =
        prefs.getBool('bill_generate_via_contact') ?? false;

    final resolvedFormat = posPageFormat(pageFormat ?? PdfPageFormat.roll80);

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

    final indic = await _warmIndic(content, forThermal: true);
    _indic = indic;
    if (resolvedFormat.height.isFinite &&
        !A4InvoicePages.fits(
          content(),
          format: resolvedFormat,
          margin: margin,
          theme: theme,
        )) {
      // Longer than the chosen sheet: continue on the next ones.
      pdf.addPage(
        pw.MultiPage(
          pageTheme: pw.PageTheme(
            pageFormat: resolvedFormat,
            margin: margin,
            theme: theme,
          ),
          maxPages: 500,
          build: (context) {
            _indic = indic;
            return [content()];
          },
        ),
      );
      return pdf;
    }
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
    shopDetails = await ShopPrintImages.prepare(shopDetails);

    // Check if customer details should be shown
    final prefs = await SharedPreferences.getInstance();
    final showCustomer = prefs.getBool('bill_show_customer_details') ?? true;
    final generateViaContact =
        prefs.getBool('bill_generate_via_contact') ?? false;

    // See generateBillPdf: page build runs at save() — capture cache locally.
    final labels = PrintBillLabels.current();
    IndicPdfTextCache? indic;
    final theme = await ReceiptFont.theme();
    // Helvetica has no ₹ sign.
    final currency = theme == null ? 'Rs.' : '₹';
    List<pw.Widget> sections() {
      _indic = indic;
      _labels = labels;
      _posCurrency = currency;
      return _buildNormalBillSections(
        billData,
        shopDetails,
        showCustomer,
        generateViaContact,
      );
    }

    // Same letters as the receipt, in black.
    indic = await _warmIndic(sections, forThermal: true);
    await ReportBrandingFooter.ensureLogoLoaded();
    // Small bills naturally occupy half the page; long ones use more pages.
    A4InvoicePages.addFramed(
      pdf,
      sections: sections,
      frame: const pw.BorderSide(width: 1),
      margin: const pw.EdgeInsets.all(20),
      theme: theme,
    );
    return pdf;
  }

  // ── A4 invoice type sizes (pt) ──
  static const double _a4Body = 9.5;
  static const double _a4Small = 8.5;
  static const double _a4Pad = 12;
  static final double _a4Width = PdfPageFormat.a4.width - 40;

  /// Sections of the normal A4 bill. Light, so it costs little ink. Same
  /// content and order of totals as the POS receipt ([_buildBillContent]), plus
  /// the GST summary, signatures and customer GSTIN of a full-page invoice.
  List<pw.Widget> _buildNormalBillSections(
    PrintBillData billData,
    Shop shopDetails,
    bool showCustomer,
    bool generateViaContact,
  ) {
    final labels = _billLabels;
    final line = pw.BorderSide(
      color: PdfColor.fromInt(AppTheme.grey400.toARGB32()),
      width: 0.5,
    );
    const dark = pw.BorderSide(width: 0.8);
    final width = _a4Width - 2 * _a4Pad;

    pw.Widget section(
      pw.Widget child, {
      bool rule = true,
      double top = 8,
      double bottom = 8,
    }) => pw.Container(
      width: double.infinity,
      padding: pw.EdgeInsets.fromLTRB(_a4Pad, top, _a4Pad, bottom),
      decoration: rule ? pw.BoxDecoration(border: pw.Border(top: line)) : null,
      child: child,
    );

    final terms = receiptTermsLines(shopDetails.termsAndConditions ?? '');
    final thanks = labels.thankYou.replaceAll('*', '').trim();

    return [
      section(_buildA4Header(shopDetails, width), rule: false, top: 12),
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(vertical: 4),
        decoration: const pw.BoxDecoration(
          border: pw.Border(top: dark, bottom: dark),
        ),
        child: pw.Text(
          billData.receiptTitle,
          textAlign: pw.TextAlign.center,
          style: _posStyle(size: 12, bold: true).copyWith(letterSpacing: 2),
        ),
      ),
      section(
        _buildA4Parties(billData, showCustomer, generateViaContact, width),
        rule: false,
      ),
      _buildDynamicItemsTable(
        billData,
        line,
        dark,
        isPharmacy: shopDetails.isPharmacy,
      ),
      section(_buildA4Summary(billData, width, line, dark), rule: false),
      // One widget per line: long terms can continue on the next page.
      if (terms.isNotEmpty)
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            section(
              _posText(
                labels.termsAndConditions,
                width,
                size: _a4Small,
                bold: true,
              ),
              top: 6,
              bottom: 1,
            ),
            for (final (i, term) in terms.indexed)
              section(
                _posText(term, width, size: _a4Small),
                rule: false,
                top: 0.5,
                bottom: i == terms.length - 1 ? 6 : 0.5,
              ),
          ],
        ),
      section(_buildA4Footer(billData, shopDetails, width)),
      section(
        pw.Column(
          children: [
            _posText(
              '$thanks  ·  ${labels.receiptVisitAgain}',
              width,
              size: _a4Small,
              align: pw.TextAlign.center,
            ),
            if (billData.barcode case final code?) ...[
              pw.SizedBox(height: 5),
              _billBarcode(code, width: 140, height: 24),
            ],
          ],
        ),
        top: 5,
        bottom: 6,
      ),
    ];
  }

  /// Logo, name and contact on the left; GSTIN and drug licence on the right.
  pw.Widget _buildA4Header(Shop shopDetails, double width) {
    final labels = _billLabels;
    final logo = _decodeShopImageBase64(shopDetails.shopLogoBase64);
    final gstin = shopDetails.gstNumber?.trim() ?? '';
    final owner = shopDetails.ownerName?.trim() ?? '';
    final email = shopDetails.email?.trim() ?? '';
    final address = shopDetails.address.replaceAll('\n', ' ').trim();
    final name = shopDetails.shopName.trim();
    final hasRight = gstin.isNotEmpty || shopDetails.hasDrugLicence;
    const rightWidth = 140.0;
    final nameWidth =
        width - (logo == null ? 0 : 66) - (hasRight ? rightWidth + 12 : 0);
    final contact = [
      if (owner.isNotEmpty) '${labels.propPrefix}$owner',
      if (shopDetails.phone.trim().isNotEmpty)
        '${labels.phPrefix}${shopDetails.phone.trim()}',
      if (email.isNotEmpty) email,
    ].join('  ·  ');

    return pw.Row(
      children: [
        if (logo != null)
          pw.Container(
            width: 54,
            height: 54,
            margin: const pw.EdgeInsets.only(right: 12),
            child: pw.Image(pw.MemoryImage(logo), fit: pw.BoxFit.contain),
          ),
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _posText(
                name.isEmpty ? 'STORE' : name.toUpperCase(),
                nameWidth,
                size: name.length <= 30 ? 20 : (name.length <= 50 ? 17 : 14),
                bold: true,
              ),
              if (address.isNotEmpty) ...[
                pw.SizedBox(height: 2),
                _posText(address, nameWidth, size: _a4Body),
              ],
              if (contact.isNotEmpty) ...[
                pw.SizedBox(height: 1.5),
                _posText(contact, nameWidth, size: _a4Body),
              ],
            ],
          ),
        ),
        if (hasRight)
          pw.Container(
            width: rightWidth,
            margin: const pw.EdgeInsets.only(left: 12),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                if (gstin.isNotEmpty) ...[
                  _posText(labels.gstin, rightWidth, size: _a4Small),
                  pw.Text(gstin, style: _posStyle(size: 11, bold: true)),
                ],
                if (shopDetails.hasDrugLicence) ...[
                  pw.SizedBox(height: 3),
                  _posText(
                    '${labels.dlColon}${shopDetails.drugLicenceNo!.trim()}',
                    rightWidth,
                    size: _a4Small,
                    bold: true,
                    align: pw.TextAlign.right,
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  /// Customer on the left, number and dates of the bill on the right.
  pw.Widget _buildA4Parties(
    PrintBillData billData,
    bool showCustomer,
    bool generateViaContact,
    double width,
  ) {
    final labels = _billLabels;
    const metaWidth = 200.0;
    final left = width - metaWidth - 16;
    final name = showCustomer ? billData.customerName?.trim() ?? '' : '';
    final phone = showCustomer || generateViaContact
        ? billData.customerPhone?.trim() ?? ''
        : '';
    final gstin = showCustomer ? billData.customerGstin?.trim() ?? '' : '';
    final title = billData.quotationTitle?.trim() ?? '';

    pw.Widget meta(String label, String value, {bool bold = false}) =>
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 2),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.SizedBox(width: 72, child: _posText(label, 72, size: _a4Body)),
              pw.Expanded(
                child: _posText(
                  value,
                  metaWidth - 72,
                  size: _a4Body,
                  bold: bold,
                ),
              ),
            ],
          ),
        );

    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _posText(labels.billTo, left, size: _a4Small),
              pw.SizedBox(height: 1),
              _posText(
                name.isEmpty ? labels.cash : name,
                left,
                size: 12,
                bold: true,
              ),
              if (phone.isNotEmpty)
                _posText('${labels.mobilePrefix}$phone', left, size: _a4Body),
              if (gstin.isNotEmpty)
                _posText('${labels.gstinColon}$gstin', left, size: _a4Body),
            ],
          ),
        ),
        pw.SizedBox(width: 16),
        pw.SizedBox(
          width: metaWidth,
          child: pw.Column(
            children: [
              meta(billData.numberLabel, billData.billNumber, bold: true),
              meta(labels.date, _formatDateNormal(billData.dateTime)),
              meta(labels.time, _formatTime(billData.dateTime)),
              if (billData.employeeToken != null)
                meta(
                  labels.tokenColon.replaceAll(':', ''),
                  '${billData.employeeToken}',
                ),
              if (title.isNotEmpty)
                meta(labels.titleColon.replaceAll(':', ''), title),
              if (billData.eventOrderDate != null)
                meta(
                  labels.eventDate,
                  _formatDateNormal(billData.eventOrderDate!),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// Amount in words and GST on the left, totals on the right.
  /// Totals: Subtotal - Discount + tax on top + Round off = TOTAL.
  pw.Widget _buildA4Summary(
    PrintBillData billData,
    double width,
    pw.BorderSide line,
    pw.BorderSide dark,
  ) {
    final labels = _billLabels;
    const totalsWidth = 205.0;
    final left = width - totalsWidth - 18;

    pw.Widget row(String label, double amount, {bool bold = false}) =>
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 2),
          child: _posRow(
            label,
            amount.toStringAsFixed(2),
            size: bold ? 10.5 : _a4Body,
            bold: bold,
          ),
        );

    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _posText(
                '${labels.totalItems}: ${billData.items.length}   ·   '
                '${labels.totalQty}: '
                '${formatReceiptQty(billData.printedTotalQuantity)}',
                left,
                size: _a4Body,
              ),
              if (billData.hasAnyReturns)
                _posText(
                  '${labels.returned}: '
                  '${formatReceiptQty(billData.items.fold(0.0, (t, i) => t + i.printedReturnedQuantity))}'
                  ' (-${billData.totalReturnedAmount.toStringAsFixed(2)})',
                  left,
                  size: _a4Body,
                  bold: true,
                ),
              pw.SizedBox(height: 5),
              _posText(labels.amountInWords, left, size: _a4Small),
              pw.Text(
                receiptAmountInWords(billData.grandTotal),
                style: _posStyle(size: 10, bold: true),
              ),
              ..._buildA4GstSummary(billData, left, line, dark),
            ],
          ),
        ),
        pw.SizedBox(width: 18),
        pw.SizedBox(
          width: totalsWidth,
          child: pw.Column(
            children: [
              row(labels.subTotal, billData.subtotal),
              if (billData.hasDiscount)
                row(
                  '${labels.discount}${(billData.discountPercent ?? 0) > 0 ? ' (${formatReceiptPercent(billData.discountPercent!)}%)' : ''} (-)',
                  billData.discountAmount!,
                ),
              if (billData.hasGst && !billData.isTaxInclusive)
                row('${labels.totalTax} (+)', billData.totalTaxAmount),
              if (billData.hasRoundOff) row(labels.roundOff, billData.roundOff),
              pw.Container(
                margin: const pw.EdgeInsets.only(top: 2, bottom: 5),
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 5,
                ),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromInt(AppTheme.grey200.toARGB32()),
                  border: pw.Border(top: dark, bottom: dark),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    _t(
                      labels.receiptTotal,
                      style: _posStyle(size: 14, bold: true),
                    ),
                    pw.Text(
                      '$_posCurrency${billData.grandTotal.toStringAsFixed(2)}',
                      style: _posStyle(size: 14, bold: true),
                    ),
                  ],
                ),
              ),
              if (billData.hasPaymentInfo) ...[
                row(labels.receiptPaid, billData.paidAmount ?? 0),
                if (billData.showPendingAmount)
                  row(
                    labels.receiptBalanceDue,
                    billData.pendingAmount ?? 0,
                    bold: true,
                  ),
              ],
              if (billData.hasTotalDue) ...[
                if (billData.previousDueAmount > 0)
                  row(labels.receiptPreviousDue, billData.previousDueAmount),
                pw.Container(
                  padding: const pw.EdgeInsets.only(top: 2),
                  decoration: pw.BoxDecoration(border: pw.Border(top: line)),
                  child: row(
                    labels.receiptTotalDue,
                    billData.totalDueAmount!,
                    bold: true,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// Taxable value and tax of every GST rate on the bill.
  List<pw.Widget> _buildA4GstSummary(
    PrintBillData billData,
    double width,
    pw.BorderSide line,
    pw.BorderSide dark,
  ) {
    if (!billData.hasGst) return const [];
    final labels = _billLabels;
    final rows = gstRateSummary(billData);
    final igst = billData.igstAmount > 0;
    final cgst = billData.cgstAmount > 0 || billData.sgstAmount > 0;

    final columns = 3 + (cgst ? 2 : 0) + (igst ? 1 : 0);
    final cellWidth = width * 1.25 / (0.7 + 1.25 * (columns - 1)) - 8;

    pw.Widget cell(String text, {bool bold = false, bool first = false}) =>
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: _posText(
            text,
            cellWidth,
            size: _a4Small,
            bold: bold,
            align: first ? pw.TextAlign.left : pw.TextAlign.right,
          ),
        );
    String tax(double amount, double percent) => percent > 0
        ? '${amount.toStringAsFixed(2)} (${formatReceiptPercent(percent)}%)'
        : amount.toStringAsFixed(2);
    double sum(double Function(GstRateRow r) of) =>
        rows.fold(0, (t, r) => t + of(r));

    return [
      if (rows.isNotEmpty) ...[
        pw.SizedBox(height: 7),
        pw.Table(
          border: pw.TableBorder(
            top: dark,
            bottom: dark,
            horizontalInside: line,
          ),
          columnWidths: {
            0: const pw.FlexColumnWidth(0.7),
            for (var i = 1; i < columns; i++) i: const pw.FlexColumnWidth(1.25),
          },
          children: [
            pw.TableRow(
              children: [
                cell('GST', bold: true, first: true),
                cell(labels.receiptTaxable, bold: true),
                if (cgst) ...[
                  cell('CGST', bold: true),
                  cell('SGST', bold: true),
                ],
                if (igst) cell('IGST', bold: true),
                cell(labels.totalTax, bold: true),
              ],
            ),
            for (final r in rows)
              pw.TableRow(
                children: [
                  cell(switch (r.cgstPercent + r.sgstPercent + r.igstPercent) {
                    > 0 && final p => '${formatReceiptPercent(p)}%',
                    _ => '-',
                  }, first: true),
                  cell(r.taxable.toStringAsFixed(2)),
                  if (cgst) ...[
                    cell(tax(r.cgst, r.cgstPercent)),
                    cell(tax(r.sgst, r.sgstPercent)),
                  ],
                  if (igst) cell(tax(r.igst, r.igstPercent)),
                  cell((r.cgst + r.sgst + r.igst).toStringAsFixed(2)),
                ],
              ),
            if (rows.length > 1)
              pw.TableRow(
                children: [
                  cell('', first: true),
                  cell(sum((r) => r.taxable).toStringAsFixed(2), bold: true),
                  if (cgst) ...[
                    cell(billData.cgstAmount.toStringAsFixed(2), bold: true),
                    cell(billData.sgstAmount.toStringAsFixed(2), bold: true),
                  ],
                  if (igst)
                    cell(billData.igstAmount.toStringAsFixed(2), bold: true),
                  cell(
                    (billData.cgstAmount +
                            billData.sgstAmount +
                            billData.igstAmount)
                        .toStringAsFixed(2),
                    bold: true,
                  ),
                ],
              ),
          ],
        ),
      ],
      if (billData.otherTaxAmount > 0) ...[
        pw.SizedBox(height: 2),
        _posText(
          '${billData.otherTaxName.isNotEmpty ? billData.otherTaxName : labels.tax}: '
          '${tax(billData.otherTaxAmount, billData.otherTaxPercent)}',
          width,
          size: _a4Small,
        ),
      ],
      if (billData.isTaxInclusive) ...[
        pw.SizedBox(height: 2),
        _posText(labels.receiptPricesIncludeGst, width, size: _a4Small),
      ],
    ];
  }

  /// Payment QR and bank account, customer signature, shop signature.
  pw.Widget _buildA4Footer(
    PrintBillData billData,
    Shop shopDetails,
    double width,
  ) {
    final labels = _billLabels;
    const signWidth = 110.0;
    const shopWidth = 150.0;
    final payWidth = width - signWidth - shopWidth - 32;
    final payment = _posPaymentRow(billData, shopDetails, payWidth, 76);
    final signature = _decodeShopImageBase64(shopDetails.signatureBase64);
    final name = shopDetails.shopName.trim();

    pw.Widget signed(String label, double w) => pw.Container(
      width: w,
      margin: const pw.EdgeInsets.only(top: 2),
      padding: const pw.EdgeInsets.only(top: 3),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(width: 0.5)),
      ),
      child: pw.Center(
        child: _posText(label, w, size: _a4Small, align: pw.TextAlign.center),
      ),
    );

    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: [
        pw.SizedBox(width: payWidth, child: payment ?? pw.SizedBox()),
        pw.SizedBox(width: 16),
        signed(labels.customerSignature, signWidth),
        pw.SizedBox(width: 16),
        pw.SizedBox(
          width: shopWidth,
          child: pw.Column(
            children: [
              _posText(
                'For ${name.isEmpty ? 'STORE' : name.toUpperCase()}',
                shopWidth,
                size: _a4Small,
                bold: true,
                align: pw.TextAlign.center,
              ),
              pw.SizedBox(
                height: 34,
                child: signature == null
                    ? null
                    : pw.Image(
                        pw.MemoryImage(signature),
                        fit: pw.BoxFit.contain,
                      ),
              ),
              signed(labels.authorizedSignatory, shopWidth),
            ],
          ),
        ),
      ],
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

  // Table cell. [width] is the column width, so long Marathi/Hindi text wraps
  // at full size.
  pw.Widget _buildCompactCell(
    String text,
    double width, {
    pw.TextAlign align = pw.TextAlign.left,
    double size = _a4Body,
    bool bold = false,
  }) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
    child: _posText(text, width - 8, size: size, bold: bold, align: align),
  );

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

    final flexTotal = flexByIndex.values.fold<double>(0, (a, b) => a + b);
    final widthOf = {
      for (final (i, id) in visibleColumnIds.indexed)
        id: _a4Width * flexByIndex[i]! / flexTotal,
    };
    pw.Widget cell(
      String colId,
      String text, {
      double size = _a4Body,
      bool bold = false,
    }) => _buildCompactCell(
      text,
      widthOf[colId]!,
      align: allColumns[colId]!.align,
      size: size,
      bold: bold,
    );
    String money(double v) => v > 0 ? v.toStringAsFixed(2) : '-';
    String filled(String? v) => (v?.trim().isNotEmpty ?? false) ? v! : '-';

    // GST of each line, as it was charged on this bill.
    final lineTax = itemTaxMatchesBill(billData);
    String taxText(PrintBillItem item) {
      if (!item.hasItemGst || !(billData.hasGst || billData.isQuotation)) {
        return '-';
      }
      final percent = '${formatReceiptPercent(item.gstPercent)}%';
      if (!lineTax) return percent;
      final tax = printedItemTax(billData, item);
      return '${(tax.cgst + tax.sgst).toStringAsFixed(2)}\n($percent)';
    }

    final itemRows = <pw.TableRow>[
      for (final (index, item) in billData.items.indexed)
        pw.TableRow(
          children: [
            for (final colId in visibleColumnIds)
              switch (colId) {
                'sr_no' => cell(colId, '${index + 1}'),
                // Custom_* are real table columns on Normal A4 — no sub-lines.
                'product_name' => pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    cell(colId, filled(item.name), bold: true),
                    if (item.hasReturns)
                      cell(
                        colId,
                        '${_billLabels.returned}: '
                        '${formatReceiptQty(item.printedReturnedQuantity)}'
                        ' (-${item.returnedAmount.toStringAsFixed(2)})',
                        size: _a4Small,
                      ),
                  ],
                ),
                'hsn_code' => cell(colId, filled(item.hsnCode)),
                'company' => cell(colId, filled(item.companyName)),
                PharmacyPrintColumns.batchNo ||
                PharmacyPrintColumns.expiry ||
                PharmacyPrintColumns.mrp => cell(
                  colId,
                  PharmacyPrintColumns.cell(item, colId),
                ),
                'quantity' => cell(colId, item.displayQuantity),
                'unit' => cell(colId, item.displayUnitLabel),
                'rate' => cell(colId, money(item.displayRate)),
                'tax' => cell(colId, taxText(item)),
                'amount' => cell(colId, money(item.amount), bold: true),
                _ when BillReportCustomFields.isCustomColumnId(colId) => cell(
                  colId,
                  BillPrintCustomColumns.tableCellValue(
                    columnId: colId,
                    productCustomFields: item.customFields,
                    definitions:
                        ProductSettingsService.instance.activeCustomColumns,
                  ),
                ),
                // Discount per item is not stored.
                _ => cell(colId, '-'),
              },
          ],
        ),
      // Extra charges sit directly below the products.
      for (final charge in billData.extraCharges)
        if (charge.amount > 0)
          pw.TableRow(
            children: [
              for (final colId in visibleColumnIds)
                switch (colId) {
                  'product_name' => cell(colId, charge.label, bold: true),
                  'amount' => cell(colId, money(charge.amount), bold: true),
                  'rate' => cell(colId, money(charge.amount)),
                  'sr_no' => cell(colId, ''),
                  _ => cell(colId, '-'),
                },
            ],
          ),
    ];

    return pw.Table(
      border: pw.TableBorder(
        horizontalInside: thinBorder,
        verticalInside: thinBorder,
        top: borderSide,
        bottom: borderSide,
      ),
      columnWidths: columnWidths,
      children: [
        pw.TableRow(
          decoration: pw.BoxDecoration(
            color: PdfColor.fromInt(AppTheme.grey200.toARGB32()),
          ),
          children: [
            for (final colId in visibleColumnIds)
              cell(colId, allColumns[colId]!.header, bold: true),
          ],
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
              '${labels.returned}: ${formatReceiptQty(item.printedReturnedQuantity)}'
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
        if (billData.barcode case final code?) ...[
          pw.SizedBox(height: 6),
          pw.Center(child: _billBarcode(code, width: 150, height: 30)),
        ],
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
    // Larger QR when the receipt is printed on wide paper (A4).
    final qrSize = width > 280 ? 96.0 : 72.0;
    final row = _posPaymentRow(billData, shopDetails, width, qrSize);
    return row == null ? const [] : [_buildDashedDivider(), row];
  }

  /// Null without a payment QR and bank account. Shared with the A4 bill.
  pw.Widget? _posPaymentRow(
    PrintBillData billData,
    Shop shopDetails,
    double width,
    double qrSize,
  ) {
    final hasQr = _hasBillPaymentQr(billData, shopDetails);
    String clean(String? value) => value?.trim() ?? '';
    final bank = clean(shopDetails.bankName);
    final account = clean(shopDetails.accountNumber);
    final hasBank = bank.isNotEmpty || account.isNotEmpty;
    if (!hasQr && !hasBank) return null;

    final bankWidth = hasQr ? width - qrSize - 9 : width;
    return pw.Row(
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
    );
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
        // An uploaded shop QR and a paid bill's QR carry no amount.
        _posText(
          upiPayload == null || _billQrAmount(billData) <= 0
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

  /// Barcode that opens this bill when it is scanned in the app.
  pw.Widget _billBarcode(
    String code, {
    required double width,
    required double height,
  }) => pw.Column(
    mainAxisSize: pw.MainAxisSize.min,
    children: [
      pw.BarcodeWidget(
        barcode: Barcode.code128(),
        data: code,
        width: width,
        height: height,
        drawText: false,
      ),
      pw.SizedBox(height: 2),
      pw.Text(code, style: const pw.TextStyle(fontSize: 8, letterSpacing: 1.5)),
    ],
  );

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

  /// Writes an already built PDF where other apps can be given it.
  Future<File> writePdfFile(PrintBillData billData, Uint8List bytes) async {
    final dir = await getApplicationDocumentsDirectory();
    // Unique per call: a retry may overlap a job that is still running.
    final timestamp =
        '${DateTime.now().millisecondsSinceEpoch}_${_fileCounter++}';
    final prefix = billData.isQuotation ? 'quotation' : 'bill';
    final file = File(
      '${dir.path}/${prefix}_'
      '${billData.billNumber.replaceAll('/', '_')}_$timestamp.pdf',
    );
    await file.writeAsBytes(bytes, flush: true);
    if (file.lengthSync() != bytes.length) {
      throw Exception('PDF file was not written completely');
    }
    return file;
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
    final qrOverride = billData.qrAmountOverride;
    if (qrOverride != null && qrOverride <= 0) return false;
    return _upiAmountQrPayload(billData, shopDetails) != null ||
        (shopDetails.qrCodeBase64 != null &&
            shopDetails.qrCodeBase64!.isNotEmpty);
  }

  /// UPI QR of this bill: the amount owed, or no amount once it is paid.
  String? _upiAmountQrPayload(PrintBillData billData, Shop shopDetails) {
    if (billData.isQuotation || billData.isReturnBill) return null;

    return printedBillUpiUri(
      upiId: shopDetails.upiId,
      payeeName: upiPayeeName(
        accountHolderName: shopDetails.accountHolderName,
        shopName: shopDetails.shopName,
      ),
      billNumber: billData.billNumber,
      amountToPay: _billQrAmount(billData),
      qrAmountOverride: billData.qrAmountOverride,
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
