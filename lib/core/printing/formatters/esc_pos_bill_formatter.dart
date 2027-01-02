import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/print_bill_data.dart';
import '../receipt_item_details.dart';
import '../receipt_text_layout.dart';
import '../bill_print_custom_columns.dart';
import '../report_branding_footer.dart';
import '../services/customer_due_resolver.dart';
import '../services/print_bill_custom_fields_enricher.dart';
import '../models/printer_models.dart';
import '../upi_payment_uri.dart';
import '../../../features/shop/domain/entities/shop.dart';
import '../../services/bill_report_settings_service.dart';
import '../../services/product_settings_service.dart';

// ESC/POS Commands for thermal printer control
class EscPosCommands {
  // Initialize printer
  static final List<int> init = [0x1B, 0x40];

  // Text alignment
  static final List<int> alignLeft = [0x1B, 0x61, 0x00];
  static final List<int> alignCenter = [0x1B, 0x61, 0x01];
  static final List<int> alignRight = [0x1B, 0x61, 0x02];

  // Text formatting
  static final List<int> boldOn = [0x1B, 0x45, 0x01];
  static final List<int> boldOff = [0x1B, 0x45, 0x00];
  static final List<int> underlineOn = [0x1B, 0x2D, 0x01];
  static final List<int> underlineOff = [0x1B, 0x2D, 0x00];

  // White on black (title bar)
  static final List<int> reverseOn = [0x1D, 0x42, 0x01];
  static final List<int> reverseOff = [0x1D, 0x42, 0x00];

  // Text size
  static final List<int> textNormal = [0x1D, 0x21, 0x00];
  static final List<int> textDoubleHeight = [0x1D, 0x21, 0x01];
  static final List<int> textDoubleWidth = [0x1D, 0x21, 0x10];
  static final List<int> textDoubleSize = [0x1D, 0x21, 0x11];

  // Line feed
  static final List<int> lineFeed = [0x0A];

  // Cut paper
  static final List<int> cutPaper = [0x1D, 0x56, 0x00];
  static final List<int> cutPaperPartial = [0x1D, 0x56, 0x01];

  // Open cash drawer
  static final List<int> openDrawer = [0x1B, 0x70, 0x00, 0x19, 0xFA];

  // Feed n lines
  static List<int> feedLines(int lines) => [0x1B, 0x64, lines];

  // Character / line spacing
  static List<int> setCharSpacing(int n) => [0x1B, 0x20, n];
  static List<int> setLineSpacing(int n) => [0x1B, 0x33, n];
  static final List<int> resetLineSpacing = [0x1B, 0x32];

  // ══════════ BARCODE COMMANDS (ESC/POS GS k) ══════════

  // Set barcode height (1-255 dots, default 162)
  static List<int> setBarcodeHeight(int height) => [
    0x1D,
    0x68,
    height.clamp(1, 255),
  ];

  // Set barcode width (2-6, default 3)
  static List<int> setBarcodeWidth(int width) => [
    0x1D,
    0x77,
    width.clamp(2, 6),
  ];

  // Set HRI (Human Readable Interpretation) position 0 = not printed, 1 = above, 2 = below, 3 = both
  static List<int> setHRIPosition(int position) => [
    0x1D,
    0x48,
    position.clamp(0, 3),
  ];

  // Set HRI font: 0 = Font A, 1 = Font B
  static List<int> setHRIFont(int font) => [0x1D, 0x66, font.clamp(0, 1)];

  // Print CODE128 barcode
  static List<int> printCode128(String data) {
    final bytes = <int>[0x1D, 0x6B, 73, data.length]; // GS k m n
    bytes.addAll(data.codeUnits);
    return bytes;
  }

  // Print CODE39 barcode (data must be uppercase alphanumeric)
  static List<int> printCode39(String data) {
    final bytes = <int>[0x1D, 0x6B, 69, data.length]; // GS k m n
    bytes.addAll(data.toUpperCase().codeUnits);
    return bytes;
  }

  // Print EAN-13 barcode (13 digits)
  static List<int> printEAN13(String data) {
    if (data.length != 13) return [];
    final bytes = <int>[0x1D, 0x6B, 67, 13]; // GS k m n
    bytes.addAll(data.codeUnits);
    return bytes;
  }

  // Print EAN-8 barcode (8 digits)
  static List<int> printEAN8(String data) {
    if (data.length != 8) return [];
    final bytes = <int>[0x1D, 0x6B, 68, 8]; // GS k m n
    bytes.addAll(data.codeUnits);
    return bytes;
  }

