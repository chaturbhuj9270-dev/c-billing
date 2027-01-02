# Printing (PRNT)

Coverage: partial. Only the Paid and Balance Due lines, connecting a Bluetooth printer again after Billing or Invoices was closed, the movement of the paper and the printer sign, the content of the POS receipt, the payment QR, drug licence number and barcode on bills, the pages, language, shop details and speed of bill PDFs, the content of the normal A4 bill with its GST, and the preview on web and desktop are described here. Printer setup, choosing the bill format, the columns of the item table in Bill Print Settings, how the customer's total due is found, labels, product barcodes and report branding are not written yet.

### US-PRNT-001: Print Balance Due only when money is owed
Status: Implemented

As a shop owner, I want Balance Due on a printed bill only when something is still owed, so that a paid bill does not look unpaid.

Acceptance criteria:
- Success (paid): Given a bill of 1000 that is fully paid, when it is printed, then it shows Paid 1000.00 and no Balance Due line.
- Success (partly paid): Given a bill of 1000 with 400 paid, when it is printed, then it shows Paid 400.00 and Balance Due 600.00.
- Success (unpaid): Given a bill of 1000 saved with Pay later, when it is printed, then it shows Paid 0.00 and Balance Due 1000.00.
- Success (order): Given an order printed in the POS format, when the advance covers the total, then there is no Balance Due line; otherwise the line shows the total minus the advance.
- Validation: None in code.
- Errors: None in code for these lines.
- Empty states: Given a bill with neither a paid nor a pending amount saved, when it is printed, then it shows Paid 0.00 and the bill total minus returned goods as Balance Due (see Q-011). Given all goods were returned and nothing else was charged, then there is no Balance Due line.
- Permissions: None in code.

Business rules:
- Balance Due is printed when the pending amount is more than 0.009. Paid is always printed on bills, also when it is 0.
- The rule is the same for the POS PDF, the Normal (A4) bill PDF and direct thermal printing.
- On a POS receipt and a normal A4 bill the line is called "Balance due (this bill)".
- Quotations print neither line.
- The normal A4 order invoice has its own layout and does not follow this rule (see Q-012).
- The customer's total due, when there is one, is a separate part of the bill and is not affected.

Source: `lib/core/printing/models/print_bill_data.dart` (`PrintBillData.showPendingAmount`, `hasPaymentInfo`, `PrintBillData.fromBill`), `lib/core/printing/services/pdf_bill_service.dart` (`PdfBillService`), `lib/core/printing/formatters/esc_pos_bill_formatter.dart` (`EscPosBillFormatter`), `lib/features/event_order/data/services/event_order_pdf_service.dart` (`EventOrderPdfService.createPrintData`)

Inventory IDs: INV-PRNT-001, INV-PRNT-002, INV-PRNT-003, INV-PRNT-004, INV-PRNT-005

### US-PRNT-002: Print a bill as a POS receipt
Status: Implemented

As a shop owner or employee, I want a clear receipt on 80 mm paper, so that the customer can see the items, the total, the payment and the tax.

Acceptance criteria:
- Success (order): Given the POS format, when a bill is printed, then the receipt shows from top to bottom: logo, shop name, address, owner and phone, GSTIN and drug licence, a black title bar, bill number and date, token, customer and phone, items, totals, amount in words, payment, tax, payment QR and bank account, terms, thank you, www.cbillings.com and, for a saved bill, its barcode (US-PRNT-012).
- Success (items): Given an item, when it is printed, then the name, Qty, Rate and Amount are on one line and the unit, batch, expiry and GST % are on a small line below.
- Success (totals): Given a bill, when it is printed, then "Items", "Qty" and "Subtotal" are followed by the discount, the tax added on top, the round off, TOTAL and the total in words.
- Success (payment): Given a customer who also owes money from earlier bills, when the bill is printed, then Paid, "Balance due (this bill)", "Previous due" and "Total due till date" are shown.
- Success (tax): Given a bill with GST, when it is printed, then the taxable amount and the CGST, SGST, IGST or other tax are shown with percentage and amount. If the prices already include GST, "Prices include GST" is added.
- Success (order with GST inside the price): Given an order with one item of 105 with 5% GST inside, when it is printed in the POS format, then it shows Subtotal 105.00, TOTAL 105.00, Taxable 100.00, CGST 2.5% 2.50, SGST 2.5% 2.50 and "Prices include GST", and no "Total Tax".
- Success (QR): Given the shop has a UPI ID, when a bill is printed, then the payment QR is to the left of the bank account, with "Scan to pay" below it, and the amount if money is owed (US-PRNT-008).
- Success (other documents): Given a quotation, or an order in the POS format, when it is printed, then it uses the same layout and also shows the Delivery Date.
- Validation: None in code.
- Errors: Given the receipt font cannot be loaded, when the receipt is made, then it is printed in a standard font with "Rs." instead of ₹.
- Empty states: Given a value is not filled in, when the receipt is printed, then its line or part is left out. Without a shop name, "STORE" is printed.
- Permissions: None in code.

