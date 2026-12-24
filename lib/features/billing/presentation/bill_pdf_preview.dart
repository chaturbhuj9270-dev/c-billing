import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../common_widgets/file_preview_page.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/printing/bill_pdf_source.dart';
import '../../../core/printing/models/print_bill_data.dart';
import '../../shop/data/repositories/shop_repository.dart';
import '../domain/entities/bill.dart';
import 'widgets/bill_payment_qr_sheet.dart';

/// Opens the print / share preview of a saved bill on the same frame as the
/// tap; the PDF is built while the page is already on screen.
Future<void> openBillPdfPreview({
  required BuildContext context,
  required Bill bill,
  required PrintBillData printData,
  required ShopRepository shopRepository,
  required AppLocalizations localizations,
  String title = 'Bill preview',
  VoidCallback? onViewPaymentQr,
}) {
  final date = DateFormat('dd MMM yyyy, hh:mm a').format(bill.billDate);
  final customer = bill.customerName?.trim() ?? '';
  return FilePreviewPage.open(
    context,
    source: BillPdfSource(billData: printData, shopRepository: shopRepository),
    fileName: '${localizations.bills} - ${bill.billNumber}',
    fileType: FilePreviewType.pdf,
    subtitle: date,
    customerPhone: bill.customerContact,
    onViewPaymentQr: onViewPaymentQr,
    details: FilePreviewDetails(
      title: title,
      documentNo: bill.billNumber,
      dateLabel: date,
      customer: customer.isNotEmpty ? customer : 'Walk-in customer',
      itemsQty: '${bill.items.length} · ${bill.totalQuantity}',
      amount: '₹${bill.finalAmount.toStringAsFixed(2)}',
      extras: billPreviewPaymentExtras(localizations, bill),
    ),
  );
}
