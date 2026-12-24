import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../common_widgets/file_preview_page.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/printing/bill_pdf_source.dart';
import '../../../../core/printing/models/print_bill_data.dart';
import '../../../shop/data/repositories/shop_repository.dart';
import '../../domain/entities/quotation.dart';

// Builds print/PDF data and preview for quotations (billing layout, quotation tag).
class QuotationPrintService {
  QuotationPrintService._();
  static final QuotationPrintService instance = QuotationPrintService._();

  static bool _previewOpen = false;
  final _shopRepository = ShopRepository();

  PrintBillData createPrintData(Quotation quotation) {
    final items = <PrintBillItem>[];

    if (quotation.quotationType != QuotationType.product &&
        quotation.eventCharges > 0) {
      items.add(
        PrintBillItem(
          name: 'Service Charges',
          quantity: 1,
          rate: quotation.eventCharges,
          amount: quotation.eventCharges,
        ),
      );
    }

    for (final sub in quotation.subEvents) {
      if (sub.charges > 0) {
        items.add(
          PrintBillItem(
            name: sub.name,
            quantity: 1,
            rate: sub.charges,
            amount: sub.charges,
          ),
        );
      }
    }

    for (final item in quotation.items) {
      items.add(PrintBillItem.fromOrderItem(item));
    }

    for (final charge in quotation.serviceCharges) {
      if (!charge.isValid) continue;
      items.add(
        PrintBillItem(
          name: charge.description,
          quantity: 1,
          rate: charge.amount,
          amount: charge.amount,
        ),
      );
    }

    final discountAmount = quotation.discountAmount;
    final discountPercent = quotation.discountPercent;

    return PrintBillData(
      billNumber: quotation.quotationNumber,
      dateTime: quotation.createdAt,
      customerName: quotation.customerName,
      customerPhone: quotation.customerContact,
      items: items,
      subtotal: quotation.subtotalBeforeDiscount,
      discountAmount: discountAmount > 0 ? discountAmount : null,
      discountPercent: discountPercent > 0 ? discountPercent : null,
      grandTotal: quotation.totalAmount,
      notes: quotation.notes,
      isQuotation: true,
      eventOrderDate: quotation.referenceDate,
      quotationTitle: quotation.title,
    );
  }

  Future<void> showQuotationPdfPreview({
    required BuildContext context,
    required Quotation quotation,
    required AppLocalizations localizations,
  }) async {
    if (_previewOpen) return;
    _previewOpen = true;
    try {
      final date = DateFormat('dd MMM yyyy').format(quotation.referenceDate);
      final customer = quotation.customerName.trim();
      await FilePreviewPage.open(
        context,
        source: BillPdfSource(
          billData: createPrintData(quotation),
          shopRepository: _shopRepository,
        ),
        fileName: '${localizations.quotation} - ${quotation.quotationNumber}',
        fileType: FilePreviewType.pdf,
        subtitle: date,
        customerPhone: quotation.customerContact,
        details: FilePreviewDetails(
          title: 'Quotation preview',
          documentNo: quotation.quotationNumber,
          dateLabel: date,
          customer: customer.isNotEmpty ? customer : 'Walk-in customer',
          amount: '₹${quotation.totalAmount.toStringAsFixed(2)}',
        ),
      );
    } finally {
      _previewOpen = false;
    }
  }
}
