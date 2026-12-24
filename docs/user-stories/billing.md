# Billing (BILL)

Coverage: partial. Only recording the payment while printing a new bill, the payment QR and the Bill Report PDF are described here. The cart, products and batches, discounts, GST, charges, held bills, pharmacy checks, employee tokens, the bill list, bill details, returns, settings and the customer display are not written yet.

### US-BILL-001: Record the payment before a bill is printed
Status: Implemented

As a shop owner or employee with billing access, I want to say how the customer paid before the bill is saved, so that the printed bill and the customer's balance are right.

Acceptance criteria:
- Success: Given items in the bill and a selected customer or a typed customer name, when I tap Print (Print Bill on desktop) and the checks pass, then the "Record payment" sheet opens with the amount to pay, and nothing is saved yet.
- Success (full): Given the sheet with Full payment selected, when I tap "Confirm & print", then the bill is saved as fully paid and its preview opens.
- Success (partial): Given a customer, when I choose Partial payment, type the amount received and tap "Confirm & print", then the bill is saved with that amount as paid and the rest as pending.
- Success (going back): Given the sheet is open for a bill that is not saved, when I close it with the X, back, a swipe or a tap outside, then nothing is saved or printed and the cart stays as it was.
- Validation: Given Partial payment with no amount, when I tap "Confirm & print", then "Enter the amount received, or choose Pay later" appears and the sheet stays open.
- Validation: Given Partial payment, when I type more than the bill total, then the amount is changed to the total and "Cannot exceed <total>" appears.
- Validation: Given no items, when I ask to print on a phone, then "Please add at least one item" appears. On desktop the button is disabled.
- Validation: Given a typed name without a phone number of at least 10 characters and no selected customer, when I choose Partial payment in the sheet, then "Select a customer for partial payment so the ledger updates" appears and Full payment stays selected.
- Errors: Given the bill cannot be saved after I confirm, when saving stops, then the error is shown and the cart stays. Ledger and payment failures are described in US-BILL-003 and US-BILL-004.
- Empty states: Given Partial payment with no amount typed, when I look at the sheet, then "Receiving now" is zero and the whole total is under "Pending after".
- Permissions: Given I am an employee without access to Billing, when I try to open it, then "Access not allowed for this module" appears.

Business rules:
- A bill with no selected customer and no typed name does not get this sheet, unless a typed phone number turns out to belong to a known customer; see US-BILL-008.
- The sheet starts with the payment type, payment method and received amount chosen on the billing page.
- Tapping Partial payment in the sheet clears the amount.
- Payment methods in the sheet: Cash, UPI, Card, Online Transfer and Cheque.
- Pending after = bill total - amount received, never below 0. An amount up to 0.009 counts as nothing.
- Partial payment and Pay later need a selected customer, or a typed name and a phone number of at least 10 characters. The phone number is only checked for length.
- If Partial is already chosen on the billing page without these details, nothing opens and nothing is saved: "Customer details (name & phone) are required for partial payment".
- With only a typed name, the bill must be paid in full: the second button is "Full cash" instead of "Pay later". It records the full amount with the payment method that is selected, which may not be cash (see Q-008).

Source: `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._saveBill`, `_buildBottomBar`), `lib/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart` (`showBillPostPrintPaymentSheet`, `_BillPostPrintPaymentSheetState._confirm`, `_setFull`, `_setPartial`), `lib/features/billing/domain/utils/bill_post_print_payment.dart` (`BillPostPrintPayment`), `lib/core/utils/payment_amount_input.dart` (`PaymentAmountInput.liveClamp`), `lib/core/access/access_control_service.dart` (`AccessControlService.canAccess`)

Inventory IDs: INV-BILL-001, INV-BILL-002, INV-BILL-003, INV-BILL-004, INV-BILL-005, INV-BILL-006, INV-BILL-007, INV-BILL-008, INV-BILL-009

### US-BILL-002: Leave a bill unpaid for a known customer
Status: Implemented

As a shop owner or employee with billing access, I want to choose Pay later for a customer, so that the bill is added to what they owe.

Acceptance criteria:
- Success: Given a customer and the "Record payment" sheet, when I tap "Pay later", then the bill is saved with nothing paid and the whole total pending, and its preview opens.
- Success (typed customer): Given only a name and phone number are typed, when part or all of the bill stays unpaid, then the customer with that phone number is used, or a new customer is created, before the bill is saved.
- Validation: Given a typed name without a phone number of at least 10 characters and no selected customer, when the sheet is open, then "Pay later" is not offered and the bill must be paid in full. A bill without a name cannot be left unpaid at all (US-BILL-008).
- Errors: Given the customer cannot be found or created, when I confirm an unpaid or partly paid bill, then "Select or create a customer for unpaid bills so the ledger updates" appears, nothing is saved and the cart stays.
- Empty states: None in code.
- Permissions: Same as US-BILL-001.