  // Print UPC-A barcode (12 digits)
  static List<int> printUPCA(String data) {
    if (data.length != 12) return [];
    final bytes = <int>[0x1D, 0x6B, 65, 12]; // GS k m n
    bytes.addAll(data.codeUnits);
    return bytes;
  }

  // Print QR Code PL, PH = (data.length + 3) as low/high byte
  static List<int> printQRCode(
    String data, {
    int moduleSize = 4,
    int errorCorrection = 1,
  }) {
    final bytes = <int>[];
    final dataLength = data.length + 3;
    final pL = dataLength % 256;
    final pH = dataLength ~/ 256;

    // Set QR model (Model 2)
    bytes.addAll([0x1D, 0x28, 0x6B, 0x04, 0x00, 0x31, 0x41, 0x32, 0x00]);
    // Set module size (1-16)
    bytes.addAll([
      0x1D,
      0x28,
      0x6B,
      0x03,
      0x00,
      0x31,
      0x43,
      moduleSize.clamp(1, 16),
    ]);
    // Set error correction level (0=L, 1=M, 2=Q, 3=H)
    bytes.addAll([
      0x1D,
      0x28,
      0x6B,
      0x03,
      0x00,
      0x31,
      0x45,
      errorCorrection.clamp(0, 3) + 48,
    ]);
    // Store data
    bytes.addAll([0x1D, 0x28, 0x6B, pL, pH, 0x31, 0x50, 0x30]);
    bytes.addAll(data.codeUnits);
    // Print QR code
    bytes.addAll([0x1D, 0x28, 0x6B, 0x03, 0x00, 0x31, 0x51, 0x30]);

    return bytes;
  }
}

// ═══════════════════════════════════════════════════════════════════════════ Professional POS Receipt Formatter Designed for 58 mm (32 char) & 80 mm (48 char) thermal printers ══...

class EscPosBillFormatter {
  final PosPaperSize paperSize;
  late final int _cols;

  EscPosBillFormatter({this.paperSize = PosPaperSize.mm58}) {
    _cols = paperSize.charsPerLine;
  }

  // ─────────────── PUBLIC API ───────────────

  // Generate complete bill bytes for printing
  Future<List<int>> generateBillBytes({
    required PrintBillData billData,
    required Shop shopDetails,
    PrinterConfig config = const PrinterConfig(),
  }) async {
    final b = <int>[];
    // Customer's total pending till date (local read; no-op for walk-ins).
    billData = await CustomerDueResolver.apply(billData);
    // Enabled Bill Print Settings custom_* columns → product field values.
    billData = await PrintBillCustomFieldsEnricher.apply(billData);

    // 1 - Initialise & set tight line spacing for readability
    b.addAll(EscPosCommands.init);
    b.addAll(EscPosCommands.setLineSpacing(26));

    // 2 - Shop header
    b.addAll(_buildHeader(shopDetails));

    // 3 - Bill meta (number, date/time, customer)
    b.addAll(await _buildBillInfo(billData));

    // 4 - Items table
    b.addAll(_buildItemsTable(billData, shopDetails));

    // 5 - Totals & payment
    b.addAll(_buildTotals(billData));

    // 6 — UPI amount QR (same payload as Scan QR / PDF bill)
    b.addAll(_buildPaymentQr(billData, shopDetails));

    // 7 — Footer
    b.addAll(_buildFooter(billData, shopDetails));
    b.addAll(_buildBillBarcode(billData));

    // 8 — Feed & cut
    b.addAll(EscPosCommands.feedLines(config.feedLines));
    if (config.cutPaper) b.addAll(EscPosCommands.cutPaperPartial);
    if (config.openCashDrawer) b.addAll(EscPosCommands.openDrawer);

    return b;
  }

  // ─────────────── SECTION BUILDERS ───────────────

  // Same order as the POS PDF receipt. Printer fonts only have Latin letters,
  // so " | " replaces the dot between parts and "Rs." the rupee sign.
  static const String _sep = ' | ';

