import 'dart:async';
import 'package:flutter/material.dart';
import 'package:barcode/barcode.dart';
import '../../features/billing/domain/utils/billing_stock_availability.dart';
import '../../features/product/offline/controllers/product_offline_controller.dart';
import '../../features/product/offline/entities/product_entity.dart';
import '../../features/inventory_management/offline/controllers/purchase_batch_offline_controller.dart';
import '../../features/inventory_management/offline/entities/purchase_batch_entity.dart';

// Barcode types supported for generation
enum BarcodeFormat {
  ean13('EAN13', 'EAN-13 - 13 digits'),
  ean8('EAN8', 'EAN-8 - 8 digits'),
  upcA('UPCA', 'UPC-A - 12 digits'),
  code128('CODE128', 'Code 128 - Alphanumeric'),
  code39('CODE39', 'Code 39 - Alphanumeric'),
  qrCode('QRCODE', 'QR Code - Any data');

  final String code;
  final String displayName;
  const BarcodeFormat(this.code, this.displayName);
}

// Data model for barcode content
class BarcodeData {
  final String code;
  final String productId;
  final String productName;
  final String? batchId;
  final String? companyName;
  final double? price;
  final DateTime? expiryDate;
  final DateTime generatedAt;

  BarcodeData({
    required this.code,
    required this.productId,
    required this.productName,
    this.batchId,
    this.companyName,
    this.price,
    this.expiryDate,
    DateTime? generatedAt,
  }) : generatedAt = generatedAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'code': code,
    'productId': productId,
    'productName': productName,
    'batchId': batchId,
    'companyName': companyName,
    'price': price,
    'expiryDate': expiryDate?.toIso8601String(),
    'generatedAt': generatedAt.toIso8601String(),
  };

  factory BarcodeData.fromJson(Map<String, dynamic> json) => BarcodeData(
    code: json['code'] as String,
    productId: json['productId'] as String,
    productName: json['productName'] as String,
    batchId: json['batchId'] as String?,
    companyName: json['companyName'] as String?,
    price: (json['price'] as num?)?.toDouble(),
    expiryDate: json['expiryDate'] != null
        ? DateTime.parse(json['expiryDate'] as String)
        : null,
    generatedAt: json['generatedAt'] != null
        ? DateTime.parse(json['generatedAt'] as String)
        : DateTime.now(),
  );
}

// Result of barcode lookup for fast billing
class BarcodeLookupResult {
  final bool found;
  final ProductEntity? product;
  final PurchaseBatchEntity? batch;
  final String? errorMessage;

  BarcodeLookupResult({
    required this.found,
    this.product,
    this.batch,
    this.errorMessage,
  });

  factory BarcodeLookupResult.notFound(String code) => BarcodeLookupResult(
    found: false,
    errorMessage: 'No product found for barcode: $code',
  );

  factory BarcodeLookupResult.success({
    required ProductEntity product,
    PurchaseBatchEntity? batch,
  }) => BarcodeLookupResult(found: true, product: product, batch: batch);
}

// Barcode Service - Common logic for barcode generation and lookup Used for fast billing and inventory management
class BarcodeService {
  static BarcodeService? _instance;

  BarcodeService._();

  // Get the singleton instance
  static BarcodeService get instance {
    _instance ??= BarcodeService._();
    return _instance!;
  }

  // ==================== BARCODE GENERATION ====================

  // Generate a unique barcode for a product Uses format: PROD-{productId}-{timestamp}
  String generateProductBarcode(String productId) {
    final timestamp = DateTime.now().millisecondsSinceEpoch.toString();
    // Take last 8 digits of timestamp to keep it short
    final shortTimestamp = timestamp.substring(timestamp.length - 8);
    return 'P${productId.substring(0, productId.length.clamp(0, 6))}$shortTimestamp';
  }

  // Generate a unique barcode for a batch Uses format: BATCH-{batchId}-{timestamp}
  String generateBatchBarcode(String batchId) {
    final timestamp = DateTime.now().millisecondsSinceEpoch.toString();
    final shortTimestamp = timestamp.substring(timestamp.length - 8);
    return 'B${batchId.substring(0, batchId.length.clamp(0, 6))}$shortTimestamp';
  }