Business rules:
- The drug licence number is printed only for a medical shop (US-PRNT-009).
- Title: RETURN BILL for a return, QUOTATION for a quotation, ORDER INVOICE for every order, also one saved as an event by an older version, TAX INVOICE for a bill on which tax was charged, otherwise INVOICE.
- Batch and expiry are printed for a medical shop, or when their column is on in Bill Print Settings. Company, HSN and MRP are printed only when their column is on. The unit is always printed.
- The POS receipt always has Qty, Rate and Amount, also when these columns are off (see Q-028).
- GST % is shown on an item only when the bill has tax, or on a quotation.
- Amounts have 2 decimals. The amount beside the QR has no decimals when it is a whole number. Quantities have no decimals when whole, otherwise 2.
- Taxable amount = tax amount x 100 / tax percentage. With several GST rates it is the sum of the taxed items after the discount, without the GST that is inside the price.
- Orders: the subtotal contains the products, the service charges, the order charges and the schedule items. "Prices include GST" is shown, without "Total Tax", when every taxed item has GST inside its price. If only some items have, all tax is shown as added on top (see Q-031). The tax percentage is calculated on the amount without tax.
- Extra charges are printed below the products.
- When a QR is printed, and with which amount, is described in US-PRNT-008.
- Customer name and phone follow the setting to show customer details. The phone can also be printed when bills are made by phone number only.
- When A4 paper is chosen in the print window, the same layout is stretched to that width. A long receipt then continues on more pages (US-PRNT-005).
- Notes and prescription details are not on this receipt (see Q-027).
- Printing changes no saved amount, stock or ledger. The normal A4 bill has the same order of totals on a full page (US-PRNT-013).

Source: `lib/core/printing/services/pdf_bill_service.dart` (`PdfBillService.generateBillPdf`, `_buildBillContent`, `_buildPosPaymentBlock`, `_buildPosPaymentQr`), `lib/core/printing/receipt_item_details.dart` (`receiptItemDetails`, `receiptTaxParts`), `lib/core/printing/receipt_text_layout.dart` (`receiptAmountInWords`, `receiptTermsLines`), `lib/core/printing/receipt_font.dart` (`ReceiptFont`), `lib/core/printing/pharmacy_print_columns.dart` (`PharmacyPrintColumns.show`), `lib/core/printing/models/print_bill_data.dart` (`PrintBillData.receiptTitle`, `taxableAmount`), `lib/features/quotation/data/services/quotation_print_service.dart` (`createPrintData`), `lib/features/event_order/data/services/event_order_pdf_service.dart` (`EventOrderPdfService.createPrintData`)

Inventory IDs: INV-PRNT-006, INV-PRNT-007, INV-PRNT-008, INV-PRNT-009, INV-PRNT-010, INV-PRNT-015

### US-PRNT-003: Print a bill in Marathi or Hindi
Status: Implemented

As a shop owner, I want the printed bill in the language of the app, so that my customers can read it.

Acceptance criteria:
- Success: Given the app is in Marathi or Hindi, when a POS receipt is printed, then its labels, such as Item, Qty, TOTAL, Paid and Balance due, are in that language.
- Success (normal A4 bill): Given Marathi or Hindi names, when a normal A4 bill is printed, then the item, company, unit and extra charge names are readable, and so is the label for the time.
- Success (long text): Given a long Marathi or Hindi address, item name or term, when it is printed on a POS receipt or a normal A4 bill, then it continues on the next line at the same size.
- Success (letters): Given a line with only Marathi or Hindi, when it is printed on a POS receipt or a normal A4 bill, then the signs above the letters are complete and the words stand on the same line as the numbers beside them.
- Validation: None in code.
- Errors: None in code.
- Empty states: None in code.
- Permissions: None in code.

Business rules:
- On the normal A4 bill the label of the drug licence number is drawn in the same way as the other labels, so it is readable in Marathi and Hindi.
- Always in English on the POS receipt: the title in the black bar, the total in words, CGST, SGST, IGST and GST %, and the number label of quotations and orders. On the normal A4 bill also the label "Bill No" and the word "For" before the shop name.
- Names, addresses and terms are printed as the shop typed them.

Source: `lib/core/printing/print_bill_labels.dart` (`PrintBillLabels`), `lib/core/printing/indic_pdf_text.dart` (`IndicPdfText.wrap`, `_baselineShift`, `IndicPdfTextProbe`, `IndicPdfTextCache`), `lib/core/printing/services/pdf_bill_service.dart` (`_warmIndic`, `_posText`, `_buildDynamicItemsTable`)

Inventory IDs: INV-PRNT-011, INV-PRNT-012

