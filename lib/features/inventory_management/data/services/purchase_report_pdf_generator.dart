import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import '../../../../core/printing/report_layout.dart';
import '../../../../core/services/purchase_report_settings_service.dart';
import '../../../../core/services/product_settings_service.dart';
import '../../../product/offline/controllers/product_offline_controller.dart';
import '../../../shop/domain/entities/shop.dart';
import '../../offline/entities/purchase_batch_entity.dart';
import '../../domain/utils/purchase_totals_math.dart';

// Fast PDF generator for Purchase Reports. Generates reports with columns based on user's Report Settings.
class PurchaseReportPdfGenerator {
  PurchaseReportPdfGenerator._();

  static final _dateFmt = DateFormat('dd MMM yyyy');

  // Generate PDF bytes directly from purchase entities. Uses PurchaseReportSettingsService to determine visible columns.
  static Future<Uint8List> generate({
    required List<PurchaseBatchEntity> purchases,
    String? filterDescription,
    Map<int, double> invoiceTotalsByBatchId = const {},
    Shop? shop,
  }) async {
    debugPrint('[PurchaseReport] START: ${purchases.length} items');
    
    try {
      // Initialize report settings and get visible columns
      await PurchaseReportSettingsService.instance.init();
      final visibleColumns = PurchaseReportSettingsService.instance.visibleColumns;
      
      debugPrint('[PurchaseReport] Visible columns: ${visibleColumns.map((c) => c.id).toList()}');

      // Load product custom fields for all products
      final customFieldsMap = await _loadProductCustomFields(purchases);
      
      // Get custom columns definition
      final customColumnsDef = ProductSettingsService.instance.activeCustomColumns;

      // Calculate totals (same PurchaseTotalsMath as Purchase TOTAL VALUE)
      double totalQty = 0, totalRemaining = 0;
      for (final p in purchases) {
        totalQty += p.quantityPurchased;
        totalRemaining += p.quantityRemaining;
      }
      final totalPurchaseAmt = PurchaseTotalsMath.sumDisplayLineTotals(
        purchases.map(
          (p) => PurchaseTotalsMath.displayLineTotal(
            quantityPurchased: p.quantityPurchased,
            purchasePrice: p.purchasePrice,
            invoiceTotalAmount: invoiceTotalsByBatchId[p.id],
          ),
        ),
      );
      
      debugPrint('[PurchaseReport] Totals calculated');

      // Build dynamic header based on visible columns
      final headers = <String>[];
      for (final col in visibleColumns) {
        headers.add(_getColumnHeader(col.id, col.name));
      }

      // Build table data
      final data = <List<String>>[];
      
      for (int i = 0; i < purchases.length; i++) {
        final p = purchases[i];
        final productCustomFields = customFieldsMap[p.productId] ?? {};
        final row = <String>[];
        
        for (final col in visibleColumns) {
          row.add(_getCellValue(
            col.id, 
            p, 
            i + 1, 
            productCustomFields, 
            customColumnsDef,
            invoiceTotalsByBatchId[p.id],
          ));
        }
        
        data.add(row);
      }
      
      debugPrint('[PurchaseReport] Table data built: ${data.length} rows, ${headers.length} columns');

      // Calculate column widths based on visible columns
      final columnWidths = _calculateColumnWidths(visibleColumns);
      final totalByColumn = {
        'quantity': ReportLayout.quantity(totalQty),
        'stock': ReportLayout.quantity(totalRemaining),
        'total': ReportLayout.money(totalPurchaseAmt),
      };

      final bytes = await ReportLayout.tableReport(
        title: 'Purchase Report',
        description: filterDescription,
        shop: shop,
        headers: headers,
        rows: data,
        flex: columnWidths,
        stats: [
          ReportStat('Entries', '${purchases.length}'),
          ReportStat('Quantity', ReportLayout.quantity(totalQty)),
          ReportStat('In Stock Now', ReportLayout.quantity(totalRemaining)),
          ReportStat('Total Purchase', ReportLayout.rupees(totalPurchaseAmt)),
        ],
        totals: {
          for (final (i, col) in visibleColumns.indexed)
            i: ?totalByColumn[col.id],
        },
      );

      debugPrint('[PurchaseReport] DONE: ${bytes.length} bytes');
      return bytes;
      
    } catch (e, stack) {
      debugPrint('[PurchaseReport] ERROR in generate: $e');
      debugPrint('[PurchaseReport] Stack: $stack');
      rethrow;
    }
  }

  // Load custom fields for all products in purchases
  static Future<Map<String, Map<String, dynamic>>> _loadProductCustomFields(
    List<PurchaseBatchEntity> purchases,
  ) async {
    final result = <String, Map<String, dynamic>>{};
    final productIds = purchases.map((p) => p.productId).toSet();
    
    for (final productId in productIds) {
      try {
        final product = await ProductOfflineController.instance
            .getProductByServerId(productId);
        if (product != null && 
            product.customFieldsJson != null && 
            product.customFieldsJson!.isNotEmpty) {
          result[productId] = jsonDecode(product.customFieldsJson!) 
              as Map<String, dynamic>;
        }
      } catch (e) {
        debugPrint('[PurchaseReport] Error loading custom fields for $productId: $e');
      }
    }
    
    return result;
  }