  // Generate a custom barcode based on product info Creates a readable code: IndexNo-CompanyCode-ProductCode
  String generateCustomBarcode({
    required int productIndexNo,
    String? companyCode,
    int? batchNo,
  }) {
    final parts = <String>[];
    parts.add(productIndexNo.toString().padLeft(4, '0'));
    if (companyCode != null && companyCode.isNotEmpty) {
      // Take first 3 chars of company
      parts.add(
        companyCode.substring(0, companyCode.length.clamp(0, 3)).toUpperCase(),
      );
    }
    if (batchNo != null) {
      parts.add(batchNo.toString().padLeft(3, '0'));
    }
    return parts.join('-');
  }

  // Generate EAN-13 compatible barcode (13 digits with check digit) Includes batch information when available
  String generateEAN13({
    required int productIndexNo,
    int? batchNo,
    int prefixCode = 200, // 200-299 is for internal use
  }) {
    // Format: PPP-BB-NNNNNNN-C (total 13 digits) PPP = prefix (200-299 for internal use) - 3 digits BB = batch number (00-99, 00 if no batch) - 2 digits NNNNNNN = product index no (pa...

    final batchPart = (batchNo ?? 0).clamp(0, 99).toString().padLeft(2, '0');
    final productPart = (productIndexNo % 10000000).toString().padLeft(7, '0');
    final base = '$prefixCode$batchPart$productPart';

    // Safety check - ensure exactly 12 digits
    if (base.length != 12) {
      // Fallback: truncate or pad to 12 digits
      final safeBase = base
          .padLeft(12, '0')
          .substring(base.length > 12 ? base.length - 12 : 0);
      final checkDigit = _calculateEAN13CheckDigit(safeBase);
      return '$safeBase$checkDigit';
    }

    final checkDigit = _calculateEAN13CheckDigit(base);
    return '$base$checkDigit';
  }

  // Calculate EAN-13 check digit
  int _calculateEAN13CheckDigit(String code12) {
    if (code12.length < 12) return 0;
    int sum = 0;
    for (int i = 0; i < 12; i++) {
      final digit = int.tryParse(code12[i]) ?? 0;
      sum += (i % 2 == 0) ? digit : digit * 3;
    }
    return (10 - (sum % 10)) % 10;
  }

  // Generate EAN-8 compatible barcode (8 digits with check digit)
  String generateEAN8({
    required int productIndexNo,
    int prefixCode = 20, // 2-digit prefix for internal use
  }) {
    // Format: PP-NNNNN-C (total 8 digits) PP = prefix (20-29 for internal use) - 2 digits NNNNN = product index no (padded to 5 digits) - 5 digits C = check digit - 1 digit Total: 2 +...

    final productPart = (productIndexNo % 100000).toString().padLeft(5, '0');
    final base = '$prefixCode$productPart';

    // Safety check - ensure exactly 7 digits
    if (base.length != 7) {
      final safeBase = base
          .padLeft(7, '0')
          .substring(base.length > 7 ? base.length - 7 : 0);
      final checkDigit = _calculateEAN8CheckDigit(safeBase);
      return '$safeBase$checkDigit';
    }

    final checkDigit = _calculateEAN8CheckDigit(base);
    return '$base$checkDigit';
  }

  // Calculate EAN-8 check digit
  int _calculateEAN8CheckDigit(String code7) {
    if (code7.length < 7) return 0;
    int sum = 0;
    for (int i = 0; i < 7; i++) {
      final digit = int.tryParse(code7[i]) ?? 0;
      sum += (i % 2 == 0) ? digit * 3 : digit;
    }
    return (10 - (sum % 10)) % 10;
  }

  // Generate UPC-A compatible barcode (12 digits with check digit) Includes batch information when available
  String generateUPCA({
    required int productIndexNo,
    int? batchNo,
    int prefixCode = 0, // Number system digit (0 for regular UPC)
  }) {
    // Format: P-MMMMM-NNNNN-C (total 12 digits) P = number system (0-9) - 1 digit MMMMM = manufacturer code (include batch info) - 5 digits NNNNN = product code - 5 digits C = check d...

    final batchPart = (batchNo ?? 0).clamp(0, 99999).toString().padLeft(5, '0');
    final productPart = (productIndexNo % 100000).toString().padLeft(5, '0');
    final base = '$prefixCode$batchPart$productPart';

    // Safety check - ensure exactly 11 digits
    if (base.length != 11) {
      final safeBase = base
          .padLeft(11, '0')
          .substring(base.length > 11 ? base.length - 11 : 0);
      final checkDigit = _calculateUPCACheckDigit(safeBase);
      return '$safeBase$checkDigit';
    }

    final checkDigit = _calculateUPCACheckDigit(base);
    return '$base$checkDigit';
  }