### US-PRNT-004: Print a return bill on a Bluetooth printer
Status: Implemented

As a shop owner or employee with billing access, I want to print from Return Bill on a small Bluetooth printer, so that the customer gets a slip for the return.

Acceptance criteria:
- Success: Given a connected printer, when I print from Return Bill, then the receipt has the same order of parts as the POS receipt (US-PRNT-002), without the logo.
- Success (return): Given a bill with returned items, when it is printed, then the title is RETURN BILL and it shows the returned quantity and amount per item, the total returned and the refund.
- Validation: Given no printer is connected, when I tap print, then the list of printers opens first. If I choose none, nothing is printed.
- Errors: Given printing fails, when the printer stops, then an error message is shown.
- Empty states: Given a bill without returns, when it is printed, then the title is TAX INVOICE or INVOICE.
- Permissions: Same as the Return Bill page.

Business rules:
- Labels are always in English, "Rs." replaces ₹ and " | " separates the parts of a line.
- Terms with Marathi or Hindi letters are left out. Other Marathi or Hindi text, such as item names, is still sent to the printer (see Q-029).
- Qty, Rate and Amount follow their columns in Bill Print Settings. If all three are off, all three are printed.
- It also prints the payment method and the note, which the PDF receipt does not.
- The payment QR is printed above the bank account, not beside it, and never on a return (US-PRNT-008).
- The barcode of the bill is the last thing on the receipt (US-PRNT-012).
- Long names continue on the next line. On narrow paper the name has its own line above the numbers.
- The other print buttons for bills use the PDF, not this format.

Source: `lib/core/printing/formatters/esc_pos_bill_formatter.dart` (`EscPosBillFormatter.generateBillBytes`), `lib/core/printing/services/pos_printer_service.dart` (`PosPrinterService.printBill`), `lib/features/billing/presentation/pages/return_bill_page.dart` (`_handlePrintBill`, `_createReturnPrintData`)

Inventory IDs: INV-PRNT-013, INV-PRNT-014

### US-PRNT-005: Print a long bill on several pages
Status: Implemented

As a shop owner or employee, I want a bill with many items to continue on the next page, so that nothing is missing from the print.

Acceptance criteria:
- Success (normal A4 bill): Given a bill that is longer than one page, when it is printed, then the items continue on the next page and the header row of the item table is repeated there.
- Success (order): Given an order that is longer than one page, when its A4 invoice is printed, then its tables continue in the same way.
- Success (POS on A4): Given the POS format and A4 paper in the print window, when the receipt is longer than one page, then it continues on the next page, without repeating the item header.
- Success (short bill): Given a bill that fits on one page, when it is printed, then it stays on one page.
- Validation: None in code.
- Success (long terms): Given very long terms, when a normal A4 bill is printed, then they continue on the next page.
- Errors: Given an A4 order invoice with one part other than a table, such as the block with the terms, that is longer than a whole page by itself, when the PDF is made, then making the PDF fails.
- Empty states: None in code.
- Permissions: None in code.

Business rules:
- On a long A4 bill or invoice every part other than a table stays in one piece, except the terms of a normal A4 bill. The outer frame continues on each page and the small website line is at the bottom of each page.
- A receipt on a paper roll is always one page.
- A PDF has at most 500 pages.

Source: `lib/core/printing/a4_invoice_pages.dart` (`A4InvoicePages.fits`, `addFramed`), `lib/core/printing/services/pdf_bill_service.dart` (`PdfBillService.generateNormalBillPdf`, `generateBillPdf`), `lib/features/event_order/data/services/event_order_pdf_service.dart` (`EventOrderPdfService.generateA4EventOrderPdf`)

Inventory IDs: INV-PRNT-016, INV-PRNT-017

### US-PRNT-006: Print the shop details also on a slow connection
Status: Implemented

As a shop owner or employee, I want my shop's name, address and payment QR on the bill without a long wait, so that I can serve the customer when the internet is slow.

Acceptance criteria:
- Success: Given a good connection, when I print, then the newest shop details from the server are used.
- Success (slow or no connection): Given the server does not answer within 800 milliseconds, when I print, then the shop details already on the device are used.
- Success (preview first): Given the app has the shop details in memory, or else a copy saved on the device, when I open a bill or quotation preview, then the bill is shown with them while the server is asked. If something changed, such as the UPI ID, QR or address, the bill is drawn again.
- Success (new installation): Given the shop details are not on this device yet and do not arrive within 700 milliseconds, when I open such a preview, then the bill is shown with the shop name "C-BIlling" and without address or phone. When the details arrive, it is drawn again with them.
- Success (print waits): Given the preview is open and the check is still running, when I tap Print, Share or WhatsApp, then that waits for the check and uses the corrected bill.
- Success (picture): Given a logo, signature or QR picture that cannot be read, when I print, then the bill is printed without that picture.
- Validation: None in code.
- Errors: Given the server gives an error, when I print, then the shop details on the device are used.
- Empty states: Given this device has never loaded the shop, when I print, then the app waits up to 10 seconds more for the server. After that the bill is printed with the shop name "C-BIlling" and without address or phone (see Q-033).
- Permissions: None in code.

