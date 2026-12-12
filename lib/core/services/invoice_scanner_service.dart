import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import 'invoice_ocr/invoice_text_parser.dart';
import 'invoice_ocr/on_device_invoice_ocr.dart';

// Model representing a scanned invoice item
class ScannedInvoiceItem {
  String productName;
  String? companyName;
  double quantity;
  double purchasePrice;
  double? salesPrice;
  String? unit;
  String? hsnCode;
  DateTime? productionDate;
  DateTime? expiryDate;
  double? cgstPercent;
  double? sgstPercent;
  String? batchNumber;
  bool isSelected;
  String? matchedProductId;

  /// Unrecognized labeled columns from the bill (display label → value).
  Map<String, String> extraFields;

  ScannedInvoiceItem({
    required this.productName,
    this.companyName,
    required this.quantity,
    required this.purchasePrice,
    this.salesPrice,
    this.unit,
    this.hsnCode,
    this.productionDate,
    this.expiryDate,
    this.cgstPercent,
    this.sgstPercent,
    this.batchNumber,
    this.isSelected = true,
    this.matchedProductId,
    Map<String, String>? extraFields,
  }) : extraFields = extraFields ?? {};

  factory ScannedInvoiceItem.fromJson(Map<String, dynamic> json) {
    final extras = <String, String>{};
    final rawExtras = json['extraFields'];
    if (rawExtras is Map) {
      rawExtras.forEach((k, v) {
        if (k != null && v != null) {
          extras[k.toString()] = v.toString();
        }
      });
    }

    return ScannedInvoiceItem(
      productName: json['productName'] ?? json['name'] ?? 'Unknown',
      companyName: json['companyName'] ?? json['company'] ?? json['brand'],
      quantity: parseDoubleSafe(json['quantity'] ?? json['qty']),
      purchasePrice: parseDoubleSafe(
        json['purchasePrice'] ??
            json['price'] ??
            json['rate'] ??
            json['unitPrice'],
      ),
      salesPrice:
          json['salesPrice'] != null ||
              json['mrp'] != null ||
              json['sellingPrice'] != null
          ? parseDoubleSafe(
              json['salesPrice'] ?? json['mrp'] ?? json['sellingPrice'],
            )
          : null,
      unit: json['unit'] ?? json['uom'],
      hsnCode: json['hsnCode'] ?? json['hsn'],
      productionDate: parseDateSafe(
        json['productionDate'] ?? json['mfgDate'] ?? json['manufacturingDate'],
      ),
      expiryDate: parseDateSafe(
        json['expiryDate'] ?? json['expDate'] ?? json['expiry'],
      ),
      cgstPercent: json['cgstPercent'] != null || json['cgst'] != null
          ? parseDoubleSafe(json['cgstPercent'] ?? json['cgst'])
          : null,
      sgstPercent: json['sgstPercent'] != null || json['sgst'] != null
          ? parseDoubleSafe(json['sgstPercent'] ?? json['sgst'])
          : null,
      batchNumber: json['batchNumber'] ?? json['batch'] ?? json['lotNumber'],
      extraFields: extras,
    );
  }

  Map<String, dynamic> toJson() => {
    'productName': productName,
    'companyName': companyName,
    'quantity': quantity,
    'purchasePrice': purchasePrice,
    'salesPrice': salesPrice,
    'unit': unit,
    'hsnCode': hsnCode,
    'productionDate': productionDate?.toIso8601String(),
    'expiryDate': expiryDate?.toIso8601String(),
    'cgstPercent': cgstPercent,
    'sgstPercent': sgstPercent,
    'batchNumber': batchNumber,
    'isSelected': isSelected,
    'matchedProductId': matchedProductId,
    'extraFields': extraFields,
  };