Business rules:
- A bill counts as unpaid or partly paid when more than 0.009 is pending.
- An unpaid bill is never the result of closing the sheet; it needs "Pay later".

Source: `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._saveBill`, `_ensureCustomerForCreditBill`), `lib/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart` (`_BillPostPrintPaymentSheetState._confirm`), `lib/features/billing/domain/utils/bill_post_print_payment.dart` (`BillPostPrintPayment.validate`)

Inventory IDs: INV-BILL-010, INV-BILL-011, INV-BILL-012

### US-BILL-003: Keep the bill, customer ledger and print in step
Status: Implemented

As the system, I want to save the bill, the customer's ledger entries and the payment before printing, so that all of them show the same paid and pending amounts.

Acceptance criteria:
- Success: Given a customer with an old balance, when a bill of 1000 is saved with 400 received, then the ledger gets a bill entry of 1000 and a payment entry of 400, and the customer's balance goes up by 600.
- Success (print): Given the payment is recorded, when the preview opens, then the cart is already empty and the bill shows the recorded paid and pending amounts.
- Validation: None in code. The checks before saving are in US-BILL-001 and US-BILL-002.
- Errors: Given the ledger entry for the bill fails, when the bill is being saved, then the bill is deleted, its stock is put back, an error starting "Could not record the customer ledger for this bill" is shown and the cart stays.
- Errors: Given the payment entry in the ledger fails, when the payment is recorded, then the bill goes back to its earlier paid amount, status and payment method, and US-BILL-004 applies.
- Errors: Given the preview cannot be created, when the bill is already saved, then "Failed to generate PDF" with a Retry button appears and the bill stays saved.
- Empty states: None in code.
- Permissions: None in code beyond access to Billing.

Business rules:
- Order: save the bill as unpaid and take the stock, add the bill entry to the ledger, record the payment, add employee token points if used, clear the cart, open the preview.
- Status: Paid when no more than 0.009 is pending; Partially paid when more than 0.009 is paid and more than 0.009 is pending; otherwise Pending.
- A payment is never more than what is still pending on the bill, so recording a full payment twice adds one ledger entry.
- With Pay later there is no payment entry.
- Bills without a selected customer get no ledger entries. This includes bills without a name (US-BILL-008) and a fully paid bill where a name and phone number were only typed.
- Everything is saved on the device first. Bills, customers and ledger entries are then sent to the cloud in the background.

Source: `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._saveBill`, `_clearBill`, `_showBillPdfPreview`), `lib/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart` (`applyBillPostPrintPayment`), `lib/features/billing/domain/utils/bill_post_print_payment.dart` (`BillPostPrintPayment`), `lib/core/services/inventory_integration_service.dart` (`InventoryIntegrationService.processBill`, `rollbackBillAfterFailedLedger`), `lib/features/billing/offline/controllers/bill_offline_controller.dart` (`BillOfflineController.updatePayment`), `lib/features/customer/offline/controllers/customer_transaction_offline_controller.dart` (`CustomerTransactionOfflineController.addBillTransaction`, `addPaymentTransaction`)

Inventory IDs: INV-BILL-013, INV-BILL-014, INV-BILL-015, INV-BILL-016, INV-BILL-017, INV-BILL-018, INV-BILL-019

### US-BILL-004: Ask again when the payment of a saved bill was not recorded
Status: Implemented

As a shop owner or employee with billing access, I want to be asked again when recording the payment fails, so that a paid bill is not left as pending.

Acceptance criteria:
- Success: Given the bill is saved but its payment was not, when the failure happens, then the "Record payment" sheet opens again with the bill number, the amount due and my earlier choice; when I tap "Confirm payment" and it is recorded, then the sheet closes and the bill preview opens.
- Validation: Given this sheet is open, when I use back, swipe down or tap outside, then it stays open. It has no X button. The checks on the amount are the same as in US-BILL-001.
- Errors: Given recording fails again, when I confirm, then "Payment failed — bill not marked paid. Try again." appears and the sheet stays open.
- Empty states: None in code.
- Permissions: Same as US-BILL-001.