Business rules:
- Order: server for 800 milliseconds, details in memory, copy saved on the device (up to 2 seconds), server for up to 10 more seconds, empty shop.
- Used for the preview from Billing, Invoices, bill details and quotations, for sharing and Bluetooth printing from Return Bill, for the receipt after a QR payment of a bill, on the page of one order for share and print, and in the list of orders for preview, share, print and the report.
- Showing the document first and checking after applies to the previews from Billing, Invoices, bill details and quotations, to the receipt after a QR payment and to the pending report of a customer (US-CUST-011). The other prints wait for the check first.
- Such a preview starts with the details in memory. If there are none, it starts with the saved copy or the result of the check, whichever comes first. It waits at most 700 milliseconds for them.
- After sign-in on the login page, the shop details start loading in the background as soon as the account is loaded and the data of another account is removed. At each start of the app they start loading just before the download of data. They are not loaded again when they are already in memory.
- Any difference in the saved shop details, except the save time, makes the bill be drawn again.
- An answer that comes later than 800 milliseconds is used for the next bill, not for this one.
- For printing, a logo or signature is reduced to at most 400 pixels and a QR picture to at most 800. The saved shop pictures do not change.

Source: `lib/features/shop/data/repositories/shop_repository.dart` (`ShopRepository.preload`, `getShopDetailsForPrint`, `getShopDetailsForPreview`, `firstForPreview`, `printsSame`, `resolveForPrint`), `lib/features/authentication/presentation/pages/login.dart` (`_LoginPageV2State._enterApp`), `lib/core/services/sync_bootstrap.dart` (`SyncBootstrap.startAfterLogin`), `lib/core/printing/bill_pdf_source.dart` (`BillPdfSource.refreshed`), `lib/common_widgets/file_preview_page.dart` (`FilePreviewPage`), `lib/core/printing/shop_print_images.dart` (`ShopPrintImages.prepare`), `lib/features/shop/domain/entities/shop.dart` (`Shop.empty`)

Inventory IDs: INV-PRNT-018, INV-PRNT-019, INV-PRNT-023, INV-PRNT-024, INV-PRNT-032, INV-PRNT-033

### US-PRNT-007: Open the bill PDF without a long wait
Status: Implemented

As a shop owner or employee, I want the bill PDF to open quickly and to be able to try again, so that the customer does not have to wait.

Acceptance criteria:
- Success: Given a saved bill or a quotation, when I tap print or preview, then the preview page opens at once with an empty page area, and the bill appears as soon as it is made (US-PRNT-011).
- Success (slow bill): Given the bill is still not shown 600 milliseconds after the preview opened, when I wait, then a small progress circle is shown until the bill appears. A quicker bill never shows the circle.
- Success (new bill): Given a new bill on the billing page, when I tap Print, then the bill and its payment are saved first and then the preview opens at once.
- Success (long bill): Given a bill of several pages, when the first page is drawn, then it is shown while the others are still being drawn.
- Success (again): Given I closed the preview, when I open the same bill again, then a new PDF is made.
- Validation: Given the preview is already opening, when I tap print again, then the second tap is ignored.
- Errors: Given the PDF cannot be made or takes longer than 90 seconds, when that happens, then the preview shows the heading "Unable to load preview", below it "Failed to generate PDF" in the app language with a short reason, and a Retry button. The heading and the button are always in English (see Q-041).
- Errors: Given the shop details changed and the corrected bill cannot be made, when that happens, then the same error replaces the bill, so the old one cannot be printed.
- Empty states: Given the column settings are not on the device yet, when I print, then the app waits at most 2 seconds for them and then continues.
- Permissions: None in code.

Business rules:
- This applies to Billing, Invoices, bill details, quotations and the receipt after a QR payment. The pending report of a customer opens in the same way (US-CUST-011).
- When Billing or Invoices opens, the app prepares the first bill in the background: column settings, fonts, app logo, shop pictures and shop texts in Marathi or Hindi. It does this by making a sample bill that is never shown or saved, once before the shop details are loaded and again with them. If this fails, no message is shown and printing still works.
- Quotations have no such preparation of their own.
- The bill is made only once for the preview and for printing, unless the shop details changed or a POS receipt is printed on other paper.
- A PDF file is saved in the app's folder only when the bill is shared or sent by WhatsApp. On a computer, printing makes a temporary file. In a web browser no file is saved this way.
- Orders are not part of this: their preview opens when the PDF is ready. In their list, making the PDF may take 30 seconds and finishing it 15 seconds.
- The preview of a bill on the screen is drawn to suit the screen, between 150 and 300 dots per inch. The PDF itself is not affected.
- The app logo at the bottom of a PDF is stored small, so an A4 bill file stays small.
- Each saved PDF gets its own file name.