  static double parseDoubleSafe(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) {
      final cleaned = value.replaceAll(RegExp(r'[^\d.]'), '');
      return double.tryParse(cleaned) ?? 0.0;
    }
    return 0.0;
  }

  static DateTime? parseDateSafe(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) {
      try {
        final parsed = DateTime.tryParse(value);
        if (parsed != null) return parsed;

        final formats = [
          RegExp(r'(\d{2})/(\d{2})/(\d{4})'),
          RegExp(r'(\d{2})-(\d{2})-(\d{4})'),
          RegExp(r'(\d{4})/(\d{2})/(\d{2})'),
          RegExp(r'(\d{4})-(\d{2})-(\d{2})'),
          RegExp(r'(\d{2})/(\d{2})/(\d{2})'),
        ];

        for (final format in formats) {
          final match = format.firstMatch(value);
          if (match != null) {
            final groups = match.groups([1, 2, 3]);
            if (groups.every((g) => g != null)) {
              int year, month, day;
              if (groups[0]!.length == 4) {
                year = int.parse(groups[0]!);
                month = int.parse(groups[1]!);
                day = int.parse(groups[2]!);
              } else {
                day = int.parse(groups[0]!);
                month = int.parse(groups[1]!);
                year = int.parse(groups[2]!);
                if (year < 100) year += 2000;
              }
              return DateTime(year, month, day);
            }
          }
        }
      } catch (_) {}
    }
    return null;
  }

  ScannedInvoiceItem copyWith({
    String? productName,
    String? companyName,
    double? quantity,
    double? purchasePrice,
    double? salesPrice,
    String? unit,
    String? hsnCode,
    DateTime? productionDate,
    DateTime? expiryDate,
    double? cgstPercent,
    double? sgstPercent,
    String? batchNumber,
    bool? isSelected,
    String? matchedProductId,
    Map<String, String>? extraFields,
  }) {
    return ScannedInvoiceItem(
      productName: productName ?? this.productName,
      companyName: companyName ?? this.companyName,
      quantity: quantity ?? this.quantity,
      purchasePrice: purchasePrice ?? this.purchasePrice,
      salesPrice: salesPrice ?? this.salesPrice,
      unit: unit ?? this.unit,
      hsnCode: hsnCode ?? this.hsnCode,
      productionDate: productionDate ?? this.productionDate,
      expiryDate: expiryDate ?? this.expiryDate,
      cgstPercent: cgstPercent ?? this.cgstPercent,
      sgstPercent: sgstPercent ?? this.sgstPercent,
      batchNumber: batchNumber ?? this.batchNumber,
      isSelected: isSelected ?? this.isSelected,
      matchedProductId: matchedProductId ?? this.matchedProductId,
      extraFields: extraFields ?? Map<String, String>.from(this.extraFields),
    );
  }
}

// Model representing scanned invoice metadata
class ScannedInvoiceData {
  String? invoiceNumber;
  DateTime? invoiceDate;
  String? supplierName;
  String? supplierContact;
  String? supplierAddress;
  double? totalAmount;
  double? taxAmount;
  double? discountAmount;
  List<ScannedInvoiceItem> items;
  Uint8List? imageBytes;

  /// Invoice-level unrecognized labeled fields.
  Map<String, String> extraFields;

  ScannedInvoiceData({
    this.invoiceNumber,
    this.invoiceDate,
    this.supplierName,
    this.supplierContact,
    this.supplierAddress,
    this.totalAmount,
    this.taxAmount,
    this.discountAmount,
    required this.items,
    this.imageBytes,
    Map<String, String>? extraFields,
  }) : extraFields = extraFields ?? {};