  // Shop name, address, owner / phone, GSTIN / licence and the title bar.
  List<int> _buildHeader(Shop shop) {
    final b = <int>[];

    // Shop name - big double-size when it fits in <= 3 lines (double-size uses
    // 2x width, so wrap at cols/2). Longer names drop to normal-size bold over
    // the full paper width so the whole name always prints.
    final nameLayout = layoutThermalShopName(
      shop.shopName.toUpperCase(),
      _cols,
    );
    for (final line in nameLayout.lines) {
      b.addAll(_center(line, bold: true, large: nameLayout.large));
    }

    final owner = shop.ownerName?.trim() ?? '';
    final gstin = shop.gstNumber?.trim() ?? '';
    for (final parts in [
      [if (shop.address.trim().isNotEmpty) shop.fullAddress.trim()],
      [
        if (owner.isNotEmpty) 'Prop: $owner',
        if (shop.phone.isNotEmpty) 'Ph: ${shop.phone}',
      ],
      [
        if (gstin.isNotEmpty) 'GSTIN: $gstin',
        if (shop.hasDrugLicence) 'D.L. No: ${shop.drugLicenceNo!.trim()}',
      ],
    ]) {
      for (final line in _joinParts(parts)) {
        b.addAll(_center(line));
      }
    }
    return b;
  }

  // Title bar, document number / date and customer.
  Future<List<int>> _buildBillInfo(PrintBillData d) async {
    final b = <int>[];
    final prefs = await SharedPreferences.getInstance();
    final showCustomer = prefs.getBool('bill_show_customer_details') ?? true;
    final generateViaContact =
        prefs.getBool('bill_generate_via_contact') ?? false;

    b.addAll(_titleBar(d.receiptTitle));

    final numberLabel = d.numberLabelText == null && !d.isQuotation
        ? 'Bill'
        : d.numberLabel;
    b.addAll(
      _pair(
        '$numberLabel: ${d.billNumber}',
        DateFormat('dd/MM/yyyy h:mm a').format(d.dateTime),
        bold: true,
      ),
    );
    if (d.employeeToken != null) b.addAll(_kv('Token:', '${d.employeeToken}'));
    if (d.eventOrderDate != null) {
      final dateFmt = DateFormat('dd/MM/yyyy');
      b.addAll(_kv('Delivery Date:', dateFmt.format(d.eventOrderDate!)));
    }

    final name = showCustomer ? d.customerName?.trim() ?? '' : '';
    final phone = showCustomer || generateViaContact
        ? d.customerPhone?.trim() ?? ''
        : '';
    if (name.isNotEmpty && phone.isNotEmpty) {
      b.addAll(_pair(name, phone));
    } else if (name.isNotEmpty || phone.isNotEmpty) {
      b.addAll(_left('$name$phone'));
    }

    b.addAll(_thinDiv());
    return b;
  }

  // Items: name, qty, rate, amount; unit / batch / GST on a line below.
  List<int> _buildItemsTable(PrintBillData d, Shop shop) {
    final b = <int>[];
    final settings = BillReportSettingsService.instance;

    // Check which columns are visible (with fallback defaults)
    final showQty = settings.isColumnVisible('quantity');
    final showRate = settings.isColumnVisible('rate');
    final showAmount = settings.isColumnVisible('amount');
    final none = !showQty && !showRate && !showAmount;

    List<int> row(String name, String qty, String rate, String amount) =>
        _itemRow(
          name,
          showQty || none ? qty : null,
          showRate || none ? rate : null,
          showAmount || none ? amount : null,
        );

    b.addAll(EscPosCommands.boldOn);
    b.addAll(row('Item', 'Qty', 'Rate', 'Amount'));
    b.addAll(EscPosCommands.boldOff);
    b.addAll(_thinDiv());

    for (final item in d.items) {
      b.addAll(
        row(
          item.name,
          item.printedQuantityText,
          _fmt(item.displayRate),
          _fmt(item.amount),
        ),
      );
      for (final line in [
        receiptItemDetails(
          item,
          d,
          isPharmacy: shop.isPharmacy,
          separator: _sep,
        ),
        // Enabled custom product fields (Bill Print Settings)
        ..._customFieldDetailLines(item),
      ]) {
        for (final wrapped in _wrap(line)) {
          b.addAll(_left(wrapped));
        }
      }
      if (item.hasReturns) {
        b.addAll(
          _left(
            'Returned: ${formatReceiptQty(item.printedReturnedQuantity)}'
            ' (-${_fmt(item.returnedAmount)})',
            bold: true,
          ),
        );
      }
    }

    // Extra charge lines - directly below product items (no section label)
    for (final charge in d.extraCharges) {
      if (charge.amount <= 0) continue;
      b.addAll(row(charge.label, '', '', _fmt(charge.amount)));
    }

    b.addAll(_thinDiv());
    return b;
  }