  // Calculate UPC-A check digit
  int _calculateUPCACheckDigit(String code11) {
    if (code11.length < 11) return 0;
    int sum = 0;
    for (int i = 0; i < 11; i++) {
      final digit = int.tryParse(code11[i]) ?? 0;
      sum += (i % 2 == 0) ? digit * 3 : digit;
    }
    return (10 - (sum % 10)) % 10;
  }

  // Generate QR Code data string with product and batch info
  String generateQRData({
    required String productId,
    required String productName,
    int? batchNo,
    double? price,
  }) {
    final parts = <String>[
      'P:$productId',
      'N:${productName.length > 20 ? productName.substring(0, 20) : productName}',
    ];
    if (batchNo != null) {
      parts.add('B:$batchNo');
    }
    if (price != null) {
      parts.add('R:${price.toStringAsFixed(2)}');
    }
    return parts.join('|');
  }

  // Get the barcode renderer for a given format
  Barcode getBarcodeRenderer(BarcodeFormat format) {
    switch (format) {
      case BarcodeFormat.code128:
        return Barcode.code128();
      case BarcodeFormat.code39:
        return Barcode.code39();
      case BarcodeFormat.ean13:
        return Barcode.ean13();
      case BarcodeFormat.ean8:
        return Barcode.ean8();
      case BarcodeFormat.upcA:
        return Barcode.upcA();
      case BarcodeFormat.qrCode:
        return Barcode.qrCode();
    }
  }

  // Generate SVG string for barcode
  String generateBarcodeSvg({
    required String data,
    BarcodeFormat format = BarcodeFormat.code128,
    double width = 200,
    double height = 80,
  }) {
    final barcode = getBarcodeRenderer(format);
    return barcode.toSvg(
      data,
      width: width,
      height: height,
      drawText: true,
      fontHeight: 14,
    );
  }

  // Validate barcode data for format
  bool validateBarcodeData(String data, BarcodeFormat format) {
    try {
      final barcode = getBarcodeRenderer(format);
      barcode.verify(data);
      return true;
    } catch (e) {
      return false;
    }
  }

  // Get valid characters info for barcode format
  String getFormatInfo(BarcodeFormat format) {
    switch (format) {
      case BarcodeFormat.code128:
        return 'Supports all ASCII characters (0-127)';
      case BarcodeFormat.code39:
        return 'Supports A-Z, 0-9, and special characters: - . \$ / + % space';
      case BarcodeFormat.ean13:
        return 'Exactly 12 digits (13th is check digit)';
      case BarcodeFormat.ean8:
        return 'Exactly 7 digits (8th is check digit)';
      case BarcodeFormat.upcA:
        return 'Exactly 11 digits (12th is check digit)';
      case BarcodeFormat.qrCode:
        return 'Supports any text, numbers, or special characters';
    }
  }

  // ==================== BARCODE LOOKUP (FOR FAST BILLING) ====================