Source: `lib/core/printing/bill_pdf_source.dart` (`BillPdfSource.load`, `warmUp`), `lib/core/printing/indic_pdf_text.dart` (`IndicPdfTextProbe`), `lib/features/billing/presentation/bill_pdf_preview.dart` (`openBillPdfPreview`), `lib/core/printing/services/pdf_bill_service.dart` (`PdfBillService.writePdfFile`, `posPageFormat`), `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._showBillPdfPreview`), `lib/features/billing/presentation/pages/bills_list_page.dart` (`_BillsListPageState._printBill`, `_BillDetailsDialogState._showPdfPreview`), `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` (`_openPaymentReceiptPreview`), `lib/features/quotation/data/services/quotation_print_service.dart` (`QuotationPrintService.showQuotationPdfPreview`), `lib/features/event_order/presentation/pages/event_order_list_page.dart` (`EventOrderListPage`), `lib/core/printing/services/print_bill_custom_fields_enricher.dart` (`PrintBillCustomFieldsEnricher.apply`), `lib/common_widgets/file_preview_page.dart` (`FilePreviewPage`, `PdfPreviewSource`, `pdfPreviewDpi`), `lib/core/printing/report_branding_footer.dart` (`ReportBrandingFooter.ensureLogoLoaded`)

Inventory IDs: INV-PRNT-020, INV-PRNT-021, INV-PRNT-022, INV-PRNT-025, INV-PRNT-026, INV-PRNT-027, INV-PRNT-031

### US-PRNT-008: Print a payment QR on the bill
Status: Implemented

As a shop owner or employee, I want the shop's payment QR on every bill, so that the customer can pay by UPI and is never asked for the same amount twice.

Acceptance criteria:
- Success (money owed): Given a shop with a valid UPI ID and a bill of 100 with 40 paid, when it is printed, then the QR asks for 60 and the amount is printed below it.
- Success (paid): Given a fully paid bill, when it is printed, then the QR has no amount and only "Scan to pay" is below it. The customer types the amount in the UPI app.
- Success (place on a PDF bill): Given the shop has bank details, when a POS receipt or a normal A4 bill is made, then the QR is to the left of the bank account.
- Success (place on a Bluetooth receipt): Given a bill printed on a Bluetooth printer, when it has a QR, then the QR is in the middle, above the bank account.
- Success (uploaded picture): Given the shop has no valid UPI ID but has uploaded a QR picture, when a PDF bill is made, then the picture is printed with "Scan to pay" and without an amount, also on a paid bill.
- Validation: Given the UPI ID is not valid, when a bill is printed, then no QR is made from it.
- Errors: None in code.
- Empty states: Given no valid UPI ID and no uploaded picture, when a bill is printed, then there is no QR. Without bank details the QR is printed alone.
- Permissions: None in code.

Business rules:
- Money owed is the pending amount when it is more than 0.009. When nothing is pending and something was paid, there is no amount. When neither is known, it is the bill total minus returns.
- Text with the amount: "Scan to pay ₹60" on the POS receipt and the normal A4 bill, and "Scan to pay Rs.60" on the Bluetooth receipt.
- The QR contains the UPI ID, the name of the account holder (otherwise the shop name) and the note "Bill" with the bill number. A payment reference with the bill number is added only when there is an amount.
- Quotations and return bills never get a QR made from the UPI ID. On a PDF they still show an uploaded picture.
- Orders in the POS format have a QR for the balance due. When the balance is cleared, there is no QR, also no uploaded picture.
- The normal A4 order invoice has its own layout: it shows only the uploaded picture, always, also when the order is cleared.
- A Bluetooth receipt never has the uploaded picture.
- The QR of a paid bill does not say that the bill is already paid (see Q-043).
- The QR on the screen (US-BILL-005, US-BILL-006, US-BILL-009) is separate. Printing changes no saved amount or ledger.

Source: `lib/core/printing/upi_payment_uri.dart` (`printedBillUpiUri`, `billQrAmountToPay`, `buildUpiPaymentUri`, `looksLikeUpiId`, `upiPayeeName`), `lib/core/printing/services/pdf_bill_service.dart` (`_hasBillPaymentQr`, `_upiAmountQrPayload`, `_posPaymentRow`, `_buildPosPaymentBlock`, `_buildPosPaymentQr`), `lib/core/printing/formatters/esc_pos_bill_formatter.dart` (`_buildPaymentQr`, `_buildFooter`), `lib/features/event_order/data/services/event_order_pdf_service.dart` (`EventOrderPdfService.createPrintData`)

Inventory IDs: INV-PRNT-028

### US-PRNT-009: Print the drug licence number on bills
Status: Implemented