  List<String> _customFieldDetailLines(PrintBillItem item) {
    final settings = BillReportSettingsService.instance;
    final visible = BillPrintCustomColumns.visibleFromSettings(
      settings.columns.map(
        (c) => (id: c.id, name: c.name, isVisible: c.isVisible),
      ),
    );
    if (visible.isEmpty) return const [];
    return BillPrintCustomColumns.detailLines(
      visibleCustomColumns: visible,
      productCustomFields: item.customFields,
      definitions: ProductSettingsService.instance.activeCustomColumns,
    );
  }

  // One item: numbers in fixed columns, the name wrapped beside them. On 58 mm
  // paper the name gets its own line. Nothing is cut off.
  List<int> _itemRow(String name, String? qty, String? rate, String? amount) {
    final numbers = StringBuffer();
    if (qty != null) numbers.write(qty.padLeft(7));
    if (rate != null) numbers.write(' ${rate.padLeft(9)}');
    if (amount != null) numbers.write(' ${amount.padLeft(10)}');
    final room = _cols - numbers.length;
    final b = <int>[];
    if (room >= 16) {
      final lines = _wrap(name, maxWidth: room - 1);
      b.addAll(
        _left('${(lines.isEmpty ? '' : lines.first).padRight(room)}$numbers'),
      );
      for (final line in lines.skip(1)) {
        b.addAll(_left(line));
      }
      return b;
    }
    for (final line in _wrap(name)) {
      b.addAll(_left(line));
    }
    final row = '$numbers';
    b.addAll(_left(row.padLeft(_cols)));
    return b;
  }

  // Totals, amount in words, payment and tax.
  List<int> _buildTotals(PrintBillData d) {
    final b = <int>[];

    b.addAll(
      _pair(
        'Items: ${d.items.length}$_sep'
            'Qty: ${formatReceiptQty(d.printedTotalQuantity)}',
        'Subtotal ${_fmt(d.subtotal)}',
      ),
    );
    if (d.hasAnyReturns) {
      b.addAll(_kv('Returned', '-${_fmt(d.totalReturnedAmount)}'));
    }
    if (d.hasDiscount) {
      final percent = (d.discountPercent ?? 0) > 0
          ? ' (${formatReceiptPercent(d.discountPercent!)}%)'
          : '';
      b.addAll(_kv('Discount$percent', _fmt(d.discountAmount!)));
    }
    // Inclusive tax is already inside the prices.
    if (d.hasTax && !d.isTaxInclusive) {
      b.addAll(_kv('Total Tax', _fmt(d.taxAmount ?? d.totalTaxAmount)));
    }
    if (d.hasRoundOff) b.addAll(_kv('Round off', _fmt(d.roundOff)));

    b.addAll(_thickDiv());
    b.addAll(EscPosCommands.boldOn);
    b.addAll(EscPosCommands.textDoubleHeight);
    b.addAll(_kv('TOTAL', 'Rs.${_fmt(d.grandTotal)}'));
    b.addAll(EscPosCommands.textNormal);
    b.addAll(EscPosCommands.boldOff);
    b.addAll(_thickDiv());
    for (final line in _wrap(receiptAmountInWords(d.grandTotal))) {
      b.addAll(_right(line));
    }

    // Return refund
    if (d.isReturnBill && d.refundAmount != null) {
      b.addAll(_kv('Refund', _fmt(d.refundAmount!), boldLabel: true));
    }

    // Payment breakdown
    if (d.hasPaymentInfo) {
      b.addAll(_kv('Paid', _fmt(d.paidAmount ?? 0)));
      if (d.showPendingAmount) {
        b.addAll(
          _kv(
            'Balance due (this bill)',
            _fmt(d.pendingAmount ?? 0),
            boldLabel: true,
          ),
        );
      }
    }

    // Customer's total pending till date (also when this bill is fully paid).
    if (!d.isQuotation && d.hasTotalDue) {
      if (d.previousDueAmount > 0) {
        b.addAll(_kv('Previous due', _fmt(d.previousDueAmount)));
      }
      b.addAll(_kv('Total due till date', _fmt(d.totalDueAmount!)));
    }

    if (_notEmpty(d.paymentMethod)) {
      b.addAll(_kv('Payment', d.paymentMethod!));
    }

    final tax = receiptTaxParts(d);
    if (tax.isNotEmpty) {
      b.addAll(_thinDiv());
      for (final line in _joinParts(tax)) {
        b.addAll(_left(line));
      }
      if (d.isTaxInclusive) b.addAll(_left('Prices include GST'));
    }

    return b;
  }

