import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';

import 'invoice_text_parser.dart';
import '../invoice_scanner_service.dart';

/// On-device OCR via ML Kit + optional PDF rasterization.
class OnDeviceInvoiceOcr {
  OnDeviceInvoiceOcr({TextRecognizer? textRecognizer})
    : _recognizer = textRecognizer ??
          TextRecognizer(script: TextRecognitionScript.latin);

  final TextRecognizer _recognizer;
  bool _disposed = false;

  Future<String> recognizeTextFromFile(File imageFile) async {
    final input = InputImage.fromFilePath(imageFile.path);
    final recognized = await _recognizer.processImage(input);
    return _linesFromRecognized(recognized);
  }

  Future<String> recognizeTextFromBytes(Uint8List bytes, {String? tempName}) async {
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/${tempName ?? 'invoice_ocr_${DateTime.now().millisecondsSinceEpoch}.jpg'}',
    );
    await file.writeAsBytes(bytes, flush: true);
    try {
      return await recognizeTextFromFile(file);
    } finally {
      try {
        await file.delete();
      } catch (_) {}
    }
  }

  /// Pick a PDF, raster pages, OCR each, merge into one [ScannedInvoiceData].
  Future<InvoiceScanResult> scanPdfFile(File pdfFile) async {
    try {
      final bytes = await pdfFile.readAsBytes();
      return scanPdfBytes(bytes);
    } catch (e) {
      debugPrint('[OnDeviceInvoiceOcr] PDF read error: $e');
      return InvoiceScanResult.error('Failed to read PDF: $e');
    }
  }

  Future<InvoiceScanResult> scanPdfBytes(Uint8List pdfBytes) async {
    try {
      final pageTexts = <String>[];
      var pageIndex = 0;
      await for (final page in Printing.raster(pdfBytes, dpi: 200)) {
        pageIndex++;
        final png = await page.toPng();
        final text = await recognizeTextFromBytes(
          png,
          tempName: 'invoice_pdf_page_$pageIndex.png',
        );
        if (text.trim().isNotEmpty) {
          pageTexts.add(text);
        }
      }

      if (pageTexts.isEmpty) {
        return InvoiceScanResult.error(
          'No text found in the PDF. Please try a clearer document.',
        );
      }

      final pageResults =
          pageTexts.map(InvoiceTextParser.parseWithMeta).toList();
      final anyTable = pageResults.any((r) => r.tableFound);
      final merged = InvoiceTextParser.mergePages(
        pageResults.map((r) => r.data).toList(),
      );
      if (!anyTable || merged.items.isEmpty) {
        return InvoiceScanResult.error(
          anyTable
              ? 'No line items could be read from the product table in this PDF.'
              : 'No product table found in the PDF. Use an invoice with a clear item table (Description / Qty / Rate).',
        );
      }
      return InvoiceScanResult.success(
        merged,
        rawResponse: pageTexts.join('\n\n--- PAGE ---\n\n'),
      );
    } catch (e) {
      debugPrint('[OnDeviceInvoiceOcr] PDF OCR error: $e');
      return InvoiceScanResult.error('Error scanning PDF: $e');
    }
  }

  Future<File?> pickPdf() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      withData: false,
    );
    if (result == null || result.files.isEmpty) return null;
    final path = result.files.single.path;
    if (path == null || path.isEmpty) return null;
    return File(path);
  }

  Future<InvoiceScanResult> scanImageFile(File imageFile) async {
    try {
      final text = await recognizeTextFromFile(imageFile);
      if (text.trim().isEmpty) {
        return InvoiceScanResult.error(
          'No text found in the image. Please try a clearer photo.',
        );
      }
      final parsed = InvoiceTextParser.parseWithMeta(text);
      final data = parsed.data;
      data.imageBytes = await imageFile.readAsBytes();
      if (!parsed.tableFound || data.items.isEmpty) {
        return InvoiceScanResult.error(
          parsed.tableFound
              ? 'No line items could be read from the product table. Check the image is sharp and the full table is visible.'
              : 'No product table found. Scan an invoice that has a clear item table (Item Description / Qty / Rate or List Price).',
        );
      }
      return InvoiceScanResult.success(data, rawResponse: text);
    } catch (e) {
      debugPrint('[OnDeviceInvoiceOcr] Image OCR error: $e');
      return InvoiceScanResult.error('Error scanning invoice: $e');
    }
  }

  Future<InvoiceScanResult> scanImageBytes(Uint8List imageBytes) async {
    try {
      final text = await recognizeTextFromBytes(imageBytes);
      if (text.trim().isEmpty) {
        return InvoiceScanResult.error('No text found in the image.');
      }
      final parsed = InvoiceTextParser.parseWithMeta(text);
      final data = parsed.data;
      data.imageBytes = imageBytes;
      if (!parsed.tableFound || data.items.isEmpty) {
        return InvoiceScanResult.error(
          parsed.tableFound
              ? 'No line items could be read from the product table.'
              : 'No product table found. Use an invoice with a clear item table.',
        );
      }
      return InvoiceScanResult.success(data, rawResponse: text);
    } catch (e) {
      debugPrint('[OnDeviceInvoiceOcr] Image bytes OCR error: $e');
      return InvoiceScanResult.error('Error scanning invoice: $e');
    }
  }

  String _linesFromRecognized(RecognizedText recognized) {
    final buffer = StringBuffer();
    for (final block in recognized.blocks) {
      for (final line in block.lines) {
        buffer.writeln(line.text);
      }
      buffer.writeln();
    }
    return buffer.toString().trim();
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _recognizer.close();
  }
}
