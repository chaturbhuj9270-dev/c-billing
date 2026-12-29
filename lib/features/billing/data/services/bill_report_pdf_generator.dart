import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../../../core/printing/bill_print_column_widths.dart';
import '../../../../core/printing/indic_pdf_table.dart';
import '../../../../core/printing/pharmacy_print_columns.dart';
import '../../../../core/printing/report_branding_footer.dart';
import '../../../../core/services/bill_report_settings_service.dart';
import '../../../../core/services/product_settings_service.dart';
import '../../../product/offline/controllers/product_offline_controller.dart';
import '../../domain/entities/bill.dart';
import '../../domain/entities/bill_item.dart';
import '../../domain/utils/bill_report_custom_fields.dart';
import '../../domain/utils/bill_report_table_columns.dart';
import 'package:c_billing/core/utils/qty.dart';
import 'package:c_billing/core/theme/app_theme.dart';

// Fast PDF generator for Bill Reports. Generates reports with columns based on user's Bill Report Settings.
class BillReportPdfGenerator {
  BillReportPdfGenerator._();

  static final _dateFmt = DateFormat('dd MMM yyyy');
  static final _dateTimeFmt = DateFormat('dd MMM yyyy, hh:mm a');

  // Generate PDF bytes directly from bill entities. Uses BillReportSettingsService to determine visible columns.
  static Future<Uint8List> generate({
    required List<Bill> bills,
    String? filterDescription,
  }) async {
    debugPrint('[BillReport] START: ${bills.length} bills');

    try {
      final now = DateTime.now();
      final pdf = pw.Document();

      debugPrint('[BillReport] Document created');

      // Prefer local settings cache so enabled toggles always reach the PDF
      // (avoids stale Firestore reload / init timeout dropping columns).
      try {
        await BillReportSettingsService.instance
            .prepareForReportGeneration()
            .timeout(const Duration(seconds: 5));
        debugPrint('[BillReport] Settings ready for report');
      } catch (e) {
        debugPrint('[BillReport] Settings prepare failed, using in-memory: $e');
      }
      final visibleColumns = BillReportSettingsService.instance.visibleColumns;
      final itemColumns = BillReportTableColumns.visibleItemColumns(
        visibleColumns.map(
          (c) => (id: c.id, name: c.name, isVisible: c.isVisible),
        ),
      );
      debugPrint(
        '[BillReport] Visible columns: ${visibleColumns.map((c) => c.id).toList()}',
      );
      debugPrint(
        '[BillReport] Item columns on PDF: ${itemColumns.map((c) => c.id).toList()}',
      );

      // Product custom fields for visible custom_* columns (read-only; same as purchase reports)
      final needsCustomFields = itemColumns.any(
        (c) => BillReportCustomFields.isCustomColumnId(c.id),
      );
      final customFieldsMap = needsCustomFields
          ? await _loadProductCustomFields(bills)
          : const <String, Map<String, dynamic>>{};
      final customColumnsDef =
          ProductSettingsService.instance.activeCustomColumns;

      // Calculate totals
      int totalItems = 0;
      double totalQuantity = 0;
      double totalAmount = 0;
      double totalDiscount = 0;
      double totalTax = 0;
      double totalFinal = 0;
      double totalPaid = 0;
      double totalPending = 0;

      for (final bill in bills) {
        totalItems += bill.items.length;
        totalQuantity += bill.totalQuantity;
        totalAmount += bill.totalAmount;
        totalDiscount += bill.discountAmount;
        totalTax += bill.totalTaxAmount;
        totalFinal += bill.finalAmount;
        totalPaid += bill.paidAmount;
        totalPending += bill.pendingAmount;
      }

      debugPrint('[BillReport] Totals calculated');

      // Every isVisible settings column (except sr_no) + fixed bill meta columns.
      final headers = BillReportTableColumns.buildHeaders(
        itemColumns,
        headerFor: _getColumnHeader,
      );

      // Build table data - one row per bill item
      final data = <List<String>>[headers];
      int srNo = 0;

      for (final bill in bills) {
        // Handle bills with no items - add a single row with bill info only
        if (bill.items.isEmpty) {
          srNo++;
          final row = <String>[];
          row.add('$srNo');
          row.add(_truncate(bill.billNumber, 15));
          row.add(_dateFmt.format(bill.billDate));
          row.add(_truncate(bill.customerName ?? '-', 12));

          for (final _ in itemColumns) {
            row.add('-');
          }
          row.addAll(_billMoneyCells(bill));
          data.add(row);
          continue;
        }

        for (int itemIdx = 0; itemIdx < bill.items.length; itemIdx++) {
          srNo++;
          final item = bill.items[itemIdx];
          final productCustomFields =
              customFieldsMap[item.productId] ?? const <String, dynamic>{};
          final row = <String>[];

          // Bill-level info (only show on first item of each bill)
          if (itemIdx == 0) {
            row.add('$srNo');
            row.add(_truncate(bill.billNumber, 15));
            row.add(_dateFmt.format(bill.billDate));
            row.add(_truncate(bill.customerName ?? '-', 12));
          } else {
            row.add('$srNo');
            row.add(''); // Empty bill number for subsequent items
            row.add(''); // Empty date
            row.add(''); // Empty customer
          }

          // Item-level columns — all enabled settings columns
          for (final col in itemColumns) {
            row.add(
              _getCellValue(
                col.id,
                bill,
                item,
                productCustomFields,
                customColumnsDef,
              ),
            );
          }

          // Bill total, paid and pending (only show on first item)
          row.addAll(
            itemIdx == 0 ? _billMoneyCells(bill) : const ['', '', ''],
          );

          data.add(row);
        }
      }

      debugPrint(
        '[BillReport] Table data built: ${data.length} rows, ${headers.length} columns',
      );

      // Calculate column widths from the same item column list used for headers
      final columnWidths = _calculateColumnWidths(itemColumns);

      // Warm Devanagari (Gboard Marathi/Hindi) so Customer/Product cells are
      // PNG glyphs — Helvetica fromTextArray would print □□□.
      final filterText =
          filterDescription == null ? null : 'Filter: $filterDescription';
      final indic = await IndicPdfTable.warm(
        data,
        extraTexts: [
          'Bill Report',
          ?filterText,
        ],
        headerFontSize: 8,
        cellFontSize: 7,
        fontSizes: const [9, 10, 20],
      );

      await ReportBrandingFooter.ensureLogoLoaded();

      // Add page with table
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.all(20),
          header: (context) => ReportBrandingFooter.withTopRightMark(
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    indic.text(
                      'Bill Report',
                      style: pw.TextStyle(
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                      ),
                      asciiSafe: IndicPdfTable.pdfSafe,
                    ),
                    pw.Text(
                      _dateTimeFmt.format(now),
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                  ],
                ),
                pw.SizedBox(height: 8),
                pw.Divider(thickness: 2),
                pw.SizedBox(height: 4),
                if (filterText != null)
                  indic.text(
                    filterText,
                    style: const pw.TextStyle(fontSize: 9),
                    asciiSafe: IndicPdfTable.pdfSafe,
                  ),
                pw.SizedBox(height: 8),
              ],
            ),
          ),
          footer: (context) => ReportBrandingFooter.below(
            pw.Column(
              children: [
                pw.Divider(),
                pw.SizedBox(height: 4),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'Page ${context.pageNumber} of ${context.pagesCount}',
                      style: const pw.TextStyle(fontSize: 8),
                    ),
                    pw.Row(
                      children: [
                        pw.Text(
                          'Bills: ${bills.length}',
                          style: pw.TextStyle(
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.SizedBox(width: 12),
                        pw.Text(
                          'Items: $totalItems',
                          style: pw.TextStyle(
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.SizedBox(width: 12),
                        pw.Text(
                          'Qty: $totalQuantity',
                          style: pw.TextStyle(
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.SizedBox(width: 12),
                        pw.Text(
                          'Amount: Rs ${totalAmount.toStringAsFixed(2)}',
                          style: pw.TextStyle(
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        if (totalDiscount > 0) ...[
                          pw.SizedBox(width: 12),
                          pw.Text(
                            'Disc: -Rs ${totalDiscount.toStringAsFixed(2)}',
                            style: pw.TextStyle(
                              fontSize: 8,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ],
                        if (totalTax > 0) ...[
                          pw.SizedBox(width: 12),
                          pw.Text(
                            'Tax: Rs ${totalTax.toStringAsFixed(2)}',
                            style: pw.TextStyle(
                              fontSize: 8,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ],
                        pw.SizedBox(width: 12),
                        pw.Text(
                          'Total: Rs ${totalFinal.toStringAsFixed(2)}',
                          style: pw.TextStyle(
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                pw.SizedBox(height: 3),
                pw.Align(
                  alignment: pw.Alignment.centerRight,
                  child: pw.Text(
                    'Paid: Rs ${totalPaid.toStringAsFixed(2)}    '
                    'Pending: Rs ${totalPending.toStringAsFixed(2)}',
                    style: pw.TextStyle(
                      fontSize: 8,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          build: (context) => [
            IndicPdfTable.fromTextArray(
              cache: indic,
              headerStyle: pw.TextStyle(
                fontSize: 8,
                fontWeight: pw.FontWeight.bold,
              ),
              cellStyle: const pw.TextStyle(fontSize: 7),
              headerDecoration: pw.BoxDecoration(
                color: PdfColor.fromInt(AppTheme.grey300.toARGB32()),
              ),
              cellHeight: 20,
              columnWidths: columnWidths,
              data: data,
            ),
          ],
        ),
      );

      debugPrint('[BillReport] Page added, saving...');

      final bytes = await pdf.save();

      debugPrint('[BillReport] DONE: ${bytes.length} bytes');
      return bytes;
    } catch (e, stack) {
      debugPrint('[BillReport] ERROR in generate: $e');
      debugPrint('[BillReport] Stack: $stack');
      rethrow;
    }
  }

  // Bill-level money cells: total, paid, pending (same order as the headers).
  static List<String> _billMoneyCells(Bill bill) => [
    for (final amount in [bill.finalAmount, bill.paidAmount, bill.pendingAmount])
      'Rs.${amount.toStringAsFixed(2)}',
  ];

  // Truncate string to max length
  static String _truncate(String text, int maxLength) {
    if (text.length <= maxLength) return text;
    return '${text.substring(0, maxLength)}...';
  }

  // Load custom fields for products referenced by bill lines (read-only).
  static Future<Map<String, Map<String, dynamic>>> _loadProductCustomFields(
    List<Bill> bills,
  ) async {
    final result = <String, Map<String, dynamic>>{};
    final productIds = <String>{};
    for (final bill in bills) {
      for (final item in bill.items) {
        if (item.productId.isNotEmpty) productIds.add(item.productId);
      }
    }

    for (final productId in productIds) {
      try {
        final product = await ProductOfflineController.instance
            .getProductByServerId(productId);
        if (product != null &&
            product.customFieldsJson != null &&
            product.customFieldsJson!.isNotEmpty) {
          result[productId] =
              jsonDecode(product.customFieldsJson!) as Map<String, dynamic>;
        }
      } catch (e) {
        debugPrint(
          '[BillReport] Error loading custom fields for $productId: $e',
        );
      }
    }

    return result;
  }

  // Get column header text
  static String _getColumnHeader(String columnId, String defaultName) {
    switch (columnId) {
      case 'sr_no':
        return 'Sr';
      case 'product_name':
        return 'Product';
      case 'hsn_code':
        return 'HSN';
      case 'company':
        return 'Company';
      case 'batch_no':
        return 'Batch';
      case 'expiry':
        return 'Exp';
      case 'mrp':
        return 'MRP';
      case 'quantity':
        return 'Qty';
      case 'unit':
        return 'Unit';
      case 'rate':
        return 'Rate';
      case 'discount':
        return 'Disc%';
      case 'tax':
        return 'Tax';
      case 'amount':
        return 'Amount';
      default:
        // Custom columns — use the stored name
        return defaultName;
    }
  }

  // Get cell value for a column
  static String _getCellValue(
    String columnId,
    Bill bill,
    BillItem item,
    Map<String, dynamic> productCustomFields,
    List<CustomColumn> customColumnsDef,
  ) {
    switch (columnId) {
      case 'product_name':
        return _truncate(item.productName, 20);
      case 'hsn_code':
        return item.hsnCode ?? '-';
      case 'company':
        return _truncate(item.companyName ?? '-', 12);
      case 'batch_no':
        final b = item.batchNumber?.trim();
        return (b == null || b.isEmpty) ? '-' : _truncate(b, 12);
      case 'expiry':
        final exp = item.expiryDateTime;
        return exp == null ? '-' : PharmacyPrintColumns.formatExpiry(exp);
      case 'mrp':
        final m = PharmacyPrintColumns.formatMrp(item.mrp);
        return m.isEmpty ? '-' : m;
      case 'quantity':
        // Show qty in the selected sell unit when pack/sub-unit sale.
        final sell = item.sellUnit?.trim().toLowerCase();
        final base = item.unit?.trim().toLowerCase();
        if (sell == 'gm' && base == 'kg') {
          final g = item.quantity * 1000;
          return g == g.roundToDouble() ? '${g.toInt()}' : g.toStringAsFixed(1);
        }
        if (sell == 'ml' && base == 'ltr') {
          final m = item.quantity * 1000;
          return m == m.roundToDouble() ? '${m.toInt()}' : m.toStringAsFixed(1);
        }
        final linked = item.linkedUnitFactor;
        if (linked != null) return Qty.formatDisplay(item.quantity / linked);
        if (sell != null &&
            base != null &&
            sell.isNotEmpty &&
            sell != base &&
            sell != 'gm' &&
            sell != 'ml' &&
            item.unitsPerPack > 1) {
          final packs = item.quantity / item.unitsPerPack;
          return packs == packs.roundToDouble()
              ? '${packs.toInt()}'
              : packs.toStringAsFixed(2);
        }
        return item.quantity == item.quantity.roundToDouble()
            ? '${item.quantity.toInt()}'
            : item.quantity.toStringAsFixed(2);
      case 'unit':
        return item.displayUnit.isNotEmpty ? item.displayUnit : '-';
      case 'rate':
        // Rate in sell unit when selling packs (pack list price).
        final linkedRate = item.linkedUnitFactor;
        if (linkedRate != null) {
          return (item.sellingPrice * linkedRate).toStringAsFixed(2);
        }
        if (item.displayUnit.isNotEmpty &&
            item.unit != null &&
            item.displayUnit.toLowerCase() != item.unit!.toLowerCase() &&
            item.unitsPerPack > 1 &&
            item.sellUnit?.toLowerCase() != 'gm' &&
            item.sellUnit?.toLowerCase() != 'ml') {
          final packRate = item.sellingPrice * item.unitsPerPack;
          return packRate.toStringAsFixed(2);
        }
        return item.sellingPrice.toStringAsFixed(2);
      case 'discount':
        // Item-level discount not directly available, show bill discount
        return bill.discountPercent > 0
            ? '${bill.discountPercent.toStringAsFixed(1)}%'
            : '-';
      case 'tax':
        // Settings label: "Tax amount per item" — never show % here.
        // Prefer product-line GST; otherwise allocate bill-level tax by share.
        return _formatItemTaxAmount(bill, item);
      case 'amount':
        return item.subtotal.toStringAsFixed(2);
      default:
        if (BillReportCustomFields.isCustomColumnId(columnId)) {
          return BillReportCustomFields.resolveCell(
            columnId: columnId,
            productCustomFields: productCustomFields,
            definitions: customColumnsDef,
            dateFmt: _dateFmt,
          );
        }
        return '-';
    }
  }

  // Line tax in Rs. Matches footer [bill.totalTaxAmount] semantics.
  // Root cause of empty Tax column: code used item CGST+SGST % only; many
  // bills store tax on the bill (settings GST / other tax) with 0% on lines.
  static String _formatItemTaxAmount(Bill bill, BillItem item) {
    final lineGst = item.totalGstAmount;
    final itemsLineGst =
        bill.items.fold<double>(0, (s, i) => s + i.totalGstAmount);

    // Product-level GST present on the bill → show this line’s GST amount.
    if (itemsLineGst > 0.005) {
      return lineGst > 0.005 ? lineGst.toStringAsFixed(2) : '-';
    }

    // Bill-level tax only (settings GST / other tax; lines have 0%).
    // Allocate by line share of subtotal so column totals match the footer.
    final billTax = bill.totalTaxAmount;
    if (billTax <= 0.005) return '-';

    final itemsTotal = bill.items.fold<double>(0, (s, i) => s + i.subtotal);
    if (itemsTotal <= 0.005 || item.subtotal <= 0) return '-';

    final share = billTax * (item.subtotal / itemsTotal);
    return share > 0.005 ? share.toStringAsFixed(2) : '-';
  }

  // Calculate column widths based on item columns that appear on the PDF
  static Map<int, pw.TableColumnWidth> _calculateColumnWidths(
    List<({String id, String name})> itemColumns,
  ) {
    final widths = <int, pw.TableColumnWidth>{};

    // Fixed columns (first 4): Sr, Bill No, Date, Customer
    widths[0] = const pw.FlexColumnWidth(0.5); // Sr
    widths[1] = const pw.FlexColumnWidth(1.5); // Bill No
    widths[2] = const pw.FlexColumnWidth(1.2); // Date
    widths[3] = const pw.FlexColumnWidth(1.3); // Customer

    int colIdx = 4;
    for (final col in itemColumns) {
      widths[colIdx] = pw.FlexColumnWidth(_getColumnFlex(col.id));
      colIdx++;
    }

    // Last columns: Bill Total, Paid, Pending
    for (var i = 0; i < 3; i++) {
      widths[colIdx + i] = const pw.FlexColumnWidth(1.2);
    }

    return widths;
  }

  // Get flex value for column width (shared with Normal A4 invoice).
  static double _getColumnFlex(String columnId) =>
      BillPrintColumnWidths.flexWeight(columnId);

}