  /// Prints a UPI QR when the shop UPI ID is configured: with the amount owed,
  /// or without an amount once the bill is paid.
  List<int> _buildPaymentQr(PrintBillData d, Shop shop) {
    final b = <int>[];
    if (d.isQuotation || d.isReturnBill) return b;

    final amount = billQrAmountToPay(
      qrAmountOverride: d.qrAmountOverride,
      pendingAmount: d.pendingAmount,
      paidAmount: d.paidAmount,
      grandTotal: d.grandTotal,
      returnedAmount: d.totalReturnedAmount,
    );
    final payload = printedBillUpiUri(
      upiId: shop.upiId,
      payeeName: upiPayeeName(
        accountHolderName: shop.accountHolderName,
        shopName: shop.shopName,
      ),
      billNumber: d.billNumber,
      amountToPay: amount,
      qrAmountOverride: d.qrAmountOverride,
    );
    if (payload == null) return b;

    b.addAll(_thinDiv());
    b.addAll(EscPosCommands.alignCenter);
    b.addAll(
      EscPosCommands.printQRCode(payload, moduleSize: _cols >= 42 ? 5 : 4),
    );
    b.addAll(EscPosCommands.alignLeft);
    b.addAll(
      _center(
        amount > 0
            ? 'Scan to pay Rs.${formatReceiptQrAmount(amount)}'
            : 'Scan to pay',
        bold: true,
      ),
    );
    return b;
  }

  /// Barcode that opens this bill when it is scanned in the app.
  List<int> _buildBillBarcode(PrintBillData d) {
    final code = d.barcode;
    if (code == null) return const [];
    return [
      ...EscPosCommands.alignCenter,
      ...EscPosCommands.setBarcodeHeight(56),
      // 123 bars: 246 dots of 384 on 58 mm paper, 369 of 576 on 80 mm.
      ...EscPosCommands.setBarcodeWidth(_cols >= 42 ? 3 : 2),
      ...EscPosCommands.setHRIPosition(0),
      // "{B" chooses the letters and digits of CODE128.
      ...EscPosCommands.printCode128('{B$code'),
      ...EscPosCommands.lineFeed,
      ...EscPosCommands.alignLeft,
      ..._center(code),
    ];
  }

  // Footer — bank account, notes, terms and thank-you
  List<int> _buildFooter(PrintBillData d, Shop shop) {
    final b = <int>[];
    String clean(String? value) => value?.trim() ?? '';
    final bank = clean(shop.bankName);
    final account = clean(shop.accountNumber);
    if (bank.isNotEmpty || account.isNotEmpty) {
      final holder = clean(shop.accountHolderName);
      final ifsc = clean(shop.ifscCode);
      b.addAll(_thinDiv());
      if (bank.isNotEmpty) b.addAll(_left(bank, bold: true));
      if (holder.isNotEmpty) b.addAll(_left('A/c: $holder'));
      if (account.isNotEmpty) b.addAll(_left('No: $account'));
      if (ifsc.isNotEmpty) b.addAll(_left('IFSC: $ifsc'));
    }

    // Marathi/Hindi terms cannot be printed by the printer's own font.
    final terms = [
      for (final line in receiptTermsLines(shop.termsAndConditions ?? ''))
        if (!_devanagari.hasMatch(line)) line,
    ];
    if (terms.isNotEmpty) {
      b.addAll(_thinDiv());
      for (final term in terms) {
        for (final line in _wrap(term)) {
          b.addAll(_left(line));
        }
      }
    }

    if (d.notes != null && d.notes!.isNotEmpty) {
      b.addAll(_thinDiv());
      for (final line in _wrap('Note: ${d.notes}')) {
        b.addAll(_center(line));
      }
    }

    b.addAll(_thinDiv());
    b.addAll(_center('*** THANK YOU ***', bold: true));
    b.addAll(_center('Please visit again'));
    b.addAll(_center(ReportBrandingFooter.thermalVisitLine));
    b.addAll(_lf());
    return b;
  }

  // ─────────────── LOW-LEVEL PRIMITIVES ───────────────

  static final RegExp _devanagari = RegExp(r'[\u0900-\u097F]');