As a shop owner of a medical shop, I want my drug licence number at the top of my bills, so that customers and inspectors can see it.

Acceptance criteria:
- Success (normal A4 bill): Given a medical shop with a saved number, when a normal A4 bill is made, then "DL No: " and the number are in black at the right of the header, below the GSTIN.
- Success (POS receipt): Given the same shop, when a POS receipt is made, then "D.L. No: " and the number are in the middle at the top, after the GSTIN.
- Success (Bluetooth receipt): Given the same shop, when a bill is printed on a Bluetooth printer, then "D.L. No: " and the number are at the top with the GSTIN.
- Success (long number): Given two licences or a long number, when a normal A4 bill is made, then the text continues on the next line, aligned to the right.
- Validation: Given the shop type is not Medical, when a bill is printed, then no drug licence number is printed, even if one was saved earlier.
- Errors: None in code.
- Empty states: Given a medical shop without a number, when a bill is printed, then the line is left out.
- Permissions: None in code.

Business rules:
- The number is printed as it was typed in Shop Details (US-SHOP-001), without spaces before and after it.
- A saved bill that is printed again uses the shop type and number of today, not those of the day of the sale.
- On PDF bills the label is in the app language. On the Bluetooth receipt it is always in English.
- Quotations, return bills, and orders in the POS format have it too. The normal A4 order invoice does not.

Source: `lib/features/shop/domain/entities/shop.dart` (`Shop.hasDrugLicence`), `lib/core/printing/services/pdf_bill_service.dart` (`_buildA4Header`, `_buildBillContent`), `lib/core/printing/formatters/esc_pos_bill_formatter.dart` (`EscPosBillFormatter.generateBillBytes`), `lib/core/printing/print_bill_labels.dart` (`PrintBillLabels.dlColon`, `receiptDlNo`)

Inventory IDs: INV-PRNT-029, INV-PRNT-030

### US-PRNT-010: Print by Bluetooth again after leaving Billing or Invoices
Status: Implemented

As a shop owner or employee, I want Bluetooth printing to work again after I left Billing or Invoices, so that I need not restart the app.

Acceptance criteria:
- Success: Given I left Billing or Invoices, when I print from Return Bill or print a barcode label on a Bluetooth printer, then the list of printers opens, and after I choose one the print is made.
- Validation: Given I choose no printer, then nothing is printed.
- Errors: Same as the page I print from (US-PRNT-004).
- Empty states: None in code.
- Permissions: Same as the page I print from.

Business rules:
- All pages share one printer connection. Closing the Billing or Invoices page stops the search for printers and disconnects the printer, so it must be chosen again.

Source: `lib/core/printing/services/pos_printer_service.dart` (`PosPrinterService.dispose`), `lib/features/billing/presentation/pages/billing_page.dart` (`dispose`), `lib/features/billing/presentation/pages/bills_list_page.dart` (`dispose`), `lib/features/billing/presentation/pages/return_bill_page.dart` (`_handlePrintBill`), `lib/features/inventory_management/presentation/pages/barcode_generator_page.dart` (`_ensurePosConnected`), `lib/common_widgets/printer_selection_widget.dart` (`PrinterSelectionWidget.show`)

Inventory IDs: INV-PRNT-034

### US-PRNT-011: See that the document is being printed
Status: Implemented

As a shop owner or employee, I want the preview and the Print button to look like a printer at work, so that I see that something is happening.

Acceptance criteria:
- Success (preview): Given the preview of a PDF, when its first page is ready, then the document comes out of a slot at the top, like paper from a printer. This takes 0.75 seconds.
- Success (Print in the preview): Given the preview, when I tap Print, then the button shows a printer with moving paper until the document is ready to be printed.
- Success (Print on the billing page): Given a new bill on a phone, when I tap Print and the bill is being saved, then the button shows the same printer and "Please wait…".
- Validation: Given the button shows the moving printer, when I tap it again, then the tap is ignored.
- Errors: None in code for the movement.
- Empty states: None in code.
- Permissions: Same as the preview or page.

Business rules:
- The other buttons of the preview can be used while the paper moves.
- The paper comes out once each time a preview is opened. A corrected copy of the document (US-PRNT-006) replaces it without movement.
- In a web browser the preview does not have this movement, because the browser shows the PDF.
- The printer sign stops before the print window of the system opens. It does not show whether the printer is really printing.
- When animations are switched off on the device, the paper and the printer sign stand still.

Source: `lib/core/ui/app_motion.dart` (`PaperFeed`, `PrintingIcon`), `lib/common_widgets/file_preview_page.dart` (`_FilePreviewPageState._handlePrint`), `lib/common_widgets/app_pill_button.dart` (`AppPillButton`), `lib/features/billing/presentation/pages/billing_page.dart` (`_isSavingBill`)