  // Get column header text
  static String _getColumnHeader(String columnId, String defaultName) {
    switch (columnId) {
      case 'sr_no': return 'Sr';
      case 'product_name': return 'Product';
      case 'hsn_code': return 'HSN';
      case 'company': return 'Company';
      case 'supplier': return 'Supplier';
      case 'purchase_date': return 'Date';
      case 'quantity': return 'Qty';
      case 'stock': return 'Stock';
      case 'purchase_price': return 'Price';
      case 'selling_price': return 'Sale Price';
      case 'total': return 'Total';
      case 'unit': return 'Unit';
      case 'production_date': return 'Prod. Date';
      case 'expiry_date': return 'Expiry';
      case 'warranty': return 'Warranty';
      case 'notes': return 'Notes';
      default:
        // Custom columns - use the name
        if (columnId.startsWith('custom_')) {
          return defaultName;
        }
        return defaultName;
    }
  }

  // Get cell value for a column
  static String _getCellValue(
    String columnId,
    PurchaseBatchEntity p,
    int index,
    Map<String, dynamic> customFields,
    List<CustomColumn> customColumnsDef,
    double? invoiceTotalAmount,
  ) {
    switch (columnId) {
      case 'sr_no':
        return '$index';
      case 'product_name':
        return ReportLayout.clip(p.productName, indic: 20);
      case 'hsn_code':
        return '-'; // HSN lookup can be added later
      case 'company':
        return ReportLayout.clip(p.companyName, indic: 15);
      case 'supplier':
        return ReportLayout.clip(p.supplierName ?? '-', indic: 12);
      case 'purchase_date':
        return _dateFmt.format(p.purchaseDate);
      case 'quantity':
        return '${p.quantityPurchased}';
      case 'stock':
        return '${p.quantityRemaining}';
      case 'purchase_price':
        return PurchaseTotalsMath.displayUnitPrice(
          quantityPurchased: p.quantityPurchased,
          purchasePrice: p.purchasePrice,
          invoiceTotalAmount: invoiceTotalAmount,
        ).toStringAsFixed(2);
      case 'selling_price':
        return p.sellingPrice.toStringAsFixed(2);
      case 'total':
        return PurchaseTotalsMath.displayLineTotal(
          quantityPurchased: p.quantityPurchased,
          purchasePrice: p.purchasePrice,
          invoiceTotalAmount: invoiceTotalAmount,
        ).toStringAsFixed(2);
      case 'unit':
        return p.unit;
      case 'production_date':
        return p.productionDate != null 
            ? _dateFmt.format(p.productionDate!) 
            : '-';
      case 'expiry_date':
        return p.expiryDate != null 
            ? _dateFmt.format(p.expiryDate!) 
            : '-';
      case 'warranty':
        return p.warrantyMonths != null && p.warrantyMonths! > 0
            ? '${p.warrantyMonths}m'
            : '-';
      case 'notes':
        return ReportLayout.clip(p.notes ?? '-', indic: 20);
      default:
        // Handle custom columns
        if (columnId.startsWith('custom_')) {
          final customId = columnId.replaceFirst('custom_', '');
          final value = customFields[customId];
          if (value == null) return '-';
          
          // Find the column definition to format properly
          final colDef = customColumnsDef.firstWhere(
            (c) => c.id == customId,
            orElse: () => CustomColumn(
              id: customId, 
              name: '', 
              type: CustomColumnType.text,
            ),
          );
          
          return _formatCustomValue(value, colDef.type);
        }
        return '-';
    }
  }

  // Format custom field value based on type
  static String _formatCustomValue(dynamic value, CustomColumnType type) {
    if (value == null) return '-';
    
    switch (type) {
      case CustomColumnType.date:
        try {
          final date = DateTime.parse(value.toString());
          return _dateFmt.format(date);
        } catch (_) {
          return value.toString();
        }
      case CustomColumnType.boolean:
        return value == true || value == 'true' ? 'Yes' : 'No';
      case CustomColumnType.decimal:
        final num = double.tryParse(value.toString());
        return num?.toStringAsFixed(2) ?? value.toString();
      default:
        final str = value.toString();
        return str.length > 15 ? '${str.substring(0, 15)}...' : str;
    }
  }

  // Calculate column widths based on visible columns
  static Map<int, double> _calculateColumnWidths(
    List<ReportColumn> visibleColumns,
  ) {
    final widths = <int, double>{};
    
    for (int i = 0; i < visibleColumns.length; i++) {
      final col = visibleColumns[i];
      widths[i] = _getColumnFlex(col.id);
    }
    
    return widths;
  }

  // Get flex value for column width
  static double _getColumnFlex(String columnId) {
    switch (columnId) {
      case 'sr_no': return 0.5;
      case 'product_name': return 2.5;
      case 'hsn_code': return 1.0;
      case 'company': return 1.5;
      case 'supplier': return 1.5;
      case 'purchase_date': return 1.2;
      case 'quantity': return 0.7;
      case 'stock': return 0.7;
      case 'purchase_price': return 1.0;
      case 'selling_price': return 1.0;
      case 'total': return 1.2;
      case 'unit': return 0.7;
      case 'production_date': return 1.2;
      case 'expiry_date': return 1.2;
      case 'warranty': return 0.8;
      case 'notes': return 2.0;
      default: return 1.2; // Custom columns
    }
  }

}