  // Encode text to bytes (Latin-1 with UTF-8 fallback)
  List<int> _enc(String text) {
    // Typographic marks a printer font does not have.
    final s = text
        .replaceAll(RegExp('[–—]'), '-')
        .replaceAll(RegExp('[‘’]'), "'")
        .replaceAll('₹', 'Rs.');
    try {
      return latin1.encode(s);
    } catch (_) {
      return utf8.encode(s);
    }
  }

  // White-on-black bar over the full width.
  List<int> _titleBar(String title) {
    final left = ((_cols - title.length) / 2).floor().clamp(0, _cols);
    return [
      ...EscPosCommands.boldOn,
      ...EscPosCommands.reverseOn,
      ..._enc((' ' * left + title).padRight(_cols)),
      ...EscPosCommands.reverseOff,
      ...EscPosCommands.boldOff,
      ...EscPosCommands.lineFeed,
    ];
  }

  // Two values on one line, or on two lines when they do not fit.
  List<int> _pair(String left, String right, {bool bold = false}) {
    if (left.length + right.length < _cols) {
      return _kv(left, right, boldLabel: bold);
    }
    return [
      for (final line in _wrap(left)) ..._left(line, bold: bold),
      ..._right(right),
    ];
  }

  // Parts joined with " | ", broken between parts when a line is full.
  List<String> _joinParts(List<String> parts) {
    final lines = <String>[];
    for (final part in parts) {
      if (lines.isNotEmpty &&
          lines.last.length + _sep.length + part.length <= _cols) {
        lines.last = '${lines.last}$_sep$part';
      } else {
        lines.addAll(_wrap(part));
      }
    }
    return lines;
  }

  // Single line feed
  List<int> _lf() => [...EscPosCommands.lineFeed];

  // Thin divider  --------------------------------
  List<int> _thinDiv() => _center('-' * _cols);

  // Thick divider  ================================
  List<int> _thickDiv() => _center('=' * _cols);

  // Center-aligned line
  List<int> _center(String text, {bool bold = false, bool large = false}) {
    final b = <int>[];
    b.addAll(EscPosCommands.alignCenter);
    if (bold) b.addAll(EscPosCommands.boldOn);
    if (large) b.addAll(EscPosCommands.textDoubleSize);

    b.addAll(_enc(text));
    b.addAll(EscPosCommands.lineFeed);

    if (large) b.addAll(EscPosCommands.textNormal);
    if (bold) b.addAll(EscPosCommands.boldOff);
    b.addAll(EscPosCommands.alignLeft);
    return b;
  }

  // Right-aligned line
  List<int> _right(String text) {
    final b = <int>[];
    b.addAll(EscPosCommands.alignRight);
    b.addAll(_enc(text));
    b.addAll(EscPosCommands.lineFeed);
    b.addAll(EscPosCommands.alignLeft);
    return b;
  }

  // Left-aligned line
  List<int> _left(String text, {bool bold = false}) {
    final b = <int>[];
    b.addAll(EscPosCommands.alignLeft);
    if (bold) b.addAll(EscPosCommands.boldOn);
    b.addAll(_enc(text));
    b.addAll(EscPosCommands.lineFeed);
    if (bold) b.addAll(EscPosCommands.boldOff);
    return b;
  }

  // Key–value row: "Label Value" Left label, right-aligned value, space-padded to fill line width.
  List<int> _kv(String label, String value, {bool boldLabel = false}) {
    final b = <int>[];
    if (boldLabel) b.addAll(EscPosCommands.boldOn);

    final gap = _cols - label.length - value.length;
    String line;
    if (gap >= 1) {
      line = label + (' ' * gap) + value;
    } else {
      // Truncate label to make room
      final maxL = _cols - value.length - 1;
      if (maxL > 0) {
        line = '${label.substring(0, maxL.clamp(0, label.length))} $value';
      } else {
        line = value;
      }
    }

    b.addAll(_enc(line));
    b.addAll(EscPosCommands.lineFeed);
    if (boldLabel) b.addAll(EscPosCommands.boldOff);
    return b;
  }

  // Money, always with paise so the columns line up
  String _fmt(double v) => v.toStringAsFixed(2);

  // Null-safe non-empty check
  bool _notEmpty(String? s) => s != null && s.isNotEmpty;

  // Word-wrap text to fit within column width. [maxWidth] overrides the default line width (useful for double-size text).
  List<String> _wrap(String text, {int? maxWidth}) =>
      wrapReceiptText(text, maxWidth ?? _cols);
}