Inventory IDs: INV-PRNT-035, INV-PRNT-036

### US-PRNT-012: Print a barcode at the end of a bill
Status: Implemented

As a shop owner or employee, I want every bill to end with its own barcode, so that I can open the bill again when the customer comes back (US-BILL-049).

Acceptance criteria:
- Success: Given a saved bill, when it is printed, shared or shown in the preview, then it ends with a barcode and its code below, for example "CB" and 6 letters or digits. This is so on the POS receipt, the A4 bill and the Bluetooth receipt.
- Success (return): Given a return of the bill, when its slip is printed, then it has the same barcode as the bill.
- Success (old bill): Given a bill made before this was added, when it is printed again, then it has a barcode too.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given a bill that is not saved yet, a quotation or an order, then there is no barcode.
- Permissions: Same as printing the bill.

Business rules:
- The code is made from the second in which the bill was created. It stays the same after a return and is the same on every device. It is not the bill number.
- Two bills have the same code only when they were created in the same second.
- The barcode is of the kind CODE128. There is no setting to switch it off.
- Printing it changes no saved amount, stock or ledger.

Source: `lib/features/billing/domain/utils/bill_barcode.dart` (`BillBarcode.encode`), `lib/core/printing/models/print_bill_data.dart` (`PrintBillData.barcode`, `fromBill`), `lib/core/printing/services/pdf_bill_service.dart` (`PdfBillService._billBarcode`, `_buildNormalBillSections`), `lib/core/printing/formatters/esc_pos_bill_formatter.dart` (`EscPosBillFormatter._buildBillBarcode`), `lib/features/billing/presentation/pages/return_bill_page.dart` (`_createReturnPrintData`)

Inventory IDs: INV-PRNT-037, INV-PRNT-038

### US-PRNT-013: Print a bill on a full page
Status: Implemented

As a shop owner or employee, I want a clear full-page bill with the same totals as the receipt, so that the customer can read it easily.

Acceptance criteria:
- Success (order): Given the normal A4 format, when a bill is printed, then it shows from top to bottom: the shop, the title in black between two thin black lines, the customer and the details of the bill, the items, the totals, the terms, the payment QR with bank account and signatures, the thank you line, and the barcode of a saved bill (US-PRNT-012).
- Success (shop): Given the shop details, then the logo, shop name, address, owner, phone and email are on a white header. The GSTIN and the drug licence (US-PRNT-009) are at the right.
- Success (customer): Given a customer, then the name, phone and GSTIN are below "BILL TO". Number, date, time and, when there are any, token, title and delivery date are at the right.
- Success (totals): Given a bill, then the totals are in this order: Sub Total, Discount (-), Total Tax (+), Round off, TOTAL, Paid, "Balance due (this bill)", "Previous due" and "Total due till date". The number of items, the quantity and the amount in words are at the left.
- Success (returns): Given an item with returned goods, then the returned quantity and amount are below its name, and their sum is beside the totals.
- Success (signatures): Given the bill, then there is a place for the customer's signature, and "For" with the shop name above the saved signature of the shop.
- Success (other documents): Given a quotation in the normal A4 format, then it has the same layout, without Paid and Balance due.
- Validation: None in code.
- Errors: Given the receipt font cannot be loaded, then it is printed in a standard font with "Rs." instead of ₹.
- Empty states: Given a value is not filled in, then its line or part is left out. Without a customer name "CASH" is printed, and without a shop name "STORE".
- Permissions: None in code.

Business rules:
- The titles are the same as on the POS receipt: TAX INVOICE, INVOICE, RETURN BILL and QUOTATION (US-PRNT-002).
- Customer name, phone and GSTIN follow the setting to show customer details. The phone is also printed when bills are made by phone number.
- Total Tax (+) is printed only when the tax is added on top of the prices. The tax per rate is in US-PRNT-014.
- Extra charges are below the items and are part of Sub Total.
- Returned goods do not lower TOTAL.
- Which columns the items have follows Bill Print Settings.
- Each numbered term is on its own line. Long shop names, addresses and item names continue on the next line.
- The normal A4 order invoice has its own layout and is not described here.
- Printing changes no saved amount, stock or ledger.

Source: `lib/core/printing/services/pdf_bill_service.dart` (`PdfBillService.generateNormalBillPdf`, `_buildNormalBillSections`, `_buildA4Header`, `_buildA4Parties`, `_buildDynamicItemsTable`, `_buildA4Summary`, `_buildA4Footer`), `lib/core/printing/models/print_bill_data.dart` (`PrintBillData.receiptTitle`, `customerGstin`, `previousDueAmount`), `lib/core/printing/receipt_text_layout.dart` (`receiptTermsLines`, `receiptAmountInWords`), `lib/core/printing/receipt_font.dart` (`ReceiptFont`)

Inventory IDs: INV-PRNT-039, INV-PRNT-040, INV-PRNT-041