Business rules:
- This also applies to a bill without a customer name, which did not get the sheet the first time (US-BILL-008). It can then only be paid in full.
- With a customer, "Pay later" is still possible here and leaves the bill pending.
- This sheet has no Scan QR button.
- The question is only asked while the app stays open (see Q-009).

Source: `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._saveBill`), `lib/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart` (`showBillPostPrintPaymentSheet`, `_BillPostPrintPaymentSheetState`), `lib/common_widgets/app_form_sheet.dart` (`showAppFormSheet`), `lib/common_widgets/glass_bottom_sheet.dart` (`GlassDraggableSheet`)

Inventory IDs: INV-BILL-020

### US-BILL-005: Show a payment QR before the bill is saved
Status: Implemented

As a shop owner or employee with billing access, I want a UPI QR for the amount the customer is paying now, so that they can pay before I print the bill.

Acceptance criteria:
- Success (full): Given Full payment, when I tap QR on the billing page, then the QR asks for the whole bill total.
- Success (partial): Given Partial payment with 400 received on a bill of 1000, when I tap QR, then the QR asks for 400, not 600.
- Success (payment sheet): Given the "Record payment" sheet before saving, when I tap "Scan QR" with the amount on it, then the QR asks for the amount under "Receiving now" and the payment method changes to UPI.
- Success (closing): Given the QR of an unsaved bill, when I tap Done, then the QR closes and no bill, payment or ledger entry is saved.
- Validation: Given the shop has no valid UPI ID, when I ask for the QR, then "Add your UPI ID in Shop Details (Bank Details) to generate amount QR" appears.
- Errors: Given the QR image cannot be drawn, when the QR sheet opens, then a message is shown in its place.
- Empty states: Given no items, when I tap QR on a phone, then "Please add at least one item" appears; on desktop the button is disabled. Given an amount of 0, then "No amount to collect for this bill" appears.
- Permissions: Same as US-BILL-001.

Business rules:
- Partial payment with no amount typed on the billing page asks for the whole total.
- In the payment sheet the button is hidden while "Receiving now" is 0.009 or less.
- The amount is part of the QR, with 2 decimals, in INR.
- While open, the same QR is shown on a paired customer display.
- Showing the QR does not check that the money arrived.

Source: `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._showPrePrintPaymentQr`), `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` (`prePrintPaymentQrAmounts`, `buildDraftBillForPaymentQr`, `billAmountToPay`, `showBillPaymentQrSheet`), `lib/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart` (`_BillPostPrintPaymentSheetState.build`), `lib/core/printing/upi_payment_uri.dart` (`buildUpiPaymentUri`, `looksLikeUpiId`)

Inventory IDs: INV-BILL-021, INV-BILL-022, INV-BILL-023, INV-BILL-024, INV-BILL-025

### US-BILL-006: Collect the balance of a saved bill by QR
Status: Implemented

As a shop owner or employee with access to invoices or billing, I want a QR for what is still owed on a saved bill, so that the customer can pay the rest.

Acceptance criteria:
- Success: Given a saved bill of 1000 with 400 paid, when I open its QR from the bill list or the bill preview, then the QR asks for 600.
- Success (received): Given that QR, when I tap "Payment Received", then the bill becomes fully paid by UPI, the customer's ledger gets a payment for the amount due and a receipt preview opens.
- Validation: Given a fully paid bill, when I ask for its QR, then "No amount to collect for this bill" appears.
- Validation: Given the shop has no valid UPI ID, when I ask for the QR, then the message to add it in Shop Details appears.
- Errors: Given the ledger entry fails, when I tap "Payment Received", then the bill goes back to its earlier payment, an error is shown and the QR stays open.
- Empty states: None in code.
- Permissions: Given I am an employee without access to Invoices, when I try to open the bill list from the menu, then it is not available to me.

Business rules:
- "Payment Received" always records the whole amount due. A smaller amount cannot be entered here.
- The app does not check with the bank that the money arrived.
- A bill without a customer gets no ledger entry.

Source: `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` (`billAmountToPay`, `showBillPaymentQrSheet`, `_BillPaymentQrSheetState._onPaymentReceived`), `lib/core/printing/upi_payment_uri.dart` (`billQrAmountToPay`), `lib/features/billing/presentation/pages/bills_list_page.dart` (`BillsListPage`), `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._showBillPdfPreview`)

Inventory IDs: INV-BILL-026, INV-BILL-027

### US-BILL-007: See paid and pending amounts in the Bill Report
Status: Implemented

As a shop owner or employee with access to invoices, I want the Bill Report to show what is paid and pending for each bill, so that I can see partly paid bills.