  // Look up product by barcode - primary method for fast billing Supports: - Direct barcode field match - EAN-13 format (200BBNNNNNNC) - extracts product index - EAN-8 format (20NNN...
  Future<BarcodeLookupResult> lookupByBarcode(String barcode) async {
    final code = barcode.trim();
    if (code.isEmpty) {
      return BarcodeLookupResult(
        found: false,
        errorMessage: 'Barcode is empty',
      );
    }

    try {
      // First try exact / case-insensitive manufacturer or assigned barcode match
      var product = await ProductOfflineController.instance.getProductByBarcode(
        code,
      );

      // Common USB-scanner / packaging variants (UPC-A <-> EAN-13 padding)
      if (product == null) {
        for (final variant in _barcodeLookupVariants(code)) {
          product = await ProductOfflineController.instance.getProductByBarcode(
            variant,
          );
          if (product != null) break;
        }
      }

      if (product != null) {
        return await _buildLookupResult(product);
      }

      // Try to parse barcode and extract product index number
      final parsedResult = _parseGeneratedBarcode(code);
      if (parsedResult != null) {
        final indexNo = parsedResult['indexNo'] as int;
        final batchNo = parsedResult['batchNo'] as int?;

        product = await ProductOfflineController.instance.getProductByIndexNo(
          indexNo,
        );

        if (product != null) {
          // Try to get the specific batch if batch number was in barcode
          PurchaseBatchEntity? batch;
          final batches = await PurchaseBatchOfflineController.instance
              .getBatchesByProductId(
                product.serverId ?? product.id.toString(),
                onlyWithStock: true,
              );

          if (batchNo != null && batchNo > 0 && batches.length >= batchNo) {
            batch = batches[batchNo - 1];
          } else if (batches.isNotEmpty) {
            batch = batches.first;
          }

          return BarcodeLookupResult.success(product: product, batch: batch);
        }
      }

      // If barcode starts with 'B', it might be a batch-specific barcode
      if (code.startsWith('B') && code.length > 9) {
        // Try to parse batch ID from barcode Format: B{batchId}{timestamp} - timestamp is 8 chars
        final batchIdPart = code.substring(1, code.length - 8);
        final batches = await PurchaseBatchOfflineController.instance
            .getAllBatches(includeConsumed: false);

        for (final batch in batches) {
          final batchId = batch.serverId ?? batch.id.toString();
          if (batchId.startsWith(batchIdPart) ||
              batchId.endsWith(batchIdPart)) {
            // Find the product for this batch
            final prod = await ProductOfflineController.instance
                .getProductByServerId(batch.productId);
            if (prod != null) {
              return BarcodeLookupResult.success(product: prod, batch: batch);
            }
          }
        }
      }

      // If barcode starts with 'P', it might be a product-specific barcode
      if (code.startsWith('P') && code.length > 9) {
        // Format: P{productIdPart}{timestamp} - timestamp is 8 chars
        final productIdPart = code.substring(1, code.length - 8);
        final products = await ProductOfflineController.instance
            .getAllProducts();

        for (final prod in products) {
          final prodId = prod.serverId ?? prod.id.toString();
          if (prodId.contains(productIdPart)) {
            return await _buildLookupResult(prod);
          }
        }
      }

      // Try Code128 - could be any alphanumeric string matching product name/code
      if (code.length >= 3) {
        final products = await ProductOfflineController.instance.searchProducts(
          code,
        );
        if (products.isNotEmpty) {
          return await _buildLookupResult(products.first);
        }
      }

      return BarcodeLookupResult.notFound(code);
    } catch (e) {
      return BarcodeLookupResult(
        found: false,
        errorMessage: 'Error looking up barcode: $e',
      );
    }
  }

  // Build lookup result with batch info
  Future<BarcodeLookupResult> _buildLookupResult(ProductEntity product) async {
    final batches = await PurchaseBatchOfflineController.instance
        .getBatchesByProductId(
          product.serverId ?? product.id.toString(),
          onlyWithStock: true,
        );

    return BarcodeLookupResult.success(
      product: product,
      batch: batches.isNotEmpty ? batches.first : null,
    );
  }

  // USB scanners and printed labels sometimes differ by a leading zero (UPC-A vs EAN-13).
  Iterable<String> _barcodeLookupVariants(String code) sync* {
    if (!RegExp(r'^\d+$').hasMatch(code)) return;
    if (code.length == 12) {
      yield '0$code';
    }
    if (code.length == 13 && code.startsWith('0')) {
      yield code.substring(1);
    }
  }

