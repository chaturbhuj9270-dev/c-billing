# Printing (PRNT)

Coverage: partial. Only the Paid and Balance Due lines are described here. Printer setup, bill formats and layouts, the printed payment QR, the customer's total due, labels, barcodes and report branding are not written yet.

### US-PRNT-001: Print Balance Due only when money is owed
Status: Implemented

As a shop owner, I want Balance Due on a printed bill only when something is still owed, so that a paid bill does not look unpaid.

Acceptance criteria:
- Success (paid): Given a bill of 1000 that is fully paid, when it is printed, then it shows Paid 1000.00 and no Balance Due line.
- Success (partly paid): Given a bill of 1000 with 400 paid, when it is printed, then it shows Paid 400.00 and Balance Due 600.00.
- Success (unpaid): Given a bill of 1000 saved with Pay later, when it is printed, then it shows Paid 0.00 and Balance Due 1000.00.
- Success (event or sales order): Given an order printed in the POS format, when the advance covers the total, then there is no Balance Due line; otherwise the line shows the total minus the advance.
- Validation: None in code.
- Errors: None in code for these lines.
- Empty states: Given a bill with neither a paid nor a pending amount saved, when it is printed, then it shows Paid 0.00 and the whole bill total as Balance Due (see Q-011).
- Permissions: None in code.

Business rules:
- Balance Due is printed when the pending amount is more than 0.009. Paid is always printed on bills, also when it is 0.
- The rule is the same for the POS PDF, the Normal (A4) bill PDF and direct thermal printing.
- Quotations print neither line.
- The normal A4 event and order invoice has its own layout and does not follow this rule (see Q-012).
- The customer's total due, when there is one, is a separate part of the bill and is not affected.

Source: `lib/core/printing/models/print_bill_data.dart` (`PrintBillData.showPendingAmount`, `hasPaymentInfo`, `PrintBillData.fromBill`), `lib/core/printing/services/pdf_bill_service.dart` (`PdfBillService`), `lib/core/printing/formatters/esc_pos_bill_formatter.dart` (`EscPosBillFormatter`), `lib/features/event_order/data/services/event_order_pdf_service.dart` (`EventOrderPdfService.createPrintData`)

Inventory IDs: INV-PRNT-001, INV-PRNT-002, INV-PRNT-003, INV-PRNT-004, INV-PRNT-005