Acceptance criteria:
- Success: Given bills in the list, when I tap the document icon, then "Generating bill report..." appears and a PDF preview opens. Its last three columns are Bill Total, Paid and Pending.
- Success (partial payment): Given a bill of 1000 with 400 paid, when it is in the report, then it shows Rs.1000.00, Rs.400.00 and Rs.600.00.
- Success (totals): Given the report, when I look at the footer of a page, then it shows Paid and Pending totals for all bills in the report.
- Validation: Given a report is already being created, when I tap the icon again, then the second request is ignored.
- Errors: Given the report fails or takes longer than 60 seconds, when it stops, then "Failed to generate report" and the reason are shown.
- Empty states: Given no bill matches the filters, when I tap the icon, then "No bill data to generate report" appears.
- Permissions: Given I am an employee without access to Invoices, when I try to open the bill list from the menu, then it is not available to me.

Business rules:
- The report contains the bills that match the period, returned-only filter and search of the bill list.
- There is one row per item. Bill Total, Paid and Pending are filled in on the first row of each bill only; a bill without items has one row.
- These three columns are always shown and cannot be turned off in the report settings.
- Amounts have 2 decimals and come from the saved bill. After a return, Paid and Pending are lower but Bill Total is not (see Q-010).

Source: `lib/features/billing/data/services/bill_report_pdf_generator.dart` (`BillReportPdfGenerator.generate`, `_billMoneyCells`, `_calculateColumnWidths`), `lib/features/billing/domain/utils/bill_report_table_columns.dart` (`BillReportTableColumns.buildHeaders`), `lib/features/billing/presentation/pages/bills_list_page.dart` (`_generateBillReport`)

Inventory IDs: INV-BILL-028, INV-BILL-029, INV-BILL-030, INV-BILL-031, INV-BILL-032

### US-BILL-008: Save a bill without a customer name as paid in full
Status: Implemented

As a shop owner or employee with billing access, I want a bill without a customer name to be marked as paid without being asked, so that I can print it quickly when I have collected the whole amount.

Acceptance criteria:
- Success: Given items in the bill, Full payment, no selected customer and no typed name, when I tap Print (Print Bill on desktop) and the checks pass, then the "Record payment" sheet does not open, the bill is saved as fully paid and its preview opens with an empty cart behind it.
- Success (known phone number): Given Full payment and only the phone number of an existing customer typed, when I tap Print and the customer is found in time, then "Customer found: <name>" appears, the customer is selected and the "Record payment" sheet opens (US-BILL-001).
- Success (unknown phone number): Given Full payment and only a phone number that belongs to no customer, when I tap Print, then the bill is saved as fully paid without the sheet.
- Success (payment method): Given UPI is selected under "Paid via" on the billing page, when I print such a bill, then it is saved as paid by UPI.
- Validation: Given Partial payment is chosen on the billing page and there is no name, when I tap Print, then "Customer details (name & phone) are required for partial payment" appears and nothing is saved.
- Errors: Given the bill cannot be saved, when I tap Print, then an error is shown and the cart stays.
- Errors: Given the bill is saved but its payment cannot be recorded, when that happens, then the "Record payment" sheet opens and stays open until the payment is recorded (US-BILL-004).
- Empty states: Given no items, then the behaviour is the same as in US-BILL-001.
- Permissions: Same as US-BILL-001.

Business rules:
- Paid amount = bill total; pending = 0; status Paid.
- The payment method is the one selected on the billing page. It starts at Cash for every new bill. Showing the QR on the billing page does not change it (see Q-014).
- No customer is created and nothing is written to a customer ledger.
- A name made only of spaces counts as no name.
- With only a phone number of at least 10 characters, Print first looks for the customer with that number and waits up to 3 seconds. It looks in the customers already loaded in the app, then on the server.
- If no customer is found, the search fails or it takes longer than 3 seconds, the bill counts as having no name and is saved as paid in full. A shorter phone number is not looked up.
- An answer that comes after the 3 seconds is ignored: it does not select a customer on this bill or on the next one. An answer for a phone number that has since been changed or cleared is ignored too.
- With Partial payment chosen on the billing page, the message about customer details comes before this search.

Source: `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._saveBill`, `_searchCustomerByPhone`, `_clearBill`), `lib/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart` (`BillPostPrintPaymentSheetResult.paidInFull`, `applyBillPostPrintPayment`)

Inventory IDs: INV-BILL-033, INV-BILL-034, INV-BILL-035