  // Parse generated barcode to extract product index and batch number Returns null if barcode format is not recognized
  Map<String, dynamic>? _parseGeneratedBarcode(String barcode) {
    // Remove any whitespace
    final code = barcode.trim();

    // Only process numeric barcodes for EAN/UPC
    if (code.isEmpty) return null;
    final isNumeric = RegExp(r'^\d+$').hasMatch(code);

    if (isNumeric) {
      // EAN-13: 13 digits, format PPP-BB-NNNNNNN-C Our generated EAN-13 uses prefix 200-299
      if (code.length == 13 && code.startsWith('20')) {
        // Format: PPP(3) + BB(2) + NNNNNNN(7) + C(1)
        final batchStr = code.substring(3, 5);
        final indexStr = code.substring(5, 12);
        final batchNo = int.tryParse(batchStr);
        final indexNo = int.tryParse(indexStr);
        if (indexNo != null) {
          return {'format': 'EAN-13', 'indexNo': indexNo, 'batchNo': batchNo};
        }
      }

      // EAN-8: 8 digits, format PP-NNNNN-C Our generated EAN-8 uses prefix 20-29
      if (code.length == 8 && code.startsWith('2')) {
        // Format: PP(2) + NNNNN(5) + C(1)
        final indexStr = code.substring(2, 7);
        final indexNo = int.tryParse(indexStr);
        if (indexNo != null) {
          return {'format': 'EAN-8', 'indexNo': indexNo, 'batchNo': null};
        }
      }

      // UPC-A: 12 digits, format P-BBBBB-NNNNN-C Our generated UPC-A uses prefix 0
      if (code.length == 12 && code.startsWith('0')) {
        // Format: P(1) + BBBBB(5) + NNNNN(5) + C(1)
        final batchStr = code.substring(1, 6);
        final indexStr = code.substring(6, 11);
        final batchNo = int.tryParse(batchStr);
        final indexNo = int.tryParse(indexStr);
        if (indexNo != null) {
          return {'format': 'UPC-A', 'indexNo': indexNo, 'batchNo': batchNo};
        }
      }
    }

    return null;
  }

  // Scan and add to bill - convenience method for billing Returns null if not found, otherwise returns product data for billing
  Future<Map<String, dynamic>?> scanForBilling(String barcode) async {
    final result = await lookupByBarcode(barcode);

    if (!result.found || result.product == null) {
      return null;
    }

    final product = result.product!;
    final batch = result.batch;
    // Keep historical productId form for bill/FIFO keys; stock uses alias-aware lookup.
    final productKey = product.serverId ?? product.id.toString();

    double availableStock;
    if (batch != null) {
      availableStock = batch.quantityRemaining;
    } else {
      final batches = await PurchaseBatchOfflineController.instance
          .getBatchesByProductId(productKey, onlyWithStock: true);
      availableStock = resolveEffectiveSaleStock(
        productId: productKey,
        productCurrentStock: product.currentStock,
        productName: product.name,
        productCompanyName: product.companyName,
        batches: batches.map(
          (b) => BillingStockBatch(
            productId: b.productId,
            productName: b.productName,
            companyName: b.companyName,
            quantityRemaining: b.quantityRemaining,
          ),
        ),
      );
    }

    return {
      'productId': productKey,
      'productName': product.name,
      'companyName': product.companyName,
      'unitPrice': batch?.sellingPrice ?? product.salesPrice,
      'purchasePrice': batch?.purchasePrice ?? product.purchasePrice,
      'batchId': batch?.serverId ?? batch?.id.toString(),
      'availableStock': availableStock,
      'unit': product.unit ?? 'pcs',
      'cgst': product.cgstPercent,
      'sgst': product.sgstPercent,
      'hsnCode': product.hsnCode,
    };
  }

  // ==================== BARCODE ASSIGNMENT ====================

  // Assign barcode to product
  Future<bool> assignBarcodeToProduct(String productId, String barcode) async {
    try {
      // Find product by server ID first
      var product = await ProductOfflineController.instance
          .getProductByServerId(productId);

      if (product == null) {
        // Try parsing as local ID
        final localId = int.tryParse(productId);
        if (localId != null) {
          product = await ProductOfflineController.instance.getProductById(
            localId,
          );
        }
      }

      if (product == null) {
        return false;
      }

      // Check if barcode is already assigned to another product
      final existing = await ProductOfflineController.instance
          .getProductByBarcode(barcode);
      if (existing != null && existing.id != product.id) {
        return false; // Barcode already in use
      }

      // Update product with barcode
      await ProductOfflineController.instance.updateProduct(
        id: product.id,
        barcode: barcode,
      );

      return true;
    } catch (e) {
      debugPrint('[BarcodeService] Error assigning barcode: $e');
      return false;
    }
  }

  // Check if barcode is available (not assigned to any product)
  Future<bool> isBarcodeAvailable(String barcode) async {
    final existing = await ProductOfflineController.instance
        .getProductByBarcode(barcode);
    return existing == null;
  }
}