### US-PRNT-014: See the GST of a full-page bill for each rate
Status: Implemented

As a shop owner, I want the normal A4 bill to show the GST of each rate, so that the customer and my accountant see what tax was charged.

Acceptance criteria:
- Success (rates): Given a bill with GST, when a normal A4 bill is printed, then a small table has one row for each rate, the lowest first, with the taxable amount, CGST and SGST, or IGST, each with its percentage, and the total tax. With more than one rate there is a row with the sums.
- Success (item): Given the column for tax is on in Bill Print Settings, then each item shows the tax that was really charged, with the percentage below it.
- Success (GST inside the price): Given an item of 315 with 12% GST inside, when it is printed, then its tax is 33.75, and "Prices include GST" is below the table.
- Validation: Given the rates of the items do not add up to the saved tax of the bill, when it is printed, then the table has one row with the saved amounts, and the items show only their percentage. A difference of up to 0.05 is allowed.
- Errors: None in code.
- Empty states: Given a bill without GST, then there is no table, and the tax of every item is "-".
- Permissions: None in code.

Business rules:
- Part of an item in the discount = discount of the bill x amount of the item / amount of all items.
- Taxable = amount after discount. With GST inside the price it is divided by (1 + GST % / 100). Tax = taxable x percentage / 100.
- For a customer in another state the same rates are shown as IGST.
- Items without GST are not in the table. Another tax has its own line below it.
- These amounts are only printed. The saved tax is not changed.

Source: `lib/core/printing/gst_rate_summary.dart` (`printedItemTax`, `itemTaxMatchesBill`, `gstRateSummary`), `lib/core/printing/services/pdf_bill_service.dart` (`PdfBillService._buildA4GstSummary`, `_buildDynamicItemsTable`)

Inventory IDs: INV-PRNT-042, INV-PRNT-043

### US-PRNT-015: Check a bill in the whole window before printing on web and desktop
Status: Implemented

As a shop owner or employee, I want the preview of a bill to fill the window on a computer, so that I can read it and print, save or send it from one place.

It is the same for bills, quotations and the invoices of orders. Reports are described in US-REPT-004.

Acceptance criteria:
- Success: Given web, Windows or macOS, when I open the preview of a bill, then it fills the whole window.
- Success (buttons): Given the preview, then "Print", "Download PDF", "Scan QR", "WhatsApp" and the close button are at the top right, in this order. Each is there only once.
- Success (narrow window): Given a window too narrow for the words, then these buttons are icons. Their names appear when I point at them.
- Success (reading): Given Windows or macOS, then the pages are one below the other, and the mouse wheel scrolls through them. The plus and minus buttons, or a pinch on the touchpad, make the pages wider or narrower.
- Success (web): Given a browser, then it shows the PDF with its own viewer.
- Success (details): Given the preview opens, then the details of the document, such as number, date, customer, items and amount, are at the right. The information icon hides them and shows them again.
- Validation: Given the smallest or largest size is reached, then the minus or plus button cannot be used. Given printing, saving or sending by WhatsApp is being prepared, then its button cannot be pressed again.
- Errors: Given the document cannot be made or shown, then "Unable to load preview" with a reason is shown (US-PRNT-007).
- Empty states: Given no phone number, then there is no "WhatsApp". Given the page offers no payment QR, as for quotations, then there is no "Scan QR".
- Permissions: Same as the page from which the preview is opened.

Business rules:
- The words are left out below a width of 720, plus 130 for "Scan QR" and 130 for "WhatsApp" when they are there. With both it is 980.
- In a window narrower than 900 the details are hidden at first.
- At 100% a page is as wide as the space less 16 on each side, at most 130 for each inch of the paper, never more than 1000 for an upright page. An A4 bill is up to 1000 wide, a receipt of 80 mm about 410, and a smaller one 360.
- The size goes from 50% to 300%, in steps of 25% with the buttons.
- In a browser the plus and minus buttons do not change the PDF (see Q-124).
- The names of these buttons are always in English.
- On phones, tablets and Linux the preview is a full page as before.
- Only the preview is different. What is printed, saved or sent is the same.

Source: `lib/common_widgets/file_preview_page.dart` (`FilePreviewPage.open`, `_showInWindow`, `_FilePreviewPageState._buildSplitHeader`, `_buildHeaderButton`, `_headerHasLabels`, `_buildWindowPages`, `_buildPreviewToolbar`, `_buildDetailsPane`), `lib/features/billing/presentation/bill_pdf_preview.dart` (`openBillPdfPreview`), `lib/features/quotation/data/services/quotation_print_service.dart`, `lib/features/event_order/presentation/pages/event_order_list_page.dart`, `lib/common_widgets/web_pdf_view_web.dart` (`buildWebPdfView`)

Inventory IDs: INV-PRNT-044, INV-PRNT-045, INV-PRNT-046
