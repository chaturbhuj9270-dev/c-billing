import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/print_bill_data.dart';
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
    b.addAll(_buildItemsTable(billData));

    // 5 - Totals & payment
    b.addAll(_buildTotals(billData));

    // 6 — UPI amount QR (same payload as Scan QR / PDF bill)
    b.addAll(_buildPaymentQr(billData, shopDetails));

    // 7 — Footer
    b.addAll(_buildFooter(billData));

    // 8 — Feed & cut
    b.addAll(EscPosCommands.feedLines(config.feedLines));
    if (config.cutPaper) b.addAll(EscPosCommands.cutPaperPartial);
    if (config.openCashDrawer) b.addAll(EscPosCommands.openDrawer);

    return b;
  }

  // ─────────────── SECTION BUILDERS ───────────────

  // Header: large shop name, address, Prop / Ph, GST - matches POS PDF receipt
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
    b.addAll(_lf());

    if (shop.address.isNotEmpty) {
      for (final line in _wrap(shop.fullAddress)) {
        b.addAll(_center(line));
      }
    }

    if (shop.ownerName != null && shop.ownerName!.isNotEmpty) {
      b.addAll(_center('Prop: ${shop.ownerName}'));
    }
    if (shop.phone.isNotEmpty) {
      b.addAll(_center('Ph: ${shop.phone}'));
    }
    if (shop.email != null && shop.email!.isNotEmpty) {
      b.addAll(_center(shop.email!));
    }
    if (shop.gstNumber != null && shop.gstNumber!.isNotEmpty) {
      b.addAll(_center('GSTIN: ${shop.gstNumber}'));
    }

    b.addAll(_thinDiv());
    return b;
  }

  // ┌────────────────────────────────┐ │ *** RETURN BILL *** │ │ Bill No BILL-20260214-ABC │ │ Date 14/02/2026 │ │ Time 02:30 PM │ │ Customer Rahul Sharma │ │ Phone 9876543210 │ ├──...
  Future<List<int>> _buildBillInfo(PrintBillData d) async {
    final b = <int>[];
    final prefs = await SharedPreferences.getInstance();
    final showCustomer = prefs.getBool('bill_show_customer_details') ?? true;
    final generateViaContact =
        prefs.getBool('bill_generate_via_contact') ?? false;

    // Return-bill banner
    if (d.isReturnBill) {
      b.addAll(_center('*** RETURN BILL ***', bold: true));
      b.addAll(_lf());
    }

    if (d.isQuotation) {
      b.addAll(_center('*** QUOTATION ***', bold: true));
      b.addAll(_lf());
    }

    // Bill / quotation number
    b.addAll(_kv('${d.numberLabel}:', d.billNumber, boldLabel: true));

    // Date + time on one line (matches POS receipt mockup)
    final dateTimeFmt = DateFormat('dd/MM/yyyy hh:mm a');
    b.addAll(_kv('Date:', dateTimeFmt.format(d.dateTime)));

    if (d.eventOrderDate != null) {
      final dateFmt = DateFormat('dd/MM/yyyy');
      b.addAll(_kv('Event Date:', dateFmt.format(d.eventOrderDate!)));
    }

    // Customer info
    if (generateViaContact) {
      if (_notEmpty(d.customerPhone)) {
        b.addAll(_kv('Phone', d.customerPhone!));
      }
      if (showCustomer && _notEmpty(d.customerName)) {
        b.addAll(_kv('Customer', d.customerName!));
      }
    } else if (showCustomer) {
      if (_notEmpty(d.customerName)) {
        b.addAll(_kv('Customer', d.customerName!));
      }
      if (_notEmpty(d.customerPhone)) {
        b.addAll(_kv('Phone', d.customerPhone!));
      }
    }

    b.addAll(_thinDiv());
    return b;
  }

  // ┌────────────────────────────────┐ │ Item Qty Rate Amt │ ├────────────────────────────────┤ │ Rice 5kg 2 250 500.00 │ │ Sugar 1kg 5 45 225.00 │ ├────────────────────────────────┤
  List<int> _buildItemsTable(PrintBillData d) {
    final b = <int>[];
    final settings = BillReportSettingsService.instance;

    // Check which columns are visible (with fallback defaults)
    final showQty = settings.isColumnVisible('quantity');
    final showRate = settings.isColumnVisible('rate');
    final showAmount = settings.isColumnVisible('amount');
    final showHsn = settings.isColumnVisible('hsn_code');
    final showCompany = settings.isColumnVisible('company');
    final showTax = settings.isColumnVisible('tax');

    // Fallback: ensure at least basic columns are shown
    final effectiveShowQty = showQty || (!showQty && !showRate && !showAmount);
    final effectiveShowRate =
        showRate || (!showQty && !showRate && !showAmount);
    final effectiveShowAmount =
        showAmount || (!showQty && !showRate && !showAmount);

    var qtyWidth = 10;
    if (effectiveShowQty) {
      for (final item in d.items) {
        final len = item.displayQuantity.length;
        if (len > qtyWidth) qtyWidth = len;
      }
    }

    // Build dynamic header based on visible columns
    b.addAll(EscPosCommands.boldOn);
    b.addAll(
      _dynamicItemRow(
        'Item',
        effectiveShowQty ? 'Qty' : null,
        effectiveShowRate ? 'Rate' : null,
        effectiveShowAmount ? 'Amt' : null,
        qtyWidth: qtyWidth,
      ),
    );
    b.addAll(EscPosCommands.boldOff);
    b.addAll(_thinDiv());

    // Each item
    for (final item in d.items) {
      // Build item name with optional company
      String itemName = item.name;
      if (showCompany &&
          item.companyName != null &&
          item.companyName!.isNotEmpty) {
        itemName = '$itemName (${item.companyName})';
      }

      b.addAll(
        _dynamicItemRow(
          itemName,
          effectiveShowQty ? item.displayQuantity : null,
          effectiveShowRate ? _fmt(item.displayRate) : null,
          effectiveShowAmount ? _fmt(item.amount) : null,
          qtyWidth: qtyWidth,
        ),
      );

      // HSN code (only if enabled)
      if (showHsn) {
        final hsn = (item.hsnCode != null && item.hsnCode!.isNotEmpty)
            ? item.hsnCode!
            : '-';
        b.addAll(_left('  HSN: $hsn'));
      }

      // Enabled custom product fields (Bill Print Settings)
      for (final line in _customFieldDetailLines(item)) {
        b.addAll(_left('  $line'));
      }

      // Per-item return note
      if (item.hasReturns) {
        final retQty =
            item.returnedQuantity == item.returnedQuantity.roundToDouble()
            ? item.returnedQuantity.toInt().toString()
            : item.returnedQuantity.toStringAsFixed(2);
        b.addAll(_left('  Ret: $retQty qty  -${_fmt(item.returnedAmount)}'));
      }

      // Per-item GST breakdown (only if tax column is enabled)
      if (showTax && item.hasItemGst) {
        if (item.cgstPercent > 0) {
          b.addAll(
            _left(
              '  CGST(${_fmt(item.cgstPercent)}%): ${_fmt(item.cgstAmount)}',
            ),
          );
        }
        if (item.sgstPercent > 0) {
          b.addAll(
            _left(
              '  SGST(${_fmt(item.sgstPercent)}%): ${_fmt(item.sgstAmount)}',
            ),
          );
        }
      }
    }

    // Extra charge lines - directly below product items (no section label)
    if (d.hasExtraCharges) {
      for (final charge in d.extraCharges) {
        if (charge.amount <= 0) continue;
        b.addAll(
          _dynamicItemRow(
            charge.label,
            effectiveShowQty ? '-' : null,
            effectiveShowRate ? _fmt(charge.amount) : null,
            effectiveShowAmount ? _fmt(charge.amount) : null,
            qtyWidth: qtyWidth,
          ),
        );
      }
    }

    b.addAll(_thinDiv());

    // Aggregate return summary
    if (d.hasAnyReturns) {
      b.addAll(_kv('Returned Qty', '${d.totalReturnedQuantity}'));
      b.addAll(_kv('Return Amt', '-Rs.${_fmt(d.totalReturnedAmount)}'));
      b.addAll(_thinDiv());
    }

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

  // Dynamic item row that only shows visible columns
  List<int> _dynamicItemRow(
    String item,
    String? qty,
    String? rate,
    String? amt, {
    int qtyWidth = 10,
  }) {
    final b = <int>[];
    b.addAll(EscPosCommands.alignLeft);

    // Calculate available width for item name
    int usedWidth = 0;
    if (qty != null) usedWidth += qtyWidth; // Qty column, includes sell unit
    if (rate != null) usedWidth += 7; // Rate column
    if (amt != null) usedWidth += 9; // Amount column

    final itemWidth = _cols - usedWidth;
    final safeItemWidth = itemWidth < 1 ? 1 : itemWidth;
    // Truncate item name if needed
    final truncatedItem = item.length > safeItemWidth
        ? item.substring(0, safeItemWidth - 1)
        : item;

    // Build the row
    final row = StringBuffer(truncatedItem.padRight(safeItemWidth));
    if (qty != null) row.write(qty.padLeft(qtyWidth));
    if (rate != null) row.write(rate.padLeft(7));
    if (amt != null) row.write(amt.padLeft(9));

    b.addAll(utf8.encode('$row\n'));
    return b;
  }

  // ┌────────────────────────────────┐ │ Total Items 10 qty │ │ Subtotal Rs.1250.00 │ │ Discount(5%) -Rs.62.50 │ ├════════════════════════════════┤ │ GRAND TOTAL Rs.1187.50 │ ← big...
  List<int> _buildTotals(PrintBillData d) {
    final b = <int>[];

    final totalQtyDisplay =
        d.printedTotalQuantity == d.printedTotalQuantity.roundToDouble()
        ? d.printedTotalQuantity.toInt().toString()
        : d.printedTotalQuantity.toStringAsFixed(2);
    b.addAll(_kv('Total Items: ${d.items.length}', 'Qty: $totalQtyDisplay'));

    // Subtotal
    b.addAll(_kv('Subtotal', 'Rs.${_fmt(d.subtotal)}'));

    // Discount
    if (d.hasDiscount) {
      final lbl = d.discountPercent != null && d.discountPercent! > 0
          ? 'Discount(${d.discountPercent!.toStringAsFixed(1)}%)'
          : 'Discount';
      b.addAll(_kv(lbl, '-Rs.${_fmt(d.discountAmount!)}'));
    }

    // Tax
    if (d.hasTax) {
      final lbl = d.taxPercent != null && d.taxPercent! > 0
          ? 'Tax(${d.taxPercent!.toStringAsFixed(1)}%)'
          : 'Tax';
      b.addAll(_kv(lbl, 'Rs.${_fmt(d.taxAmount!)}'));
    }

    // Round off (only when the bill was rounded to reach the grand total)
    if (d.hasRoundOff) {
      final sign = d.roundOff < 0 ? '-' : '';
      b.addAll(_kv('Round off', '${sign}Rs.${_fmt(d.roundOff.abs())}'));
    }

    // Grand Total - bold + double height
    b.addAll(_thickDiv());
    b.addAll(EscPosCommands.boldOn);
    b.addAll(EscPosCommands.textDoubleHeight);
    b.addAll(_kv('GRAND TOTAL', 'Rs.${_fmt(d.grandTotal)}'));
    b.addAll(EscPosCommands.textNormal);
    b.addAll(EscPosCommands.boldOff);
    b.addAll(_thickDiv());

    // Return refund
    if (d.isReturnBill && d.refundAmount != null) {
      b.addAll(EscPosCommands.boldOn);
      b.addAll(_kv('REFUND', 'Rs.${_fmt(d.refundAmount!)}'));
      b.addAll(EscPosCommands.boldOff);
      b.addAll(_lf());
    }

    // Payment breakdown
    if (d.hasPaymentInfo) {
      if (d.paidAmount != null) {
        b.addAll(EscPosCommands.boldOn);
        b.addAll(_kv('PAID', 'Rs.${_fmt(d.paidAmount!)}'));
        b.addAll(EscPosCommands.boldOff);
      }
      if (d.hasPendingAmount) {
        b.addAll(EscPosCommands.boldOn);
        b.addAll(_kv('BALANCE DUE', 'Rs.${_fmt(d.pendingAmount!)}'));
        b.addAll(EscPosCommands.boldOff);
      }
    }

    // Customer's total pending till date (also when this bill is fully paid).
    if (!d.isQuotation && d.hasTotalDue) {
      b.addAll(_thinDiv());
      if (d.previousDueAmount > 0) {
        b.addAll(_kv('PREVIOUS DUE', 'Rs.${_fmt(d.previousDueAmount)}'));
      }
      b.addAll(EscPosCommands.boldOn);
      b.addAll(_kv('TOTAL DUE', 'Rs.${_fmt(d.totalDueAmount!)}'));
      b.addAll(EscPosCommands.boldOff);
      b.addAll(_center('(pending till date)'));
    }

    // Payment method
    if (d.paymentMethod != null && d.paymentMethod!.isNotEmpty) {
      b.addAll(_lf());
      b.addAll(_center('Payment: ${d.paymentMethod}'));
    }

    return b;
  }

  /// Prints a UPI QR with bill total (`am=`) when shop UPI ID is configured.
  List<int> _buildPaymentQr(PrintBillData d, Shop shop) {
    final b = <int>[];
    if (d.isQuotation || d.isReturnBill) return b;

    final upiId = shop.upiId?.trim() ?? '';
    if (!looksLikeUpiId(upiId)) return b;

    final amount = billQrAmountToPay(
      qrAmountOverride: d.qrAmountOverride,
      pendingAmount: d.pendingAmount,
      paidAmount: d.paidAmount,
      grandTotal: d.grandTotal,
      returnedAmount: d.totalReturnedAmount,
    );
    if (amount <= 0) return b;

    final payload = buildUpiPaymentUri(
      upiId: upiId,
      payeeName: upiPayeeName(
        accountHolderName: shop.accountHolderName,
        shopName: shop.shopName,
      ),
      amount: amount,
      note: 'Bill ${d.billNumber}',
      transactionRef:
          'BILL${d.billNumber.replaceAll(RegExp(r'[^A-Za-z0-9]'), '')}',
    );

    b.addAll(_lf());
    b.addAll(_thinDiv());
    b.addAll(_center('Scan to Pay', bold: true));
    b.addAll(_center('Rs.${_fmt(amount)}'));
    b.addAll(EscPosCommands.alignCenter);
    b.addAll(
      EscPosCommands.printQRCode(payload, moduleSize: _cols >= 42 ? 5 : 4),
    );
    b.addAll(EscPosCommands.alignLeft);
    b.addAll(_lf());
    return b;
  }

  // Footer — notes + thank-you
  List<int> _buildFooter(PrintBillData d) {
    final b = <int>[];
    b.addAll(_lf());

    if (d.notes != null && d.notes!.isNotEmpty) {
      for (final line in _wrap('Note: ${d.notes}')) {
        b.addAll(_center(line));
      }
      b.addAll(_lf());
    }

    b.addAll(_thinDiv());
    b.addAll(_center('*** THANK YOU ***', bold: true));
    b.addAll(_center('Please Visit Again!'));
    b.addAll(_lf());
    b.addAll(_right(ReportBrandingFooter.thermalVisitLine));
    b.addAll(_lf());
    return b;
  }

  // ─────────────── LOW-LEVEL PRIMITIVES ───────────────

  // Encode text to bytes (Latin-1 with UTF-8 fallback)
  List<int> _enc(String s) {
    try {
      return latin1.encode(s);
    } catch (_) {
      return utf8.encode(s);
    }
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

  // Format money - show decimals only when fractional
  String _fmt(double v) {
    if (v == v.roundToDouble()) return v.toStringAsFixed(0);
    return v.toStringAsFixed(2);
  }

  // Null-safe non-empty check
  bool _notEmpty(String? s) => s != null && s.isNotEmpty;

  // Word-wrap text to fit within column width. [maxWidth] overrides the default line width (useful for double-size text).
  List<String> _wrap(String text, {int? maxWidth}) =>
      wrapReceiptText(text, maxWidth ?? _cols);
}