  factory ScannedInvoiceData.fromJson(Map<String, dynamic> json) {
    final itemsList = json['items'] as List<dynamic>? ?? [];
    final extras = <String, String>{};
    final rawExtras = json['extraFields'];
    if (rawExtras is Map) {
      rawExtras.forEach((k, v) {
        if (k != null && v != null) {
          extras[k.toString()] = v.toString();
        }
      });
    }
    return ScannedInvoiceData(
      invoiceNumber:
          json['invoiceNumber'] ?? json['billNumber'] ?? json['receiptNumber'],
      invoiceDate: ScannedInvoiceItem.parseDateSafe(
        json['invoiceDate'] ?? json['date'] ?? json['billDate'],
      ),
      supplierName: json['supplierName'] ?? json['vendor'] ?? json['seller'],
      supplierContact:
          json['supplierContact'] ?? json['contact'] ?? json['phone'],
      supplierAddress: json['supplierAddress'] ?? json['address'],
      totalAmount:
          json['totalAmount'] != null ||
              json['total'] != null ||
              json['grandTotal'] != null
          ? ScannedInvoiceItem.parseDoubleSafe(
              json['totalAmount'] ?? json['total'] ?? json['grandTotal'],
            )
          : null,
      taxAmount:
          json['taxAmount'] != null ||
              json['tax'] != null ||
              json['gst'] != null
          ? ScannedInvoiceItem.parseDoubleSafe(
              json['taxAmount'] ?? json['tax'] ?? json['gst'],
            )
          : null,
      discountAmount: json['discountAmount'] != null || json['discount'] != null
          ? ScannedInvoiceItem.parseDoubleSafe(
              json['discountAmount'] ?? json['discount'],
            )
          : null,
      items: itemsList
          .map(
            (item) => ScannedInvoiceItem.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
      extraFields: extras,
    );
  }
}

// Result of invoice scanning operation
class InvoiceScanResult {
  final bool success;
  final ScannedInvoiceData? data;
  final String? errorMessage;
  final String? rawResponse;

  InvoiceScanResult({
    required this.success,
    this.data,
    this.errorMessage,
    this.rawResponse,
  });

  factory InvoiceScanResult.error(String message) {
    return InvoiceScanResult(success: false, errorMessage: message);
  }

  factory InvoiceScanResult.success(
    ScannedInvoiceData data, {
    String? rawResponse,
  }) {
    return InvoiceScanResult(
      success: true,
      data: data,
      rawResponse: rawResponse,
    );
  }
}

/// Free on-device invoice scanning (ML Kit OCR + local heuristic parser).
class InvoiceScannerService {
  static final InvoiceScannerService _instance =
      InvoiceScannerService._internal();

  factory InvoiceScannerService() => _instance;
  static InvoiceScannerService get instance => _instance;

  InvoiceScannerService._internal();

  OnDeviceInvoiceOcr? _ocr;

  OnDeviceInvoiceOcr get _ocrService {
    _ocr ??= OnDeviceInvoiceOcr();
    return _ocr!;
  }

  /// No API key required; always ready for on-device OCR.
  Future<void> initialize({String? apiKey}) async {
    // apiKey ignored — kept for call-site compatibility during migration.
    _ocr ??= OnDeviceInvoiceOcr();
  }

  /// Always true for free on-device scanning.
  bool get isConfigured => true;

  Future<File?> pickImage({required ImageSource source}) async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: source,
      maxWidth: 2048,
      maxHeight: 2048,
      imageQuality: 85,
    );

    if (pickedFile != null) {
      return File(pickedFile.path);
    }
    return null;
  }

  Future<File?> pickPdf() => _ocrService.pickPdf();

  Future<InvoiceScanResult> scanInvoice(File imageFile) {
    return _ocrService.scanImageFile(imageFile);
  }

  Future<InvoiceScanResult> scanInvoiceFromBytes(Uint8List imageBytes) {
    return _ocrService.scanImageBytes(imageBytes);
  }

  Future<InvoiceScanResult> scanPdf(File pdfFile) {
    return _ocrService.scanPdfFile(pdfFile);
  }

  /// Parse already-extracted text (tests / offline fixtures).
  InvoiceScanResult parseText(String rawText) {
    try {
      final parsed = InvoiceTextParser.parseWithMeta(rawText);
      if (!parsed.tableFound || parsed.data.items.isEmpty) {
        return InvoiceScanResult.error(
          parsed.tableFound
              ? 'No line items could be read from the product table.'
              : 'No product table found in the invoice text.',
        );
      }
      return InvoiceScanResult.success(parsed.data, rawResponse: rawText);
    } catch (e) {
      debugPrint('[InvoiceScanner] parseText error: $e');
      return InvoiceScanResult.error('Failed to parse invoice text: $e');
    }
  }

  Future<void> dispose() async {
    await _ocr?.dispose();
    _ocr = null;
  }
}
