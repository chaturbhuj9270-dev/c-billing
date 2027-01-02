# Billing (BILL)

Coverage: partial. Only recording the payment while printing a new bill, the payment QR, the Bill Report PDF, selling in any unit of a product, the MRP check, adding employee token points after a sale, the order and search of products in Add Items, typing a partial payment on the billing page, the payment QR display (Remote QR), how returned and deleted bills change the ledger, choosing the quantity to return, replacing products of a bill, the wide billing page and invoice figures on web and desktop, selling in a second unit, printing a bill without its returns, when the bill list changes by itself, the invoice table with its filters on web and desktop, opening a bill by its barcode, the bill details on web and desktop, and the payment type of a bill with its filter are described here. The rest of the cart, products and batches, discounts, GST, charges, held bills, the other pharmacy checks, entering employee tokens, the other filters and the cards of the bill list on phones, bill details, returns and the other settings are not written yet.

### US-BILL-001: Record the payment before a bill is printed
Status: Implemented

As a shop owner or employee with billing access, I want to say how the customer paid before the bill is saved, so that the printed bill and the customer's balance are right.

Acceptance criteria:
- Success: Given items in the bill and a selected customer or a typed customer name, when I tap Print ("Print bill" on desktop) and the checks pass, then the "Record payment" sheet opens with the amount to pay, and nothing is saved yet.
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
- The sheet starts with the payment type, payment method and received amount chosen on the billing page (US-BILL-018).
- After the payment is chosen, the bill goes before a download that is running (US-SYNC-006).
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
- Errors: Given the PDF cannot be made, when the bill is already saved, then the preview shows "Failed to generate PDF" with the reason and a Retry button, and the bill stays saved (US-PRNT-007).
- Empty states: None in code.
- Permissions: None in code beyond access to Billing.

Business rules:
- Order: save the bill as unpaid and take the stock, add the bill entry to the ledger, record the payment, clear the cart, open the preview. Employee token points are added in the background and do not delay the preview (US-BILL-013).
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
- The sheet has the title "Scan to pay". Below it are the customer's name, if there is one, and the bill total. An unsaved bill has no bill number there.
- The QR is as large as the phone allows, between 170 and 330 points, on a white card in every theme.
- The QR has a glass border in the main colour of the app that turns slowly, once in 4 seconds. The QR itself does not move. When animations are switched off on the phone, the border stands still.
- For an unsaved bill the buttons are "Share QR" (US-BILL-014) and Done. There is no "Print Bill" and no payment progress.
- While open, the same QR is shown on a paired customer display (US-BILL-022).
- Showing the QR does not check that the money arrived.

Source: `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._showPrePrintPaymentQr`), `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` (`prePrintPaymentQrAmounts`, `buildDraftBillForPaymentQr`, `billAmountToPay`, `showBillPaymentQrSheet`), `lib/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart` (`_BillPostPrintPaymentSheetState.build`), `lib/common_widgets/app_form_sheet.dart` (`AppFormSheetHeader`), `lib/common_widgets/glass_qr_frame.dart` (`GlassQrFrame`), `lib/core/printing/upi_payment_uri.dart` (`buildUpiPaymentUri`, `looksLikeUpiId`)

Inventory IDs: INV-BILL-021, INV-BILL-022, INV-BILL-023, INV-BILL-024, INV-BILL-025, INV-BILL-059

### US-BILL-006: Collect the balance of a saved bill by QR
Status: Implemented

As a shop owner or employee with access to invoices or billing, I want a QR for what is still owed on a saved bill, so that the customer can pay the rest.

Acceptance criteria:
- Success: Given a saved bill of 1000 with 800 paid, when I open its QR from Invoices (the bill list, the bill details or a preview opened from there), then the QR opens on Pending Amount and asks for 200.
- Success (after billing): Given the preview that opens after saving that bill on the billing page, when I open its QR and switch to Pending Amount, then the QR asks for 200. It opens on the received amount first (US-BILL-009).
- Success (unpaid): Given a saved bill with nothing paid, when I open its QR from either place, then it asks for the whole amount due and there is no switch.
- Success (asking first): Given the QR for the pending amount, when I tap the button "Mark ₹200 as received", then a window asks me to confirm: "₹200 will be recorded as received by UPI for <bill number>."
- Success (received): Given that window, when I tap "Mark as received", then the bill becomes fully paid by UPI, the customer's ledger gets a payment for the amount due and a receipt preview opens.
- Success (cancel): Given that window, when I tap Cancel or close it, then nothing is recorded and the QR stays open.
- Validation (double tap): Given I tap "Mark ₹200 as received" twice quickly, when the window opens, then there is only one and at most one payment is recorded.
- Validation (changed amount): Given the window is open and the pending amount changes, when I confirm, then nothing is recorded and I have to tap the button with the new amount.
- Validation: Given the shop has no valid UPI ID, when I ask for the QR, then the message to add it in Shop Details appears.
- Errors: Given the ledger entry fails, when I confirm, then the bill goes back to its earlier payment, an error is shown and the QR stays open.
- Empty states: Given a bill with nothing received and nothing left to pay, for example when its total is 0, when I ask for its QR, then "No amount to collect for this bill" appears. A fully paid bill is described in US-BILL-019.
- Permissions: Given I am an employee without access to Invoices, when I try to open the bill list from the menu, then it is not available to me.

Business rules:
- The amounts are read again from the saved bill each time the QR is opened, so money already collected is not asked for again. If the saved bill cannot be read, the amounts on the screen are used. While the QR is open it follows the saved bill (US-BILL-020).
- "Mark ₹... as received" is only offered for the pending amount. It always records the whole amount due; a smaller amount cannot be entered here. The button shows the amount, without decimals when it is a whole number.
- Below the title "Scan to pay" are the bill number, the customer's name, if there is one, and the bill total.
- While the payment is being recorded, the switch, "Share QR" and "Print Bill" cannot be used.
- The payment QR printed on the bill is separate. It asks for the balance due, and has no amount once the bill is paid (US-PRNT-008).
- The app does not check with the bank that the money arrived.
- A bill without a customer gets no ledger entry.

Source: `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` (`billQrAmountOptions`, `billAmountToPay`, `showBillPaymentQrSheet`, `_latestSavedBill`, `_BillPaymentQrSheetState._confirmReceived`, `_onPaymentReceived`), `lib/core/printing/upi_payment_uri.dart` (`billQrAmountToPay`), `lib/features/billing/presentation/pages/bills_list_page.dart` (`BillsListPage`), `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._showBillPdfPreview`)

Inventory IDs: INV-BILL-026, INV-BILL-027, INV-BILL-060

### US-BILL-007: See paid and pending amounts in the Bill Report
Status: Implemented

As a shop owner or employee with access to invoices, I want the Bill Report to show what is paid and pending for each bill, so that I can see partly paid bills.

Acceptance criteria:
- Success: Given bills in the list, when I tap the document icon, then "Generating bill report..." appears and a PDF preview opens. The PDF is titled "Sales Report". Its last three columns are Bill Total, Paid and Pending.
- Success (partial payment): Given a bill of 1000 with 400 paid, when it is in the report, then it shows 1,000.00, 400.00 and 600.00.
- Success (totals): Given the report, when I look at the figures at the top of page 1 or at the Total row at the end, then I see the total sales, Paid and Pending of all bills in the report. At the top, Total Sales is the last figure, in a black box.
- Validation: Given a report is already being created, when I tap the icon again, then the second request is ignored.
- Errors: Given the report fails or takes longer than 60 seconds, when it stops, then "Failed to generate report" and the reason are shown.
- Empty states: Given no bill matches the filters, when I tap the icon, then "No bill data to generate report" appears.
- Permissions: Given I am an employee without access to Invoices, when I try to open the bill list from the menu, then it is not available to me.

Business rules:
- The report contains the bills that match the period, returned-only filter, payment filter (US-BILL-054) and search of the bill list. Their order is the one chosen by date or amount in the list (US-BILL-048). By amount means the final amount of the bill, after discount, tax and charges, on phones too.
- There is one row per item. Bill Total, Paid and Pending are filled in on the first row of each bill only; a bill without items has one row.
- These three columns are always shown and cannot be turned off in the report settings.
- "Batch" is always shown too, after the product name, with the batch number of the item or "-". The settings are shared with the printed bill. There the batch is still printed only when its column is on.
- Page 1 also shows the number of bills and items, the quantity and the amount, and the discount and tax when they are above 0.
- Bill numbers are printed in full. The page layout and long names follow US-REPT-002.
- The preview page and the messages still call it the Bill Report.
- On web and desktop the preview fills the whole window (US-REPT-004).
- Amounts have 2 decimals and come from the saved bill. After a return, Paid and Pending are lower but Bill Total is not (see Q-010).

Source: `lib/features/billing/data/services/bill_report_pdf_generator.dart` (`BillReportPdfGenerator.generate`, `_billMoneyCells`), `lib/core/printing/report_layout.dart` (`ReportLayout.tableReport`), `lib/features/billing/domain/utils/bill_report_table_columns.dart` (`BillReportTableColumns.buildHeaders`, `withBatch`), `lib/features/billing/presentation/pages/bills_list_page.dart` (`_generateBillReport`)

Inventory IDs: INV-BILL-028, INV-BILL-029, INV-BILL-030, INV-BILL-031, INV-BILL-032, INV-BILL-145

### US-BILL-008: Save a bill without a customer name as paid in full
Status: Implemented

As a shop owner or employee with billing access, I want a bill without a customer name to be marked as paid without being asked, so that I can print it quickly when I have collected the whole amount.

Acceptance criteria:
- Success: Given items in the bill, Full payment, no selected customer and no typed name, when I tap Print ("Print bill" on desktop) and the checks pass, then the "Record payment" sheet does not open, the bill is saved as fully paid and its preview opens with an empty cart behind it.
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
- When products are replaced, only the difference is recorded this way, and an amount to pay back is asked first (US-BILL-036).

Source: `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._saveBill`, `_searchCustomerByPhone`, `_clearBill`), `lib/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart` (`BillPostPrintPaymentSheetResult.paidInFull`, `applyBillPostPrintPayment`)

Inventory IDs: INV-BILL-033, INV-BILL-034, INV-BILL-035

### US-BILL-009: Show a QR for the amount received on a saved bill
Status: Implemented

As a shop owner or employee with access to invoices or billing, I want a QR for the amount taken with the bill, so that the customer can pay that amount after the bill is saved.

Acceptance criteria:
- Success: Given a bill of 1000 saved on the billing page with 800 received, when I open the QR from the preview that follows, then it opens on Received Amount and asks for 800.
- Success (switch): Given a partly paid bill, when I tap Received Amount or Pending Amount at the top of the QR, then the QR and the amount change to the one I tapped. The switch shows both amounts.
- Success (from Invoices): Given a partly paid bill opened from Invoices, when I open its QR, then it opens on Pending Amount and I can switch to Received Amount.
- Success (fully paid): Given a fully paid bill, when I open its QR, then there is no QR for the received amount; "Fully paid" is shown instead (US-BILL-019).
- Success (closing): Given the QR for the received amount, when I tap Done, then it closes and the bill and the customer's ledger stay the same.
- Validation: Given the received amount is selected, when I look at the QR, then "This amount is already recorded. No new payment entry is made." is shown and the main button is Done, not "Mark ₹... as received".
- Validation: Given the shop has no valid UPI ID, when I ask for the QR, then the message to add it in Shop Details appears.
- Errors: Given the QR image cannot be drawn, when the QR sheet opens, then a message is shown in its place.
- Empty states: Given nothing was received, when I open the QR, then only the pending amount is offered (US-BILL-006).
- Permissions: Same as US-BILL-006.

Business rules:
- Received amount = everything recorded as paid on the bill, including later payments. An amount up to 0.009 counts as nothing.
- The received amount is offered only while something is still pending, whatever the payment method of the bill is, also for cash (see Q-016).
- Switching also changes the QR on a paired customer display. The switch is as wide as the sheet and is locked while a payment is being recorded.
- The two QR codes of one bill have different payment references: the one for the received amount ends in "R".
- The QR of an unsaved bill has one amount and no switch (US-BILL-005).

Source: `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` (`billQrAmountOptions`, `BillQrAmountKind`, `showBillPaymentQrSheet`, `_BillPaymentQrSheetState`, `_QrAmountSwitch`), `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._showBillPdfPreview`), `lib/features/billing/presentation/pages/bills_list_page.dart` (`BillsListPage`)

Inventory IDs: INV-BILL-036, INV-BILL-037, INV-BILL-038

### US-BILL-010: Sell a product in any of its units
Status: Implemented

As a shop owner or employee with billing access, I want to sell a product by its master unit, a middle unit or its smallest unit, so that the customer can buy the amount they need.

Acceptance criteria:
- Success: Given a product with 1 Bunch = 10 Box = 120 Bottle = 12000 ml, when I open its batch sheet, then there is a chip for ml, Bottle, Box and Bunch.
- Success (first choice): Given the batch sheet opens, when I have not tapped a chip, then the product's own default sales unit is selected. If it has none, the smallest unit is selected.
- Success (scan or code): Given I scan the product or enter its code and it is added directly, when it appears in the bill, then it starts at 1 of its own default sales unit, or at 1 of the smallest unit if it has none.
- Success (only the master unit has a price): Given a product without a default sales unit, with a price for a Box but none for a Piece, when I open its batch sheet or it is added directly, then it starts with Box, so that nothing is offered at 0.
- Success (change in the bill): Given the product is in the bill, when I tap another unit chip on its line, then the quantity becomes 1 of that unit and the price changes with it.
- Success (own price): Given Box > Pack > Ampoule with sale prices of 350, 40 and 10, when I choose Pack, then one Pack costs 40, even if it holds 5 Ampoule.
- Success (price): Given a sales price of 0.50 per ml, a pack sale price of 5400 and no prices for the middle units, when I choose a unit, then a Bottle of 100 ml costs 50, a Box of 1200 ml costs 600 and a Bunch costs 5400.
- Success (reset): Given a line sold by Pack whose price I changed, when I tap Reset in the price window, then the Pack price of 40 is filled in again.
- Validation: Given less stock than one Bottle, when I look at the bill line, then the Bottle chip cannot be tapped. In the batch sheet the quantity is checked against the stock of the batch.
- Errors: None in code for the unit chips.
- Empty states: Given a product without batches, when I choose it in Add Items, then the quantity window starts on the smallest unit and offers the same units.
- Permissions: Same as the billing page. There is no separate permission for units.

Business rules:
- A middle unit uses its own sale price (US-PURC-007), in the batch sheet, on the bill line, in the quantity window and when added directly by scan or code. Without one, it is the sales price of the smallest unit x number of smallest units inside it.
- In the window to change the price of a bill line, Reset fills in the product's price for the unit on the line, by the same rules.
- The master unit uses the product's own pack sale price. Without one, it is the sales price of the smallest unit x the pack size.
- The bill keeps the quantity in the smallest unit, whichever unit is chosen, so stock is reduced in that unit.
- Tapping the unit that is already selected on a bill line changes nothing.
- A product's own default sales unit is used even if that unit has no price.
- In the batch sheet, the price of the smallest unit is the product's sales price, or the selling price of the first batch if the product has none.
- A product kept in one unit can also be sold in a second one, such as Feet for Meter (US-BILL-044).
- The other units stay available as chips; only the unit it starts with changed on 2026-12-24.

Source: `lib/core/services/pack_unit_conversion.dart` (`PackUnitConversion.resolveDefaultSalesUnit`), `lib/features/billing/presentation/widgets/billing_add_items_widgets.dart` (`BatchSelectionSheet`, `BatchSelectionSheetState`, `AddItemsBottomSheetState`), `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._buildInlineUnitSelector`, `_quickAddSellDefaults`, `_addScannedProductToBill`), `lib/features/billing/domain/utils/bill_cart_sale_unit.dart` (`BillCartSaleUnit.apply`), `lib/core/services/unit_chain.dart` (`UnitChain.salePack`, `UnitChain.midLevels`), `lib/features/inventory_management/domain/entities/product.dart` (`Product.midUnitLevels`, `Product.salePackFor`), `lib/features/billing/presentation/widgets/billing_line_item_widgets.dart` (`catalogUnitSellPrice`, `showEditBillItemSellPriceDialog`)

Inventory IDs: INV-BILL-039, INV-BILL-040, INV-BILL-041, INV-BILL-042, INV-BILL-043, INV-BILL-047

### US-BILL-011: Change the quantity of a bill line in sensible steps
Status: Implemented

As a shop owner or employee with billing access, I want plus and minus to follow the unit I am selling in, so that I reach the right quantity quickly.

Acceptance criteria:
- Success (ml or gm as stock unit): Given a product whose stock is counted in ml or gm, when I tap plus or minus on its bill line, then the quantity changes by 1.
- Success (gm of kg, ml of ltr): Given a product with stock in kg or ltr that is sold in gm or ml, when I tap plus or minus, then the quantity changes by 1 gm or 1 ml.
- Success (pack or middle unit): Given a line sold by Box, when I tap plus or minus, then the quantity changes by one Box.
- Success (added again): Given the product is already in the bill, when I scan it or enter its code again and it is added directly, then the quantity grows by 1 of the unit on the line. For gm of kg and ml of ltr it grows by 100 gm or 100 ml.
- Validation: Given the next step is more than the available stock, when I tap plus, then the quantity does not change.
- Errors: None in code.
- Empty states: None in code.
- Permissions: Same as the billing page.

Business rules:
- In the window to change the quantity of a batch, plus and minus change it by 100 for gm of kg and ml of ltr, and by 1 for every other unit.
- For a second sale unit, such as Feet, the step is 1 of that unit (US-BILL-044).
- Changing the quantity or price of a line keeps its batch, expiry and units, on phones too.
- The same steps are used in the bill table on desktop.

Source: `lib/features/billing/presentation/widgets/billing_line_item_widgets.dart` (`billItemInSubUnit`, `billItemSellingAsPack`, `BillItemsLineList`), `lib/features/billing/presentation/widgets/bill_items_desktop_table.dart` (`_qtyStep`), `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._addScannedProductToBill`), `lib/features/billing/presentation/widgets/billing_add_items_widgets.dart` (`BatchSelectionSheetState`)

Inventory IDs: INV-BILL-044

### US-BILL-012: Keep the selling price within the MRP
Status: Implemented

As a pharmacy owner or employee with billing access, I want the app to check the price against the MRP of the pack, so that no medicine is sold above it, whichever unit is sold.

Acceptance criteria:
- Success: Given a price at or below the MRP, when I add the product or save the bill, then no MRP message is shown.
- Validation (adding): Given a price above the MRP, when I add the product from Add Items, then "<product>: selling price cannot exceed MRP ₹<MRP>" is shown and the product is added at the highest allowed price.
- Validation (saving): Given a line above the MRP, when I save the bill, then the same message is shown and the bill is not saved.
- Errors: None in code.
- Empty states: Given a product without an MRP, when it is sold, then this check is skipped.
- Permissions: Same as the billing page. The check runs only for pharmacy shops.

Business rules:
- Highest price per smallest unit = MRP / pack size of the product. A difference of up to 0.005 is allowed.
- The pack size is always the one saved on the product, also when the line is sold by a middle unit such as a strip. Only if the product is not found is the pack size on the bill line used.

Source: `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._showAddItemsPopup`, `_saveBill`), `lib/features/billing/domain/utils/pharmacy_stock_policy.dart` (`PharmacyStockPolicy.exceedsMrp`, `clampToMrp`, `maxPricePerBase`)

Inventory IDs: INV-BILL-045, INV-BILL-046

### US-BILL-013: Add employee token points after a sale
Status: Implemented

As a shop owner, I want points to be added to the employee whose token is on a bill line, without holding up the bill, so that sales are credited and the customer does not wait.

Acceptance criteria:
- Success: Given employee tokens are on and a line of 3000 has token 5, when the bill is saved, then the active employee with token 5 gets 3 points at the default rate.
- Success (no waiting): Given the server is slow or cannot be reached, when I save the bill, then the preview opens without waiting for the points.
- Success (several bills): Given I save bills quickly one after the other, when the points are added, then this is done one bill at a time, in order.
- Validation: Given a line has no token, when the bill is saved, then no points are added for it.
- Errors: Given there is no active employee with that token or adding fails, when the bill is saved, then the bill stays saved, the points of the other tokens are still added and no message is shown (see Q-040).
- Empty states: None in code.
- Permissions: Same as the billing page.

Business rules:
- Points = sales of that token / sale amount x points per amount, rounded to 4 decimals. The defaults are 1000 and 1.
- The sales of a token are selling price x quantity of its lines. The bill discount and extra charges are not used.
- The employee is looked up on the server first, then on the device.
- The new points are saved on the device at once and sent to the server when it can be reached.

Source: `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._saveBill`, `_awardTokenPoints`), `lib/features/employee/data/repositories/employee_repository.dart` (`EmployeeRepository.addSalesPoints`, `findByToken`), `lib/features/billing/domain/entities/employee_token_settings.dart` (`EmployeeTokenSettings`)

Inventory IDs: INV-BILL-048, INV-BILL-049

### US-BILL-014: Send the payment QR to the customer
Status: Implemented

As a shop owner or employee with access to invoices or billing, I want to send the QR or the UPI ID, so that a customer who is not at the counter can pay.

Acceptance criteria:
- Success: Given the payment QR is open, when I tap "Share QR", then the share window of the device opens with a picture of the amount and the QR.
- Success (switch): Given a partly paid bill, when I choose Received Amount or Pending Amount and tap "Share QR", then the picture has the amount I chose.
- Success (UPI ID): Given the payment QR is open, when I tap the UPI ID with "Copy", then the UPI ID is copied and "UPI ID copied" appears.
- Validation: Given a picture is already being made, when I tap "Share QR" again, then nothing happens.
- Errors: Given the picture cannot be made or shared, when I tap "Share QR", then "Could not share the QR" appears and the QR stays open.
- Empty states: None in code.
- Permissions: Same as US-BILL-005 for an unsaved bill and US-BILL-006 for a saved bill.

Business rules:
- Sharing and copying record no payment and change no bill or ledger entry.
- A fully paid bill has no QR, no "Share QR" and no UPI ID to copy (US-BILL-019).
- The picture has the name of the amount, the amount, the QR with its border and "Scan with any UPI app · amount pre-filled". It does not show the shop, the bill number or the UPI ID.
- The note that a received amount is already recorded is not in the picture (see Q-016).
- "Share QR" is offered for saved and unsaved bills. In a web browser it probably does not work (see Q-042).

Source: `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` (`_BillPaymentQrSheetState._shareQr`, `_copyUpiId`, `_buildQrCard`)

Inventory IDs: INV-BILL-050, INV-BILL-051

### US-BILL-015: Print the bill from the payment QR
Status: Implemented

As a shop owner or employee with access to invoices or billing, I want to print the bill while its QR is open, so that I do not have to look for the bill again.

Acceptance criteria:
- Success: Given the QR of a saved bill, when I tap "Print Bill", then the bill preview opens above the QR (US-PRNT-007).
- Success (going back): Given that preview, when I close it, then the QR is still open.
- Validation: Given the QR of an unsaved bill, when I look at the buttons, then there is no "Print Bill".
- Errors: Same as US-PRNT-007.
- Empty states: None in code.
- Permissions: Same as US-BILL-006.

Business rules:
- Printing here records no payment. The bill shows the paid and pending amounts that the open QR shows, also when they changed while it was open (US-BILL-020).
- For a fully paid bill "Print Bill" is offered too, without "Share QR" (US-BILL-019).
- Returned items are always included, also when printing without returns was chosen in the bill details.
- This preview has no button to open the QR again.

Source: `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` (`_BillPaymentQrSheetState._printBill`, `_openBillPreview`), `lib/features/billing/presentation/bill_pdf_preview.dart` (`openBillPdfPreview`)

Inventory IDs: INV-BILL-052

### US-BILL-016: See the best sellers first in Add Items
Status: Implemented

As a shop owner or employee with billing access, I want the products I sell most at the top of the list, so that I can add them without searching.

Acceptance criteria:
- Success: Given Paracetamol was sold in 8 bills, Dolo in 3 and Azee in none, when I open Add Items on the billing page, then the order is Paracetamol, Dolo, Azee.
- Success (same number): Given two products were sold in the same number of bills, when I open the list, then they are in A-Z order.
- Success (label): Given products with sales, when I open the list, then the 10 best sellers in it have a small "Top" label, in the app language. The label stays while I search.
- Success (after a sale): Given I saved a bill, when I open Add Items again, then its products count one bill more.
- Validation: None in code.
- Errors: Given the sales cannot be counted, when I open the list, then it is in A-Z order without labels and no message is shown.
- Empty states: Given there are no sales yet, or they are not counted yet, when I open the list, then it is in A-Z order without labels.
- Permissions: Same as the billing page.

Business rules:
- Bills are counted, not pieces: a product counts once per bill, also with several lines or a large quantity.
- Counted are the bills on this device of the last 90 days, at most the newest 2000. Deleted bills and lines that were fully returned do not count. A partly returned line counts.
- Bills are counted by product name, without looking at capital letters or spaces around it. After a product is renamed, its older bills no longer count for it.
- The bills are counted when the billing page opens, after the stock is loaded. After that, only bills saved on this page are added. Returns, deleted bills and bills from other devices count when the page is opened again.
- Without a count, the bills saved since the page opened still set the order.
- A product without sales never has the label. With fewer than 10 sold products, every sold product has it.
- The list and the labels are made when Add Items opens and are not made again while it is open.
- Only products with stock are in the list, as before. Only the order changes: stock, batches, prices, bills and the ledger stay the same.
- Quotations use the same window without the counts, so their list stays A-Z and has no labels.

Source: `lib/features/billing/domain/utils/billing_product_ranking.dart` (`BillingProductRanking.bestSellersFirst`, `topNames`, `withNewBill`), `lib/features/billing/presentation/widgets/billing_add_items_widgets.dart` (`AddItemsBottomSheetState._buildGroupedProducts`, `_topLabel`), `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._loadProductBillCounts`, `_showAddItemsPopup`), `lib/features/billing/offline/controllers/bill_offline_controller.dart` (`BillOfflineController.getBillCountsByProductName`), `lib/core/database/local_store.dart` (`LocalStore.countBillsPerProductName`)

Inventory IDs: INV-BILL-053, INV-BILL-054, INV-BILL-055, INV-BILL-056

### US-BILL-017: Search a product in Add Items
Status: Implemented

As a shop owner or employee with billing access, I want the most likely product at the top while I search, so that I can add it quickly.

Acceptance criteria:
- Success (exact): Given I type the whole product code or the whole product name, when the results appear, then that product is first, also when others sell better.
- Success (name): Given I type a part of a name, when the results appear, then products with it in their name come before products that match in another way.
- Success (best sellers): Given I type "650" and Paracetamol 650 was sold in more bills than Dolo 650, when the results appear, then Paracetamol 650 is above Dolo 650.
- Success (composition): Given a purchased medicine with a composition saved on the product, when I type a part of the composition, then the medicine is found.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given nothing matches, when I search, then "No products found" is shown. Given I clear the search, then the whole list is shown again (US-BILL-016).
- Permissions: Same as the billing page.

Business rules:
- A product matches when the text is in its name, category, company, storage location or composition, or when the number is exactly its product code. Capital letters make no difference.
- The composition is the one saved on the product. It is searched for products with and without batches, in every type of shop and also in quotations.
- Order: 1. exact code or name, 2. match in the name, 3. all other matches. Inside each group, the products sold in the most bills come first, then A-Z.
- Without any counted sales, and in quotations, the results stay in A-Z order, also for an exact code or name.

Source: `lib/features/billing/presentation/widgets/billing_add_items_widgets.dart` (`AddItemsBottomSheetState._filterProducts`), `lib/features/billing/domain/utils/billing_product_ranking.dart` (`BillingProductRanking.searchResults`), `lib/features/billing/domain/utils/pharmacy_stock_policy.dart` (`PharmacyStockPolicy.compositionMatches`)

Inventory IDs: INV-BILL-057, INV-BILL-058

### US-BILL-018: Enter a partial payment on the billing page
Status: Implemented

As a shop owner or employee with billing access, I want to type the received amount directly below Partial Payment, so that I do not have to look for the field.

Acceptance criteria:
- Success: Given items in the bill on a phone, when I tap Partial Payment, then "Received Amount", "Pending Amount" and the buttons 25%, 50%, 75% and Full are directly below the Full and Partial buttons, above the payment methods.
- Success (typing at once): Given a selected customer or a typed name, when I choose Partial, also with the button in the bar at the bottom, then the page scrolls to the received amount and the cursor is in it.
- Success (no customer yet): Given no selected customer and no typed name, when I choose Partial, then the list of customers opens first. After it closes, the cursor goes to the received amount, unless another window such as adding a customer is open.
- Success (quick amounts): Given a bill of 1000, when I tap 25%, then 250.00 is filled in and 750 is pending. When I tap Full, then the bill changes to Full Payment.
- Success (tapping again): Given I typed an amount, when I tap Partial again, then the amount stays.
- Validation: Given I type more than the bill total, when the amount changes, then it becomes the total and "Cannot exceed <total>" appears.
- Validation: Given something is pending and no customer is selected, when I look below the amounts, then "Customer details required for partial payment. Tap to select." is shown. Tapping it opens the list of customers.
- Errors: None in code.
- Empty states: Given I chose Partial and typed nothing, when I look at the amounts, then the received amount is empty and the whole total is pending. Given no items in the bill on a phone, then these fields are not shown.
- Permissions: Same as US-BILL-001.

Business rules:
- Pending amount = bill total - received amount.
- Changing from Full to Partial clears the received amount. Changing back to Full hides the fields.
- When only a phone number is used for bills, the list of customers does not open when choosing Partial, and tapping the notice does nothing (see Q-046).
- "Adjustments" on a phone contains only charges, discount and GST. It has no payment fields and does not open by itself when Partial is chosen.
- On the wide billing page (US-BILL-039) the fields are in the Bill summary, below the payment methods. The page also scrolls to the field and puts the cursor in it.
- Nothing is saved here. The amount is the starting point of the "Record payment" sheet (US-BILL-001).

Source: `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._buildMobileCheckoutStrip`, `_buildReceivedAmountInputs`, `_buildQuickAmountChip`, `_setPartialPayment`, `_setFullPayment`, `_focusReceivedAmount`, `_buildBillOptionsPanel`, `_buildDesktopSummaryCard`, `_buildBottomBar`), `lib/core/utils/payment_amount_input.dart` (`PaymentAmountInput.liveClamp`)

Inventory IDs: INV-BILL-061, INV-BILL-062, INV-BILL-063, INV-BILL-064

### US-BILL-019: See that a bill is fully paid instead of a QR
Status: Implemented

As a shop owner or employee with access to invoices or billing, I want to see that nothing is left to pay, so that I do not ask the customer for the same money again.

Acceptance criteria:
- Success: Given a fully paid bill, when I open its QR from Invoices or from the preview after billing, then "Fully paid" and the received amount are shown, and there is no QR.
- Success (buttons): Given this view, when I look at the buttons, then there are "Print Bill" and Done, but no "Share QR" and no "Mark ₹... as received".
- Success (closing): Given this view, when I tap Done, then it closes and nothing is recorded.
- Validation: Given the shop has no valid UPI ID, when I open the QR of a fully paid bill, then "Fully paid" is shown all the same.
- Errors: None in code.
- Empty states: Given a bill with nothing received and nothing left to pay, then the message in US-BILL-006 appears instead.
- Permissions: Same as US-BILL-006.

Business rules:
- Fully paid means: the bill is saved, more than 0.009 was received and no more than 0.009 is pending.
- A paired customer display is cleared, so it shows no QR.
- After a bill is saved as fully paid, its QR can no longer be shown on the screen. The QR before saving (US-BILL-005) is the only one for it (see Q-045).
- The printed bill is different: it still has a QR without an amount (US-PRNT-008).

Source: `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` (`isBillFullyPaidForQr`, `showBillPaymentQrSheet`, `_BillPaymentQrSheetState._buildFullyPaidCard`, `_buildShareAndPrint`, `_pushDisplayQr`)

Inventory IDs: INV-BILL-065

### US-BILL-020: Follow the payment of a bill on the open QR
Status: Implemented

As a shop owner or employee with access to invoices or billing, I want the open QR to show how much is paid and to change when a payment is recorded, so that the customer never scans an old amount.

Acceptance criteria:
- Success (progress): Given a bill of 1000 with 800 received, when I open its QR, then a bar with "Received ₹800.00 (80%)" and "Pending ₹200.00" is below it.
- Success (payment elsewhere): Given the QR asks for 200, when a payment of 150 is recorded for this bill somewhere else, then the QR asks for 50, the button says "Mark ₹50 as received" and the bar changes, without opening the QR again.
- Success (paid elsewhere): Given the QR is open, when the bill becomes fully paid somewhere else, then the QR disappears and "Fully paid" is shown (US-BILL-019).
- Validation: None in code.
- Errors: Given the saved bill cannot be followed, when the QR is open, then it keeps the amounts it was opened with. No message is shown.
- Empty states: Given an unsaved bill, when its QR is open, then there is no progress bar.
- Permissions: Same as US-BILL-006.

Business rules:
- Percentage = received / (received + pending), between 0 and 100 and rounded down, so 100% is shown only when nothing is pending. If both are 0 it is 0%.
- The bill saved on this device is followed. A payment made on another device appears after it has been synced to this one.
- The chosen amount, received or pending, stays chosen when the amounts change. If it no longer exists, the first one is chosen.
- The QR on a paired customer display changes too.
- While this QR is recording its own payment, changes are ignored; it closes afterwards.

Source: `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` (`billReceivedShare`, `_BillPaymentQrSheetState._followBill`, `_onBillChanged`, `_buildProgressCard`), `lib/features/billing/offline/controllers/bill_offline_controller.dart` (`BillOfflineController.watchBillById`), `lib/core/database/local_store.dart` (`LocalStore.watchBillById`)

Inventory IDs: INV-BILL-066, INV-BILL-067

### US-BILL-021: Pair a second phone as payment QR display
Status: Implemented

As a shop owner or employee with billing access, I want to pair a phone that runs the QR agent app (CB-Agent), so that customers can scan the payment QR from their side of the counter.

Acceptance criteria:
- Success (menu): Given I tap Remote QR in the side menu, when the page opens, then Remote QR is switched on and a pairing QR is shown.
- Success (Bill Settings): Given I switch on "Enable Remote QR", when it is ready, then "Pair QR agent" opens with the pairing QR.
- Success (pairing): Given the pairing QR, when I scan it with the agent app, then the agent connects, the cashier app shows "QR agent app connected" and the agent shows its waiting screen with the shop name.
- Success (help in the agent app): Given the agent app is not paired, when it opens, then "Pair display" shows the steps "Open C-BILLINGS", "Bill Settings" and "Scan Remote QR", the camera with a frame, and "Align the Remote QR inside the frame".
- Success (language): Given that screen, when I choose English, Hindi or Marathi, then the agent app changes to that language and keeps it. Later it can be changed on the waiting screen (US-BILL-033).
- Success (help): Given I tap the help icon in the cashier app, when the help opens, then it says to download CB-Agent and has a button that opens the Play Store.
- Validation: Given another QR is scanned with the agent app, when it is read, then "This is not a C-BILLINGS pairing QR" appears and nothing is paired.
- Errors: Given the Play Store cannot be opened, when I tap the download button, then "Could not open Play Store" appears.
- Empty states: Given nothing was paired yet, when I open the pairing QR, then the status is "Not paired yet", or "Ready. The QR also reaches the agent app over the internet" when the internet route works (US-BILL-025). Given the cashier device has no network address and nobody is signed in, then there is no pairing QR.
- Permissions: Given I have no access to billing, when I open the side menu, then Remote QR is not in it.

Business rules:
- The cashier app can run on a phone, a desktop computer or in a web browser. A browser uses only the internet route (US-BILL-025).
- For the first pairing by Wi-Fi or Bluetooth the cashier device needs a network address, for example from Wi-Fi or its own hotspot, because the address is part of the pairing QR (US-BILL-023).
- The pairing QR contains the shop name, a pairing code, the secret internet channel, the Bluetooth service and, when there are any, the network addresses of the cashier device, with Wi-Fi and hotspot before mobile data.
- The pairing code stays the same until the agent is disconnected in the cashier app (US-BILL-024), so the same QR can pair more than one agent. An agent is paired to one cashier device at a time; a new scan replaces the one before.
- The pairing code belongs to the device and stays after logout. The internet channel belongs to the account on this device (see Q-078).
- Pairing changes no bill, stock or ledger.

Source: `lib/core/customer_display/customer_display_link.dart` (`CustomerDisplayLink.setRemoteQrEnabled`, `startServer`, `pairingUri`), `lib/core/customer_display/customer_display_protocol.dart` (`CustomerDisplayProtocol.pairingUri`, `rankLanHosts`), `lib/features/billing/presentation/pages/customer_display_settings_page.dart` (`CustomerDisplaySettingsPage`), `lib/features/billing/presentation/pages/bill_settings_page.dart` (`_setRemoteQr`, `_openPairingDrawer`), `lib/features/billing/presentation/widgets/remote_qr_pairing_sheet.dart` (`RemoteQrPairingSheet`), `lib/features/dashboard/presentation/pages/flyout_menu.dart`; agent app, in its own project: `../CB-Agent/lib/link/display_link.dart` (`DisplayLink.pairFromQr`, `setLanguage`), `../CB-Agent/lib/ui/display_home.dart` (`_PairScreen`, `_LanguagePill`), `../CB-Agent/lib/l10n/display_strings.dart` (`DisplayStrings.pairSteps`)

Inventory IDs: INV-BILL-068, INV-BILL-069, INV-BILL-070, INV-BILL-071, INV-BILL-072, INV-BILL-100, INV-BILL-101

### US-BILL-022: Show the payment QR on the paired display
Status: Implemented

As a shop owner or employee with billing access, I want the payment QR to appear on the paired display when I open it, so that the customer can scan it without taking my phone.

Acceptance criteria:
- Success: Given a connected display, when I open the payment QR of a bill, then the display shows the shop name, "Bill No. <number>", "Amount to pay" with the amount, and the same QR.
- Success (orders): Given a connected display, when I open the payment QR of an order, then the display shows it with the name of the order instead of a bill number.
- Success (changed amount): Given the QR is open, when I switch between Received and Pending or the amount changes, then the display changes too.
- Success (closing): Given the display shows a QR, when I close the QR in the cashier app, then the display goes back to its start screen.
- Success (late display): Given the QR is already open, when a display connects, then it shows this QR.
- Success (Offers open): Given the Offers page or the form for an offer is open on the display, when a payment QR arrives, then these pages close and the QR is shown at once.
- Success (link not started): Given the link to the display is not running yet, when I open the payment QR, then it is started first.
- Validation: Given Remote QR is off, when I open a payment QR, then nothing is sent, also when a display was paired before.
- Errors: Given the display cannot be reached, when I open the payment QR, then the QR on the cashier device works as usual and no message is shown.
- Empty states: Given no QR is open, when I look at the display, then it shows the shop name and moving dots. "Disconnected" is added only while the cashier device cannot be reached; there is no sign for a working connection. "Ask the cashier to show the amount" is only read out by a screen reader. Given the bill is fully paid, then the display is cleared (US-BILL-019).
- Permissions: Same as the payment QR that is opened (US-BILL-005, US-BILL-006).

Business rules:
- Only the shop name, the amount, the UPI QR and the name of the bill or order are sent. The display cannot record a payment.
- For a bill that is not saved yet, the ending "-DRAFT" of the number is not shown on the display.
- Below the QR the display shows "Scan with any UPI app" and "visit : www.cbillings.com". All fixed texts on this screen are in the language of the display (US-BILL-033). The shop name and the name of an order are shown as they were sent. The UPI ID and a phone number are not shown with the QR.
- "Waiting for payment..." is a fixed text in the language of the display. The display does not notice when the customer has paid; the text stays until the QR is closed in the cashier app.
- The payment screen has no Unpair. If the question to unpair is open when a payment QR arrives, it is closed without unpairing (US-BILL-024).
- Every connected display gets the same QR.
- Messages are numbered. The display ignores one that is older than what it already got, so a slow message cannot bring back an old QR.
- If Wi-Fi is lost while a QR is shown, closing it still reaches the display over the internet. If one of the devices has no connection at all, the display keeps showing the QR until it is connected again (see Q-049).

Source: `lib/core/customer_display/customer_display_link.dart` (`CustomerDisplayLink.showQr`, `clear`, `_broadcast`), `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` (`_BillPaymentQrSheetState._pushDisplayQr`), `lib/features/event_order/presentation/widgets/event_order_payment_qr_sheet.dart` (`_pushDisplayQr`); agent app: `../CB-Agent/lib/link/display_link.dart` (`DisplayLink._onPayload`, `_isLate`), `../CB-Agent/lib/ui/display_home.dart` (`_DisplayHomeState._refresh`, `_PayScreen`), `../CB-Agent/lib/l10n/display_strings.dart` (`DisplayStrings`)

Inventory IDs: INV-BILL-073, INV-BILL-096

### US-BILL-023: Keep the paired display connected
Status: Implemented

As the system, I want to connect the paired display by Wi-Fi or Bluetooth and to repair a lost link, so that the payment QR arrives without pairing again.

Acceptance criteria:
- Success (Wi-Fi): Given both devices can reach each other on the network, when both apps are open, then they connect by Wi-Fi.
- Success (Bluetooth): Given Wi-Fi cannot connect them, for example on a guest network or mobile data, when Bluetooth is on and allowed on both, then they connect by Bluetooth.
- Success (restart): Given a paired display, when the cashier app is started again or a user signs in, then the link starts by itself and the display connects without a new scan, also by Bluetooth.
- Success (lost Wi-Fi): Given a Wi-Fi link, when one device leaves the network, then this is noticed within about 10 seconds and the display tries again by itself. A QR that is open on the cashier device is shown again after connecting.
- Validation (other shop): Given a display that was paired with another cashier device, when it finds this one, then it does not connect or show its QR. By Bluetooth it leaves this device alone for 30 seconds before trying again.
- Errors: Given Bluetooth is off or not allowed, Wi-Fi does not work and there is no internet route (US-BILL-025), when I open the payment QR, then it does not reach the display. The cashier app shows "Waiting for the QR agent app" and the display "Disconnected", with an i icon at the top right.
- Errors (advice): Given the display is disconnected, when I tap the i icon, then a popup shows "Waiting to reconnect", advice on what to do, "Scan pairing QR again" (US-BILL-024) and OK. The screen itself shows no advice.
- Success (connected again): Given this popup is open, when the display connects, then the popup shows "Paired" without advice, and the i icon is gone. A payment QR that arrives closes the popup.
- Errors (Wi-Fi and Bluetooth off): Given the display is disconnected without Wi-Fi and with Bluetooth off or not allowed, then the advice says that both are off and asks to use the same Wi-Fi or hotspot as C-BILLINGS, or to turn on Bluetooth on both phones.
- Errors (only Wi-Fi off): Given the display is disconnected without Wi-Fi, then the advice says "Not on Wi-Fi." and asks to use the same Wi-Fi or hotspot, or to keep Bluetooth on and both phones close.
- Errors (Wi-Fi on): Given the display is disconnected and is on a Wi-Fi, then the advice says "Open C-BILLINGS and check that both phones use the same Wi-Fi or hotspot." It says the same when Bluetooth is off.
- Empty states: Given nothing was paired and Remote QR is off, when the app starts, then no link is started.
- Permissions: Given an Android phone has not allowed Bluetooth yet, when the link starts, then the phone asks for it. The agent app asks at pairing and at most once after each start.

Business rules:
- The display tries Wi-Fi first, on every known address of the cashier device, and then looks for it by Bluetooth. It tries again every 4 seconds. While it is connected by Bluetooth it keeps trying Wi-Fi.
- The cashier app announces its address on the network every 2 seconds, on every Wi-Fi or hotspot network it is in, so the display finds it after the address changed.
- Both sides check a Wi-Fi link every 5 seconds. The display also checks a Bluetooth link every 5 seconds; there it can take longer than 10 seconds to notice that the link is lost.
- When Bluetooth is switched on later, the cashier app becomes visible again by itself.
- The advice in the popup of the display is in English, Hindi or Marathi and is checked again after each failed try. Mobile data does not count as Wi-Fi; a hotspot or a network cable does. This advice does not mention the internet route; a display paired with a web browser gets its own advice (US-BILL-025).
- By Bluetooth one message is sent at a time, in small parts. If a part is lost, the next message still arrives whole.
- An Android phone keeps its own Bluetooth name. Before this change the cashier phone could not be found by Bluetooth from the second start of the app on.
- The Bluetooth link needs the new version of both apps. The cashier app also accepts a display with an older version by Wi-Fi.
- Tested by the developers on two Android emulators only, not on real phones or an iPhone.

Source: `lib/core/customer_display/customer_display_link.dart` (`CustomerDisplayLink.startIfPaired`, `_onRequest`, `_announceDiscovery`, `_startBle`, `_notifyBle`), `lib/core/customer_display/customer_display_protocol.dart` (`CustomerDisplayProtocol.chunk`, `chunkSizeFor`, `subnetBroadcast`, `CustomerDisplayChunkBuffer.add`), `lib/core/customer_display/lan_multicast.dart` (`LanMulticast`), `android/app/src/main/kotlin/com/cbilling/app/MainActivity.kt` (`acquireMulticastLock`), `lib/main.dart` (`syncAfterLogin`); agent app: `../CB-Agent/lib/link/display_link.dart` (`DisplayLink.connect`, `_connectBle`, `_attachPeripheral`, `_startHeartbeat`, `_checkRoutes`, `hasLocalNetwork`), `../CB-Agent/lib/l10n/display_strings.dart` (`DisplayStrings.connectHint`), `../CB-Agent/lib/ui/display_home.dart` (`_DisplayHomeState._showConnectionInfo`)

Inventory IDs: INV-BILL-074, INV-BILL-075, INV-BILL-076, INV-BILL-077, INV-BILL-082, INV-BILL-099

### US-BILL-024: Disconnect the payment QR display
Status: Implemented

As a shop owner or employee with billing access, I want to disconnect a display or switch Remote QR off, so that my payment QR is no longer shown on that phone.

Acceptance criteria:
- Success (disconnect): Given a paired display, when I tap "Disconnect QR agent", then the display is cleared, "QR agent disconnected" appears and a new pairing QR is made.
- Success (old pairing): Given I disconnected a display, when it tries to connect again by Wi-Fi, then it is refused, forgets the pairing and shows its scan screen with a yellow card: "Pairing expired" and "Scan the Remote QR from C-BILLINGS Bill Settings again."
- Success (old pairing, internet only): Given a disconnected display can use only the internet, then its QR is removed and it shows "Disconnected". It gets no new QR, but keeps the old pairing until it is unpaired or scans a new pairing QR.
- Success (switch off): Given Remote QR is on, when I switch it off in Bill Settings, then the link stops, also after a restart of the app. When I switch it on again, the same display connects without a new scan.
- Success (from the display): Given the waiting screen of the agent app, when I tap the logo at the top, then a popup asks "Unpair this display?" and says "Payment QRs will stop showing here until you scan the pairing QR again." When I tap Unpair, then it forgets the pairing and shows its scan screen.
- Success (cancel): Given that popup, when I tap Cancel or beside it, then the display stays paired.
- Success (scan again): Given the display is disconnected, when I tap the i icon and then "Scan pairing QR again", then it forgets the pairing without another question and shows its scan screen.
- Validation: None in code. In the cashier app there is no question before disconnecting.
- Errors: None in code.
- Empty states: Given nothing is paired, when I open Remote QR, then "Disconnect QR agent" is not shown. A web browser cannot see if a display is paired, so there it is shown as soon as the internet route works.
- Permissions: Same as US-BILL-021.

Business rules:
- "Disconnect QR agent" ends the pairing of all displays, because they share one pairing code. The internet channel is given up as well, and a new one is made.
- Remote QR can only be switched off in Bill Settings. Opening the Remote QR page in the side menu switches it on.
- Unpairing in the agent app does not change the cashier app, which keeps waiting for the display.
- The popup to unpair is in English, Hindi or Marathi. The language can be changed in it too (US-BILL-033). No text on the waiting screen says that the logo opens it.

Source: `lib/core/customer_display/customer_display_link.dart` (`CustomerDisplayLink.unpair`, `setRemoteQrEnabled`, `_stopServer`), `lib/features/billing/presentation/pages/bill_settings_page.dart` (`_setRemoteQr`), `lib/features/billing/presentation/pages/customer_display_settings_page.dart` (`_unpair`), `lib/features/billing/presentation/widgets/remote_qr_pairing_sheet.dart` (`_unpair`); `lib/core/customer_display/customer_display_cloud.dart` (`CustomerDisplayCloud.forget`); agent app: `../CB-Agent/lib/link/display_link.dart` (`DisplayLink.unpair`, `_dropRejectedPairing`, `_onCloud`), `../CB-Agent/lib/ui/display_home.dart` (`_DisplayHomeState._confirmUnpair`, `_LandingCard`), `../CB-Agent/lib/l10n/display_strings.dart`

Inventory IDs: INV-BILL-078, INV-BILL-097, INV-BILL-098

### US-BILL-025: Send the payment QR to the display over the internet
Status: Implemented

As a shop owner or employee with billing access, I want the payment QR to reach the display over the internet too, so that it works from a web browser and where Wi-Fi keeps the devices apart.

Acceptance criteria:
- Success: Given both devices are online and paired, when I open, change or close the payment QR, then the display follows over the internet.
- Success (web browser): Given C-BILLINGS runs in a browser, when I scan its pairing QR with the agent app, then the two are paired over the internet only.
- Success (Wi-Fi lost): Given the display was connected by Wi-Fi, when Wi-Fi is lost but both are online, then the QR still arrives over the internet.
- Success (older pairing): Given a display that was paired before this route existed, when it connects by Wi-Fi or Bluetooth, then it learns the internet channel without a new scan.
- Success (status): Given the server accepted this device and no display is connected directly, when I look at Remote QR, then "Ready. The QR also reaches the agent app over the internet" is shown.
- Validation: Given a QR that is older than 10 minutes, when the display opens the internet route, then this QR is not shown.
- Errors: Given there is no internet or the server refuses, when I open the payment QR, then Wi-Fi and Bluetooth go on as before and the cashier does not wait.
- Errors (web browser): Given a display that was paired with C-BILLINGS in a browser, when it is disconnected and I tap the i icon, then the popup says "Check the internet on this phone, and open C-BILLINGS in the browser." in English, Hindi or Marathi, whatever the state of Wi-Fi and Bluetooth.
- Empty states: Given the cashier app was closed with an open QR, when it starts again, then its first message removes that QR from the display.
- Permissions: Given the secret channel, then the agent app can read it without an account. Only the account that made the channel can change or delete it, and nobody can list channels.

Business rules:
- The channel is a random number per account and device. It always holds only the last message: shop name, amount, UPI QR, name of the bill or order, and the pairing code.
- The internet route stays open next to Wi-Fi and Bluetooth. After an error or a refusal the display tries it again after about 15 seconds.
- The status "Ready" does not say that a display is connected. The display shows no "Disconnected" while it is online itself, also when the cashier app is closed (see Q-049).
- A pairing QR without a network address counts as one from a browser. A phone or computer that had no network address when its pairing QR was scanned therefore gets the same advice, and this pairing uses only the internet until a new scan.
- It works only after the new server rule for this data is published, and with the new version of both apps.
- Bills, stock and ledger are not used.

Source: `lib/core/customer_display/customer_display_cloud.dart` (`CustomerDisplayCloud.channel`, `send`), `lib/core/customer_display/customer_display_link.dart` (`CustomerDisplayLink._openChannel`, `_sendCloud`, `_hello`, `isCloudReady`), `lib/core/customer_display/customer_display_protocol.dart` (`CustomerDisplayProtocol.pairingUri`, `parsePairing`), `firestore.rules`; agent app: `../CB-Agent/lib/link/display_cloud.dart` (`watchCloudChannel`), `../CB-Agent/lib/link/display_link.dart` (`DisplayLink._openCloud`, `_onCloud`, `_saveCloud`), `../CB-Agent/lib/l10n/display_strings.dart` (`DisplayStrings.connectHint`), `../CB-Agent/lib/ui/display_home.dart`

Inventory IDs: INV-BILL-079, INV-BILL-080, INV-BILL-081

### US-BILL-026: See the payment QR on a display of any screen size
Status: Implemented

As a shop owner, I want the QR agent app to fit the screen of the device I use as display, so that customers can always scan the whole QR.

Acceptance criteria:
- Success: Given a payment QR on the display, when the screen is a phone, tablet or TV, then the whole QR and the amount are visible without scrolling.
- Success (sideways): Given a screen that is wider than high, when the QR is shown, then it stands beside the amount and the texts. The shop name and bill number are centred above.
- Success (very small screen): Given an upright screen with very little height, when the QR is shown, then the white card has only the amount, the QR and "visit : www.cbillings.com". The shop name and bill number are centred above.
- Success (large text): Given the phone uses large text, when a payment QR is shown, then the text on this screen does not grow. On the waiting and pairing screens it grows to at most 1.3 times the normal size.
- Success (waiting screen): Given a short screen, when no QR is open, then the waiting screen can be scrolled.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given the payment has no shop name, or no bill or order name, when the QR is shown, then that line is left out.
- Permissions: None in code.

Business rules:
- The payment screen is green with a white card for the amount, the QR and the texts. It does not scroll: the QR is the largest square that fits in the space the other parts leave free.
- Side by side is used when the screen is more than 1.1 times as wide as high. The QR then takes at most half of the width.
- An upright screen of less than 420 points high gets the layout for very small screens.
- A line that is too long becomes smaller, so that it stays on one line.
- The pairing screen puts the camera beside the help when the free space is more than 1.3 times as wide as high. There the help can be scrolled.
- On an upright pairing screen the steps and the hint are hidden when less than 500 points of height are free, so that the camera keeps its space. Below 320 points the card for an expired pairing shows only its title.
- The QR has the same turning glass border as the payment QR in the cashier app (US-BILL-005), once in 4 seconds. It stands still when animations are switched off on the phone. The QR itself does not move.
- On a big screen the card of the waiting screen is at most 420 points wide and 760 high. With offers it may be 520 wide and 980 high.
- Amount, QR content and pairing are not changed by the layout.

Source: `../CB-Agent/lib/ui/display_home.dart` (`_DisplayHomeState.build`, `_PayScreen._buildTall`, `_buildWide`, `_buildTiny`, `_buildQr`, `_ScrollWhenShort`, `_PairScreenState._buildTall`, `_buildWide`), `../CB-Agent/lib/ui/glass_qr_frame.dart` (`GlassQrFrame`)

Inventory IDs: INV-BILL-083, INV-BILL-084

### US-BILL-027: Add a photo offer to the display
Status: Implemented

As a shop owner, I want to add a product photo with its price in the QR agent app, so that customers see my offers while they wait.

Acceptance criteria:
- Success: Given the waiting or pairing screen of the agent app, when I press and hold it, then the Offers page opens. "Add offer" opens the form with Photo selected.
- Success (save): Given a photo from the gallery, a product name, a price and "Change after (seconds)", when I tap "Save offer", then the offer is added at the end of the list. A discount can be added too (US-BILL-031).
- Success (another photo): Given a chosen photo, when I tap "Choose another photo" and pick one, then it replaces the first.
- Success (changing the type): Given I chose a photo, when I switch to Video, then the chosen photo is removed from the form.
- Validation: Given the photo or name is missing, the price is not more than 0 or the seconds are less than 1, when I save, then "Add image, product name, price, and seconds (1 or more)." appears.
- Errors: Given the file or offer cannot be saved, for example when the storage is full, then "Could not save the file. Check the free storage on this phone." appears.
- Empty states: Given no offers, when I open the page, then "No offers yet. Long press and hold the landing screen to add a product." is shown.
- Permissions: None in code. Everybody who holds the display can open the page (see Q-082).

Business rules:
- The seconds start at 5.
- Offers are stored only on this device. They are not sent to C-BILLINGS and stay after Unpair.
- The page and messages are in English, Hindi or Marathi.
- Offers from before the videos were added are kept as photo offers. Offers from before the discounts were added are kept without a discount.
- "Save offer" and the error text stay visible at the bottom, also while the keyboard is open.
- The price of an offer is only an advertisement. Bills, product prices, the payment QR, stock and ledger do not use it.
- When a payment QR arrives while the form is open, the form closes without a question (US-BILL-022). An offer that was not saved is lost, for photos and videos. If the gallery of the phone is open, it covers the QR until it is closed.

Source: `../CB-Agent/lib/ui/offers_page.dart` (`OffersPage`, `OfferEditorPage`, `_OfferEditorPageState._pick`, `_save`), `../CB-Agent/lib/offers/offer_store.dart` (`OfferStore.load`, `add`, `saveImageFile`), `../CB-Agent/lib/offers/offer_product.dart` (`OfferProduct`), `../CB-Agent/lib/ui/display_home.dart` (`_DisplayHomeState._openOffers`), `../CB-Agent/lib/l10n/display_strings.dart`

Inventory IDs: INV-BILL-085, INV-BILL-086, INV-BILL-087, INV-BILL-088, INV-BILL-089

### US-BILL-028: Add an advertisement video to the display
Status: Implemented

As a shop owner, I want to add a video in the QR agent app, so that the display can play my advertisement.

Acceptance criteria:
- Success: Given "Add offer" with Video selected, when I choose a video from the gallery, then it plays in the form. "Save offer" adds it to the offers.
- Success (another video): Given a chosen video, when I tap "Choose another video" and pick one, then it replaces the first.
- Success (sound): Given the switch "Play with sound", when I turn it on, then the video plays with sound, also on the display.
- Validation: Given no video, or a typed price that is not more than 0, when I save, then "Add a video. If you enter a price, it must be more than 0." appears.
- Validation (still opening): Given the video is still being opened, when I tap "Save offer", then nothing happens.
- Errors: Given the phone cannot play the video, when I choose it, then "This phone cannot play this video. Try an MP4 video." appears and it cannot be saved.
- Errors (storage): Given the video cannot be copied, then "Could not save the file. Check the free storage on this phone." appears.
- Empty states: Given no video was chosen, then "Tap to add a video from the gallery" is shown.
- Permissions: Same as US-BILL-027.

Business rules:
- Product name, price and discount (US-BILL-031) are optional. "Play with sound" is off at first.
- A payment QR that arrives closes the form, as for a photo (US-BILL-027). The copy of a video that was not saved is deleted.
- There is no field for seconds. The form says "The whole video plays, then the next offer is shown."
- The app keeps its own copy of the video on the device. There is no limit for size or length. A video that needs more than 20 seconds to open counts as one that cannot be played.
- In the list a video without a name is called "Video". The list shows its length in whole seconds, rounded up.

Source: `../CB-Agent/lib/ui/offers_page.dart` (`_OfferEditorPageState._setType`, `_pick`, `_save`, `_buildMedia`), `../CB-Agent/lib/ui/offer_video.dart` (`OfferVideo`), `../CB-Agent/lib/offers/offer_store.dart` (`OfferStore.saveVideoFile`)

Inventory IDs: INV-BILL-090, INV-BILL-091, INV-BILL-092

### US-BILL-029: Show the offers on the waiting display
Status: Implemented

As a shop owner, I want the display to show my photos and videos in turn while no payment is open, so that customers see my offers.

Acceptance criteria:
- Success (photo): Given two or more offers, when a photo has been shown for its seconds, then the next offer follows. After the last one the first comes again.
- Success (video): Given two or more offers, when a video has played to its end, then the next offer follows.
- Success (one offer): Given one offer, then a photo stays and a video repeats.
- Success (payment): Given a video is playing, when a payment QR arrives, then the video stops and the QR is shown. After the QR is closed the offers start again from the first.
- Success (other page): Given the Offers page is open, then the video on the waiting screen pauses. It goes on when the page is closed.
- Validation: None in code.
- Errors: Given a video that cannot be played, when its turn comes, then a "no video" picture is shown and the next offer follows after about 3 seconds. A photo that cannot be read shows a picture symbol.
- Empty states: Given no offers, then the usual animated waiting screen is shown.
- Permissions: None in code.

Business rules:
- Offers are shown in the order in which they were added.
- The name and price are below the photo or video. The price is shown with 2 decimals, only when it is more than 0. A discount is shown as in US-BILL-031.
- A video is shown whole, with black edges when needed. A photo fills the space and can be cut off at the edges.
- The offer card fills the free height of the waiting screen.
- When animations are switched off on the phone, the offers still change, but without fading.
- When a payment QR arrives while the Offers page is open on the display, that page is closed (US-BILL-022).

Source: `../CB-Agent/lib/ui/offer_carousel.dart` (`OfferCarousel`), `../CB-Agent/lib/ui/offer_video.dart` (`OfferVideo`), `../CB-Agent/lib/ui/display_home.dart` (`_IdleScreen`, `_LandingCard`)

Inventory IDs: INV-BILL-093, INV-BILL-094

### US-BILL-030: Delete an offer from the display
Status: Implemented

As a shop owner, I want to delete an offer in the QR agent app, so that customers no longer see it.

Acceptance criteria:
- Success: Given the Offers page, when I tap the bin beside an offer, then a window asks "Delete this offer?" with the name of the offer and "It will no longer show on the landing screen." When I tap Delete, then the offer and its photo or video file are deleted.
- Success (cancel): Given that window, when I tap Cancel or beside it, then the offer stays.
- Success (payment): Given that window is open, when a payment QR arrives, then the window closes and the offer stays.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given I deleted the last offer, then the text for no offers is shown (US-BILL-027).
- Permissions: Same as US-BILL-027.

Business rules:
- A deleted offer cannot be brought back.

Source: `../CB-Agent/lib/ui/offers_page.dart` (`OffersPage._confirmDelete`), `../CB-Agent/lib/offers/offer_store.dart` (`OfferStore.remove`)

Inventory IDs: INV-BILL-095, INV-BILL-106

### US-BILL-031: Show a discount on an offer
Status: Implemented

As a shop owner, I want to give an offer a discount percent, so that customers see at once how much they save.

Acceptance criteria:
- Success (form): Given a price of 100 in the form of an offer, when I type 20 in "Discount %", then the form shows the offer price ₹80.00, the old price ₹100.00 struck out and "Customer saves ₹20.00". When a photo or video is chosen, a red ribbon with "20%" and "OFF" is shown at its top right.
- Success (display): Given a saved offer with a price and a discount, when its turn comes on the waiting screen, then a red ribbon with "20%" and "OFF" is at the top right of the offer card. Below the photo or video are the new price, large, and the old price struck out. A yellow label at the lower edge says how much is saved, for example "You saved ₹20".
- Success (video without a price): Given a video with a discount but no price, when it is shown, then only the ribbon is shown, without a price or the yellow label.
- Validation: Given a discount that is not more than 0 and less than 100, when I type or save it, then "Discount must be more than 0 and less than 100." appears and the offer is not saved.
- Errors: Same as US-BILL-027 and US-BILL-028.
- Empty states: Given no discount, then only the price is shown, as before.
- Permissions: Same as US-BILL-027.

Business rules:
- Offer price = price x (100 - discount) / 100, rounded to 2 decimals. The saving is the price minus the offer price. The offer price must still be more than 0 after rounding, otherwise the offer is not saved.
- Without a discount the price is kept as typed.
- The discount can have decimals. It is rounded to 2 decimals before it is checked, shown and saved: 33.333 becomes 33.33, and 99.999 or 0.001 is refused. It is shown without zeros at the end, for example "12.5%".
- The yellow label shows the price minus the offer price. Paise are shown only when there are any, for example "₹135" or "₹12.50".
- The list on the Offers page shows both prices and the discount as a small label, for example "20% OFF".
- The texts are in English, Hindi or Marathi.
- The discount is only an advertisement. The cashier has to give it on the bill; bills, the payment QR, stock and ledger do not use it.

Source: `../CB-Agent/lib/offers/offer_product.dart` (`OfferProduct.discounted`, `percentText`), `../CB-Agent/lib/ui/offers_page.dart` (`_OfferEditorPageState._percent`, `_save`, `_buildSummary`, `_OfferCard`), `../CB-Agent/lib/ui/offer_price.dart` (`DiscountRibbon`, `SavedPill`, `DiscountBadge`, `OfferPriceLine`), `../CB-Agent/lib/ui/offer_carousel.dart` (`OfferCarousel`), `../CB-Agent/lib/offers/offer_store.dart` (`OfferStore.load`)

Inventory IDs: INV-BILL-102, INV-BILL-103, INV-BILL-104, INV-BILL-107

### US-BILL-032: Change a saved offer
Status: Implemented

As a shop owner, I want to change an offer on the display, so that I need not delete it and add it again.

Acceptance criteria:
- Success: Given the Offers page, when I tap an offer or its pencil, then "Edit offer" opens with everything that was saved. "Save offer" stores the changes and the offer keeps its place in the list.
- Success (another file): Given I chose another photo or video, when I save, then the old file is deleted from the device.
- Success (leaving): Given I changed something, when I leave the page without saving, then the offer stays as it was. There is no question.
- Validation: Same as US-BILL-027, US-BILL-028 and US-BILL-031.
- Errors: Given the changes cannot be saved, then "Could not save the file. Check the free storage on this phone." appears and the page stays open.
- Empty states: None in code.
- Permissions: Same as US-BILL-027.

Business rules:
- An offer with a discount opens with the price before the discount.
- A payment QR that arrives closes the page, and changes that were not saved are lost (US-BILL-022).

Source: `../CB-Agent/lib/ui/offers_page.dart` (`OffersPage._openEditor`, `_OfferCard`, `_OfferEditorPageState.initState`, `_save`), `../CB-Agent/lib/offers/offer_store.dart` (`OfferStore.update`)

Inventory IDs: INV-BILL-105

### US-BILL-033: Change the language of the paired display
Status: Implemented

As a shop owner, I want to change the language of the QR agent app while it is paired, so that customers can read it and I need not pair again.

Acceptance criteria:
- Success: Given the waiting screen of the agent app, when I tap the logo and choose English, हिन्दी or मराठी beside the language label in the popup, then the popup and the screen behind it change at once.
- Success (still paired): Given I chose a language, when I tap Cancel or beside the popup, then the display stays paired and keeps the new language.
- Success (payment QR): Given a chosen language, when a payment QR arrives, then the fixed texts of the payment screen are in that language only.
- Success (restart): Given a chosen language, when the agent app is started again, then it uses that language.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given no language was ever chosen, then the agent app is in English.
- Permissions: None in code. Everybody who holds the display can open the popup.

Business rules:
- The language can be chosen in this popup and on the pairing screen (US-BILL-021). It is the same setting.
- It is a setting of the display. The language of the cashier app has no effect on it.
- The popup is the one to unpair (US-BILL-024). No text on the waiting screen says that the logo opens it. While a payment QR is shown the language cannot be changed.

Source: `../CB-Agent/lib/ui/display_home.dart` (`_DisplayHomeState._confirmUnpair`, `_LanguagePill`, `_PayScreen`), `../CB-Agent/lib/link/display_link.dart` (`DisplayLink.setLanguage`), `../CB-Agent/lib/l10n/display_strings.dart` (`DisplayStrings`)

Inventory IDs: INV-BILL-108

### US-BILL-034: Settle returned goods with what the customer paid
Status: Implemented

As a shop owner or employee, I want a return to lower the pending amount first and to pay back only money that was received, so that a returned bill leaves nothing owed that is not real.

Acceptance criteria:
- Success (whole bill): Given a bill of 5000 with 3000 paid, when all goods are returned, then the 2000 pending is cleared, 3000 is paid back to the customer, and the bill ends with 0 paid and 0 pending.
- Success (part): Given a bill of 5000 for 5 pieces with 3000 paid, when 1 piece is returned, then 1000 is taken off the pending amount and nothing is paid back. The bill then has 3000 paid and 1000 pending.
- Success (service charge): Given a bill with an item of 200, a service charge of 25 and a discount of 25, so a total of 200, with 160 paid, when everything is returned, then its value is 200: 40 is cleared from pending, 160 is paid back, and the customer is back at the balance from before the bill.
- Success (only the product): Given an unpaid bill with an item of 200 and a service charge of 50, when only the item is returned, then 50 stays pending. When the service charge is returned too, then nothing is pending.
- Success (bill list): Given returned goods, when I look at the sales total of the bill list, then the same value is taken off.
- Success (preview): Given the return page of a bill, when I choose quantities, then "Refund to customer (paid amount)" shows the money to pay back, and "Cleared from pending" the part taken off the pending amount.
- Success (after a sync): Given a returned bill, when it is sent and downloaded again, also on another device, then its amounts stay as they were and it is not due again.
- Validation: Given more is returned than is left on a line of the bill, when I confirm, then the return is refused. How quantities are chosen is described in US-BILL-038.
- Errors: Given the bill cannot be matched with the ledger when the page opens, then no message is shown and the page uses the amounts saved on the bill.
- Empty states: Given a bill without a customer, then there is no ledger and the amounts saved on the bill are used.
- Permissions: None in code for this step.

Business rules:
- Value of a returned product = selling price x returned quantity x charged share. Charged share = (total of the bill - extra charges - service charges) / total of the products before discount and tax, not below 0.
- A returned service charge counts with its own amount, without a share of discount or tax.
- Labour and other extra charges are not paid back. After a full return, the part of them that was not paid stays due.
- The return page, the saved return, the bill list and the dashboard (US-DASH-002) use the same value. The GST reports and the printed amount per item do not (see Q-097).
- The pending amount of the bill is cleared first. Only the rest is paid back, at most what was paid.
- Before the split, the bill is matched with the ledger of the customer: when the return page opens and again when the return is saved. This also corrects a bill that has less saved than was paid for it (US-CUST-002).
- Only the cleared pending amount changes what the customer owes. Money that was paid back does not lower older debts.
- When a downloaded bill has no paid and pending amount, they are filled in from its status, but only for the goods that were not returned.
- Balances that became negative through a return in an older version are not corrected (see Q-096).

Source: `lib/features/billing/presentation/pages/return_bill_page.dart` (`_ReturnBillPageState._matchBillWithLedger`, `_settlement`), `lib/core/services/inventory_integration_service.dart` (`InventoryIntegrationService.processReturn`), `lib/features/billing/domain/utils/return_settlement.dart` (`ReturnSettlement.forBill`, `split`), `lib/features/billing/offline/entities/bill_entity.dart` (`BillEntity.returnedValue`, `chargeRatioOf`, `fromServer`), `lib/features/billing/domain/entities/bill.dart` (`Bill.refundFor`, `totalReturnedAmount`), `lib/features/billing/domain/sale_return_math.dart` (`SaleReturnMath.productRatio`), `lib/features/billing/presentation/pages/bills_list_page.dart` (`_BillsListPageState._calculateFilteredStats`), `lib/features/billing/offline/controllers/bill_offline_controller.dart` (`BillOfflineController.importFromServer`)

Inventory IDs: INV-BILL-109, INV-BILL-110, INV-BILL-111, INV-BILL-113

### US-BILL-035: Take a deleted bill out of the ledger of its customer
Status: Implemented

As the system, I want to remove only the ledger entries of the deleted bill, so that no other customer gets a wrong or negative balance.

Acceptance criteria:
- Success: Given a bill with a customer, when it is deleted, then its entries (bill, payments and returns) are removed from the ledger of this customer and the balance is calculated again.
- Success (same number): Given another customer has older entries with the same number as this bill, for example "local_5" from before a new sign-in, when the bill is deleted, then those entries and that balance stay.
- Success (payment without a bill): Given money was applied to the bill from a payment that names no bill, when the bill is deleted, then an adjustment for that amount is added to the ledger.
- Validation: None in code for this step.
- Errors: Given the ledger entries cannot be removed, when I delete the bill, then the bill is not deleted.
- Empty states: Given a bill without a customer, when it is deleted, then only entries with its number in the cloud are removed.
- Permissions: None in code for this step.

Business rules:
- How an entry finds its bill is described in US-CUST-009.

Source: `lib/features/billing/offline/controllers/bill_offline_controller.dart` (`BillOfflineController.deleteBill`), `lib/features/customer/offline/controllers/customer_transaction_offline_controller.dart` (`CustomerTransactionOfflineController.reverseTransactionsForBill`, `_ledgerRowsOfBill`)

Inventory IDs: INV-BILL-112

### US-BILL-036: Replace products of a bill with new ones
Status: Implemented

As a shop owner or employee with billing access, I want to take products back and bill new ones in one step, so that only the difference is received from or paid to the customer.

Acceptance criteria:
- Success (open): Given a bill with products that can still be returned, when I open its details, then "Replace Products" is shown below "Sales Return". It opens the return page with the title "Replace Products", "Return Credit" instead of the refund, and the button "Choose New Products".
- Success (new products): Given I chose what comes back, when I tap "Choose New Products", then a separate billing page opens with the customer of the old bill filled in. The cart in the Billing tab stays as it is.
- Success (summary): Given that page, when I add products, then a card at the top shows the old bill with the returned products and quantities in the unit that was sold (US-BILL-038), "Cleared from pending", "Return Credit", "New Products" and the difference.
- Success (receive): Given a bill of 200 with 160 paid, when everything is returned and the new products cost 300, then 40 is cleared from pending, the credit is 160 and "Receive From Customer" shows 140. The "Record payment" sheet asks for 140, as full payment, partial payment or Pay later.
- Success (pay back): Given the same bill, when the new products cost 50, then "Pay To Customer" shows 110. After Print a question with this amount appears instead of the sheet, and "Confirm & print" saves.
- Success (equal): Given the credit and the new products are equal, then "No Amount To Receive Or Pay" is shown.
- Success (saved): Given I confirmed, when saving ends, then the return and the new bill are saved, the preview of the new bill opens, and after it the pages of the replacement close.
- Success (going back): Given nothing was confirmed, when I leave the billing page, then nothing is saved and my choice of returned products is still there.
- Validation: Given no product is chosen to come back, then the billing page does not open. The new bill has the same checks as any bill, such as stock (US-BILL-001).
- Errors (changed): Given the credit of the old bill changed in the meantime, when I tap Print, then "The old bill has changed. Check the amounts and try again." appears, the new amounts are shown and nothing is saved.
- Errors (returned): Given the products were returned in the meantime or the bill is gone, when I tap Print, then "These products can no longer be returned. Open the old bill again." appears and nothing is saved.
- Errors (saving): See US-BILL-037.
- Empty states: Given a bill without a customer, then it can be replaced too. The difference is then recorded as paid in full (US-BILL-008), but an amount to pay back is asked first.
- Permissions: Same as US-BILL-001 for opening the bills. There is no separate right for replacing.

Business rules:
- The return is a normal return with the same split (US-BILL-034): the pending amount is cleared first, and the credit is the money that was paid.
- To receive = new total - credit. To pay back = credit - new total. An amount up to 0.009 counts as nothing.
- The return is saved first, with the stock back, then the new bill. The credit pays the new bill first, then the payment that was chosen.
- In the ledger the credit is a payment on the new bill, "Return credit from <old bill number>", with the method Other. It does not count as collected money (US-DASH-003, US-CUST-010).
- The new bill gets a note in English with the old bill number, the returned products, the credit and the amount paid back.
- The payment QR before saving asks for the difference only.
- Holding a bill is not offered here.
- The returned stock is counted only after saving. To replace a product with the same product, one must already be in stock (see Q-098).
- For the ledger text of the return see Q-099.

Source: `lib/features/billing/presentation/pages/bills_list_page.dart` (`_BillDetailsDialogState._buildReturnBillButton`, `showBillDetailsView`), `lib/features/billing/presentation/pages/return_bill_page.dart` (`_ReturnBillPageState._chooseNewProducts`), `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._startReplacement`, `_checkReplacement`, `_confirmNothingToCollect`, `_dueNow`, `_saveBill`), `lib/features/billing/domain/utils/bill_replacement.dart` (`BillReplacement`), `lib/features/billing/presentation/widgets/bill_replacement_summary.dart` (`BillReplacementSummary`), `lib/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart` (`applyBillPostPrintPayment`)

Inventory IDs: INV-BILL-114, INV-BILL-115, INV-BILL-116, INV-BILL-117, INV-BILL-118, INV-BILL-119

### US-BILL-037: Finish a replacement when the new bill was not saved
Status: Implemented

As a shop owner or employee with billing access, I want to print again after an error, so that the products are not returned twice and the credit is not lost.

Acceptance criteria:
- Success: Given the return was saved but the new bill was not, when I tap Print again, then only the new bill is saved, with the same credit.
- Success (leaving): Given the same case, when I go back to the old bill, then it shows the products as returned.
- Validation: None in code.
- Errors: Given the new bill fails after the return, then "The return is saved, but the new bill is not. Print the new bill again, or pay the return credit back to the customer." appears with the reason, and the cart stays.
- Errors (return): Given the return itself fails, then the error is shown and no new bill is saved.
- Errors (payment): Given the new bill is saved but its payment is not, then the payment sheet asks for what is still due, as in US-BILL-004.
- Empty states: None in code.
- Permissions: Same as US-BILL-036.

Business rules:
- The page remembers the saved return only while it is open. After leaving, the credit is not used for another bill and has to be paid back by hand.

Source: `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._saveBill`), `lib/features/billing/domain/utils/bill_replacement.dart` (`BillReplacement.saveReturn`), `lib/features/billing/presentation/pages/return_bill_page.dart` (`_ReturnBillPageState._chooseNewProducts`)

Inventory IDs: INV-BILL-120

### US-BILL-038: Choose the returned quantity in the unit that was sold
Status: Implemented

As a shop owner or employee, I want to count returned goods in the unit I sold them in, so that nobody returns more than was sold.

Acceptance criteria:
- Success: Given 1 Strip of 10 tablets was sold, when I tap plus on the return page, then the quantity is 1 and does not go higher.
- Success (texts): Given this line, when I look at it, then the sold, returned and returnable quantities and the button "All" are in strips, for example "1 Strip". The totals, the confirmation and the summary of a replacement (US-BILL-036) use strips too.
- Success (loose pieces): Given this line, when I choose "Tablet" instead of "Strip", then plus and minus change the quantity by 1 tablet, up to the 10 that were sold.
- Success (back to the pack): Given 9 loose tablets are chosen, when I choose "Strip" again, then the tablets that make no whole strip are dropped and the quantity is 0.
- Success (same product twice): Given a bill with two lines of the same product, 5 pieces and 1 piece, when I choose quantities, then each line has its own quantity and limit, and the return is saved on the right line.
- Validation: Given all of a line is chosen, when I tap plus, then nothing changes.
- Errors: Given more is requested than is left when the return is saved, then it is refused (US-BILL-034).
- Empty states: Given a line sold in single pieces, then there is no choice of unit. Given a line that was fully returned, then it has no buttons.
- Permissions: None in code for this step.

Business rules:
- The choice of unit appears only on lines sold as a pack, when the sold quantity is a whole number of packs.
- Lines sold by gram or millilitre have no choice of unit here. Their quantities are shown in the unit of the product.
- A line sold in a second unit, such as Feet, is always counted in that unit, without a choice (US-BILL-044).
- Loose pieces are named by their own unit when they make no whole pack, for example "3 Tablet".
- When less than a pack is left, plus in the pack unit chooses the rest and shows a part of a pack, for example 0.7.
- The totals add up all lines, each counted in the unit it was sold in.
- Refund, stock and ledger are still calculated in the smallest unit.
- A line without its own number, or with the number of an earlier line, is told apart by its place in the bill.
- The print shows the returned quantity of a pack in the smallest unit, and of a second unit in that unit. The bill details always show the smallest unit (see Q-100).

Source: `lib/features/billing/domain/utils/return_line_quantity.dart` (`ReturnLineQuantity`), `lib/features/billing/presentation/pages/return_bill_page.dart` (`_ReturnBillPageState._buildItemRowWithQuantitySelector`, `_returnUnitChip`, `_selectAllItems`), `lib/features/billing/presentation/widgets/bill_replacement_summary.dart` (`BillReplacementSummary`), `lib/features/billing/offline/entities/bill_entity.dart` (`BillItemEmbedded.lineKeys`), `lib/features/billing/domain/entities/bill.dart` (`Bill.fromBillEntity`), `lib/core/services/inventory_integration_service.dart` (`InventoryIntegrationService.processReturn`)

Inventory IDs: INV-BILL-121, INV-BILL-122, INV-BILL-123

### US-BILL-039: Make a bill on one wide page on web and desktop
Status: Implemented

As a shop owner or employee with billing access on web, Windows or macOS, I want items, customer and payment on one page, so that I finish a bill without opening other pages.

Acceptance criteria:
- Success: Given a window at least 980 wide, when I open Billing, then "New bill" is shown with a draft number, the items on the left, the customer below them, and the Bill summary on the right.
- Success (summary): Given items in the bill, when I look at the summary, then it shows Items, Subtotal, the discount, taxes, extra and service charges and round off if there are any, the Total, Full or Partial, "Paid via" (Cash, UPI, Card, Online, Cheque), "Print bill" and "Show payment QR".
- Success (discount and service charge): Given items in the bill, when I tap "+ Discount" or "+ Service charge" in the summary, then the discount field opens below it, or the page for a service charge opens.
- Success (medical shop): Given a medical shop, when I make a bill, then patient name, doctor name and Rx number stand next to the customer.
- Validation: Given Partial and no selected customer, when I look at the customer, then it says "Required" in red. With Full it says "Optional".
- Errors: Same as US-BILL-001.
- Empty states: Given no items, then a drawing of a receipt with "Scan the first item" is shown, "Add an item to print the bill" is above the buttons, and "Print bill" and "Show payment QR" are disabled.
- Permissions: Same as US-BILL-001.

Business rules:
- The draft number is "BILL-<yyyyMMdd>-DRAFT" with the date of today. It is not the number of the saved bill.
- Items counts pieces as the customer sees them: 1 strip of 10 counts as 1, and a weighed or measured line counts as 1.
- The customer card is shown only when the customer is switched on for bills, or bills go by phone number.
- Extra charges and the GST choice, if switched on, are below the items. Hold bill, if switched on, is above "Print bill".
- In a narrower window, and when products are replaced (US-BILL-036), the phone layout is used.
- The amounts are calculated as in the phone layout.
- In light mode the Total card has a pale tint of the colour chosen in the Theme drawer (US-CORE-003), with text in a dark shade of it. In dark mode it is dark with white text.
- A phone number that is too long for the card of the selected customer is shortened with dots. This is also so in the phone layout.

Source: `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._desktopBill`, `_buildDesktopBill`, `_desktopItemsCard`, `_desktopDetailsCard`, `_buildDesktopSummaryCard`, `_desktopTotal`, `_buildSelectedCustomerCard`, `_desktopAmountLines`, `_buildDesktopEmptyBill`), `lib/features/billing/presentation/widgets/bill_items_desktop_table.dart` (`billItemsPieceCount`), `lib/core/ui/desktop_canvas.dart` (`DesktopCanvas.wide`)

Inventory IDs: INV-BILL-124, INV-BILL-125, INV-BILL-126

### US-BILL-040: Add a product by barcode, code or name in one box on web and desktop
Status: Implemented

As a shop owner or employee with billing access on web, Windows or macOS, I want one box for the scanner and for typing, so that I can start at once.

Acceptance criteria:
- Success (ready): Given the wide billing page (US-BILL-039), when I open Billing, then the cursor is in the box and a USB scanner can be used at once.
- Success (code): Given a barcode or product code, when I scan or type it and wait a moment or press Enter, then the product is added, or its batches are shown to choose from.
- Success (exact name): Given exactly one product with the typed name, when I press Enter, then it is handled as if I had scanned it.
- Success (part of a name): Given the text looks like a name, when I press Enter or tap "Add item", then Add Items opens with the text already searched (US-BILL-017). This also works for a company, a composition or a typing mistake.
- Success (typing slowly): Given the text looks like a name, when I stop typing, then it stays in the box and no message appears.
- Success (empty box): Given the box is empty, when I tap "Add item", then Add Items opens with the whole list. The barcode icon in the box opens the scanner window.
- Validation: Given the product has no stock, when I add it, then "<product> <out of stock>" is shown and the box is emptied.
- Errors: Given an unknown barcode or code, when I press Enter or stop typing, then "Product not found" with the text is shown and the box is emptied.
- Empty states: Given no items, then the text below "Scan the first item" says that the scanner is ready, or, when the cursor is not in the box, that I must click it first.
- Permissions: Same as the billing page.

Business rules:
- Without Enter, the text is looked up after 0.8 seconds, or after 0.2 seconds from 8 characters on. This pause never adds a product by name and never opens Add Items.
- A text looks like a name when it has no digit, has a space, or is part of a product name, also if it is digits only, such as "650". Any other text is taken as a code.
- Barcodes and product codes come first. If "650" is also a product code, that product is added.
- The code of a printed bill opens that bill (US-BILL-050).
- Capital letters make no difference in a name.

Source: `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState.didChangeDependencies`, `_desktopSearchRow`, `_addProductByIndexNoOnPage`, `_onPageIndexNoChanged`, `_productNamed`, `_matchesProductName`, `_showAddItemsPopup`), `lib/features/billing/presentation/widgets/billing_add_items_widgets.dart` (`AddItemsBottomSheet`)

Inventory IDs: INV-BILL-127, INV-BILL-128, INV-BILL-129

### US-BILL-041: Edit the lines of a bill in the table on web and desktop
Status: Implemented

As a shop owner or employee with billing access on web, Windows or macOS, I want to change quantity and price in the row, so that I need no other window.

Acceptance criteria:
- Success (quantity): Given a line, when I tap minus or plus or type a quantity, then the quantity and amount change (US-BILL-011).
- Success (price): Given a line, when I click the price, type a new one and press Enter or leave the field, then the price and amount change.
- Success (batch kept): Given a line with a batch, expiry date and inner unit, when I change its quantity, price or token, then these stay on the line.
- Success (remove): Given a line, when I tap its X, or minus until 0, then it is removed. When I tap the icon in the heading of the table, then all lines are removed at once, without a question.
- Validation: Given I type more than the stock, then the quantity becomes the highest possible. Given a price of 0, then a message asks for a valid price, and the line and the field keep the old price.
- Errors: None in code.
- Empty states: Given a line without batch and expiry, then the company is shown below the name, if there is one. Given I clear the quantity or type 0 and leave the field, then the old quantity comes back.
- Permissions: Same as the billing page.

Business rules:
- Batch and expiry (MM/yyyy) are below the name. An expiry date less than 90 days away, or already past, is bold and red-brown (rose in dark mode).
- A price that was only clicked keeps its exact value. It is not rounded to the 2 decimals on the screen.
- A price above the MRP is checked only when the bill is saved (US-BILL-012).
- The GST switch and the employee token have their own columns when they are switched on. The token is taken over with Enter (Q-104).

Source: `lib/features/billing/presentation/widgets/bill_items_desktop_table.dart` (`BillItemsDesktopTable`, `_QtyEditor`, `_PriceEditor`, `_TokenEditor`), `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._desktopItemsCard`)

Inventory IDs: INV-BILL-130, INV-BILL-131, INV-BILL-132, INV-BILL-133

### US-BILL-042: See the change to return for cash on web and desktop
Status: Implemented

As a shop owner or employee with billing access on web, Windows or macOS, I want to type the cash I was given, so that I know what to give back.

Acceptance criteria:
- Success: Given items in the bill, Full payment and Cash, when I type more than the total in "Cash received", then "Change to return" shows the difference.
- Success (too little): Given I type less than the total, then "Still to receive" shows the missing amount in red.
- Validation: Only digits and up to 2 decimals can be typed.
- Errors: None in code.
- Empty states: Given the field is empty, then the change is ₹0.00. Given no items, Partial, or another payment method, then the field is not shown.
- Permissions: Same as US-BILL-001.

Business rules:
- Change = cash received - amount to pay.
- It is only a help to calculate. The amount is not saved, does not change the bill, its payment or the ledger, and does not stop the bill from being printed.
- The field is emptied when the bill is cleared.

Source: `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._desktopCashChange`, `_clearBill`)

Inventory IDs: INV-BILL-134

### US-BILL-043: See the figures of the invoices in a bar on web and desktop
Status: Implemented

As a shop owner or employee with access to invoices on web, Windows or macOS, I want the main figures in one line, so that the list has more room.

Acceptance criteria:
- Success: Given the Invoices page, when it is loaded, then a bar shows Total Sales, Net Profit, Bills and Returns of the bills that match the search and filters.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given no bill matches, then the figures are 0.
- Permissions: Same as the Invoices page.

Business rules:
- Phones, tablets and Linux keep the card that can be folded.

Source: `lib/features/billing/presentation/pages/bills_list_page.dart` (`_BillsListPageState._buildStatsSection`), `lib/common_widgets/desktop_stat_bar.dart` (`DesktopStatBar`)

Inventory IDs: INV-BILL-135

### US-BILL-044: Sell a product in its second unit
Status: Implemented

As a shop owner or employee with billing access, I want to choose Meter or Feet for the same cable, so that the customer can buy in the unit they ask for.

Acceptance criteria:
- Success: Given a product kept in Meter that is also sold in Feet (US-PURC-009), when I add it to a bill, then I can choose Meter or Feet. It starts with Meter, unless the product has another default sales unit.
- Success (price): Given 15 per Meter and no price for Feet, when I choose Feet, then one Feet costs 4.57. If Feet has its own price, then that price is used.
- Success (change in the bill): Given the product is in the bill, when I tap the other unit on its line on the phone layout, then the quantity becomes 1 of that unit and the price changes with it.
- Success (stock): Given 10 Feet are sold, when the bill is saved, then 3.048 Meter are taken from stock.
- Success (papers): Given this bill, when it is printed, saved as PDF or listed in the Bill Report, then the quantity and rate are in Feet.
- Success (return): Given a line in Feet, when goods are returned, then they are counted in Feet (US-BILL-038).
- Validation: Given I type more Feet than the stock allows, then the limit is worked out in Feet.
- Validation (all that is left): Given 100 Meter in stock, when I type exactly the limit that is shown, 328.084 Feet, in Add Items or a quantity window, then it is accepted and exactly 100 Meter are sold.
- Validation (message): Given 100 Meter in stock and a line in Feet, when I add more than that on the bill line, by scan or code, or when the bill is saved, then the message names the limit in Feet, for example "<product> — Max stock: 328.084 Feet".
- Errors: None in code.
- Empty states: Given less than 1 Feet is left in stock, when I choose Feet, then the quantity is what is left. Given a product without a second unit, then there is no such choice.
- Permissions: Same as the billing page.

Business rules:
- Price of the second unit = its own price, or the price of the stock unit x its size, rounded to 2 decimals. Below 1 it is not rounded.
- Quantity, price, cost and batch are still saved in the stock unit, so profit and ledger are calculated as before.
- The choice does not depend on the setting for purchases (US-PURC-008).
- Quotations and orders do not offer the second unit.
- The limit is shown with 3 decimals. A typed quantity in the second unit that is over the stock by no more than 0.0005 of that unit counts as all that is left.
- The message with the limit in Feet is the same in the item table on web and desktop. Lines in other units keep their earlier message.

Source: `lib/features/billing/presentation/widgets/billing_add_items_widgets.dart` (`AddItemsBottomSheetState`, `BatchSelectionSheetState._linked`), `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._showAddItemsPopup`, `_buildInlineUnitSelector`, `_addProductByIndexNoOnPage`), `lib/features/billing/presentation/widgets/billing_line_item_widgets.dart` (`billItemUnitFactor`, `displayUnitSellPrice`, `catalogUnitSellPrice`), `lib/features/billing/domain/entities/bill_item.dart` (`BillItem.linkedUnitFactor`), `lib/features/inventory_management/domain/entities/product.dart` (`Product.linkedSaleUnits`), `lib/core/services/unit_catalog_service.dart` (`ProductUomConversion.salePriceFrom`), `lib/features/billing/domain/utils/return_line_quantity.dart` (`ReturnLineQuantity`), `lib/core/printing/models/print_bill_data.dart` (`PrintBillItem.linkedUnitFactor`), `lib/features/billing/data/services/bill_report_pdf_generator.dart` (`BillReportPdfGenerator`), `lib/core/services/inventory_integration_service.dart` (`InventoryIntegrationService.processBill`)

Inventory IDs: INV-BILL-136, INV-BILL-137, INV-BILL-138, INV-BILL-139

### US-BILL-045: Print a returned bill without its returns
Status: Implemented

As a shop owner or employee, I want to print a bill as it was before goods came back, so that the customer gets a copy of the original.

Acceptance criteria:
- Success: Given the details of a bill with returns, when I switch off "Include Returned Items in Print" and print the bill, then the sold quantities are printed without the returns, in the unit that was sold and with their GST.
- Validation: None in code.
- Errors: None in code for this choice.
- Empty states: None in code.
- Permissions: Same as the bill details.

Business rules:
- The choice is on when the details open. It is not saved.

Source: `lib/features/billing/presentation/pages/bills_list_page.dart` (`_BillDetailsDialogState._createPrintData`)

Inventory IDs: INV-BILL-140

### US-BILL-046: See new and changed bills in the list without a tap
Status: Implemented

As a shop owner or employee with access to invoices, I want the list of bills to follow every change, so that I always see the current bills of the shop.

Acceptance criteria:
- Success: Given the list is open, when a bill is saved, changed or deleted on this device, then the list and its figures change by themselves.
- Success (other device): Given a bill of another device is downloaded, when it is saved here, then it appears in the list if it matches the filters.
- Success (sync): Given I open the list, pull it down, or return from the details of a bill that I changed there, then the bills are synced once. When that sync ends, no other one follows from it.
- Success (keep filters): Given I chose filters or typed a search, when the list changes by itself, then they stay.
- Validation: None in code.
- Errors: Given the bills cannot be read after pulling down or after a change, then a message starting with "Error loading bills" is shown.
- Empty states: Given no bill matches, then "No bills found" is shown. On the cards "Clear filters" is below it when a search, a date range or a payment type is set. The table on a computer does not have it (US-BILL-048).
- Permissions: Same as the Invoices page.

Business rules:
- The list opens with the bills of today.
- On web, Windows and macOS the list waits while another section is open (US-CORE-015).
- Pulling down always loads every bill. The chosen dates only filter the list, so clearing them brings the other bills back.

Source: `lib/features/billing/presentation/pages/bills_list_page.dart` (`_BillsListPageState.initState`, `_setupInitialData`, `_loadBills`, `_showBills`, `_filterBills`, `_showBillDetails`, `_onPullRefresh`, `_buildBillsList`), `lib/features/billing/offline/controllers/bill_offline_controller.dart` (`BillOfflineController.watchAllBills`), `lib/common_widgets/pull_to_refresh.dart` (`PullToRefresh.syncAndReload`), `lib/features/billing/data/services/bill_sync_service.dart` (`BillSyncService.syncNow`)

Inventory IDs: INV-BILL-141, INV-BILL-142, INV-BILL-143

### US-BILL-047: Choose from the customers saved on this device
Status: Implemented

As a shop owner or employee with billing access, I want the customer list in Billing to come from my device, so that it is there at once, also without internet.

Acceptance criteria:
- Success: Given customers are saved on the device, when I open the customer list in Billing, then these customers are used and the server is not asked for the list.
- Success (other device): Given another device added a customer, when the sync has downloaded it (US-SYNC-003), then it is in the list.
- Validation: None in code.
- Errors: Given the device has no customers and the server cannot be reached, then the list stays empty and no message is shown.
- Empty states: Given the device has no customers, when I open the list, then the active customers are read from the server.
- Permissions: Same as the Billing page.

Business rules:
- The search by phone number while saving a bill still asks the server when the number is not found in the list (US-BILL-008).

Source: `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._loadCustomers`, `_showCustomerPicker`, `_searchCustomerByPhone`)

Inventory IDs: INV-BILL-144

### US-BILL-048: See my invoices in a table on a computer
Status: Implemented

As a shop owner or employee with access to invoices, I want my invoices in a table on a computer, so that I see what was sold and what came back.

The rules of every table (sorting, pages, ticking, Compact, Columns) are in US-CORE-017 to US-CORE-020.

Acceptance criteria:
- Success: Given the Invoices page in a wide window, when it opens, then the invoices of today are rows with Date and time, Bill No, Customer with the phone number below, Items, Payment type (US-BILL-055), Amount, Returned, Net Sales, Sync and Actions. The newest is first. The filters are in their own row below the search.
- Success (totals): Given the table, then Amount, Returned and Net Sales have totals. The total of Net Sales is the "Total Sales" in the bar above (US-BILL-043).
- Success (period): Given All, Today, This Week, This Month, This Year and Custom, when I choose one, then only invoices of that period are shown. Pressing the chosen one again shows all. Custom opens the calendar (US-CORE-013) and then shows the dates.
- Success (returns): Given the button "Returns", when I press it, then the period becomes All and only fully returned invoices are shown.
- Success (payment): See US-BILL-054.
- Success (search): Given a text in the search, then invoices stay with it in the customer name, phone number or bill number. A whole bill code opens its bill, and "Scan bill" in the bar asks for one (US-BILL-049).
- Success (buttons): Given a row, when I press print, then the bill opens in the preview. The QR button opens the payment QR.
- Success (open): Given a row, when I press it, then the details of the invoice open.
- Success (report): Given I sort by Date or Amount, when I make the Bill Report (US-BILL-007), then its bills are in that order.
- Validation: Given a preview is already opening, when I press print again, then nothing happens.
- Errors: Same as US-BILL-046.
- Empty states: Given no invoice matches, then "No bills found" is shown, without "Clear filters".
- Permissions: Same as the Invoices page.

Business rules:
- Amount is the invoice as it was made. A return does not change it. Net Sales is Amount less the returned value.
- "Returned" or "Partial Return" is by the bill number when goods came back. Partly returned invoices are not in the filter "Returns".
- An invoice without a customer name shows "Walk-in".
- Items is the number of lines. The tooltip shows the quantity.
- Sorting by another column does not change the report. For Amount, the table and the report both compare the final amount of the invoice.
- Discount is hidden at first. Date, Bill No, Net Sales and Actions cannot be hidden. There is no menu on a right-click.
- Custom shows dates only while they are applied. After "Returns" it says "Custom" again. On phones the chip still shows the earlier dates (see Q-142).

Source: `lib/features/billing/presentation/pages/bills_list_page.dart` (`_BillsListPageState._buildBillsTable`, `_buildTableFilters`, `_filterBills`, `_applySorting`, `_toggleReturnFilter`, `_setDateFilter`, `_calculateFilteredStats`, `_printBill`), `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` (`showBillPaymentQrSheet`)

Inventory IDs: INV-BILL-146, INV-BILL-147, INV-BILL-148, INV-BILL-149, INV-BILL-150

### US-BILL-049: Open a bill by the barcode printed on it
Status: Implemented

As a shop owner or employee with access to Invoices, I want to scan the barcode at the end of a printed bill, so that I find the bill at once when the customer comes back.

Acceptance criteria:
- Success (button): Given the Invoices page, when I press "Scan bill", then a window asks for the bill code. In the table on a computer it is a button in the bar. On phones and in narrower windows it is an icon in the empty search field.
- Success (phone): Given the window in the app on a phone, when I hold the barcode in front of the camera, then the bill details open. I can also type the code and press "Open bill".
- Success (computer): Given the window on web, macOS or Windows, then the cursor is in the field. When I scan with a USB reader, or type the code and press Enter or "Open bill", then the bill details open. There is no camera picture.
- Success (bill number): Given the window, when I type the whole bill number as this device shows it, then that bill opens.
- Success (search field): Given the search field of Invoices, when I scan or type a whole bill code, then the bill opens whatever period is chosen, and the field is emptied.
- Success (return page): Given the page to return a bill, when I search a bill code, then that bill is shown.
- Validation: Given the field is empty, when I press "Open bill", then nothing happens. Capital and small letters, and spaces before and after, make no difference.
- Errors: Given no bill has the code, when I use the window, then "No bill found with this code. If it was made on another device, wait for sync and try again." is shown and a sync starts. Given the camera cannot be used, then "The camera cannot be used. Type the code instead." is shown.
- Empty states: Given the search field and a code without a bill, then the list only says "No bills found". No sync starts.
- Permissions: Same as the Invoices page.

Business rules:
- The bill opens as it is saved now, also when it is old. Deleted bills are not found.
- When more than one bill has the code, "Two bills have this code. Choose one." is shown with the customer, number and amount of each. This is only possible when two devices made a bill in the same second. The page to return a bill takes the first one.
- The bill number can differ between devices, so a number printed by another device may not be found. The code is the same everywhere (US-PRNT-012).
- The camera reads only the kind of barcode printed on the bill, not the payment QR.
- While a code that was not found is in front of the camera, it is tried again every 3 seconds. A bill that arrives by sync in the meantime then opens without closing the window. Another code is tried at once.
- Scanning only finds and shows. Changes are made with Sales Return or Replace Products in the details (US-BILL-036).

Source: `lib/features/billing/presentation/widgets/bill_scan_sheet.dart` (`showBillScanSheet`, `findBillForCode`, `_BillScanState._onScan`, `_open`), `lib/features/billing/presentation/pages/bills_list_page.dart` (`_BillsListPageState._scanBill`, `_onSearchChanged`, `showBillDetailsView`), `lib/features/billing/offline/controllers/bill_offline_controller.dart` (`BillOfflineController.findBillsByCode`, `searchBills`), `lib/features/billing/domain/utils/bill_barcode.dart` (`BillBarcode.decode`), `lib/core/database/local_store.dart` (`loadBillsCreatedAt`), `lib/features/billing/presentation/pages/return_bill_page.dart`

Inventory IDs: INV-BILL-151, INV-BILL-152, INV-BILL-153, INV-BILL-154, INV-BILL-155

### US-BILL-050: Open an old bill while making a new one
Status: Implemented

As a shop owner or employee with access to Billing and Invoices, I want to scan an old bill on the billing page, so that I can look at it without losing the new bill.

Acceptance criteria:
- Success: Given the billing page, when I scan or type a bill code in the field for product codes, then the details of that bill open on top. The field is emptied.
- Success (back): Given the details opened this way, when I close them, then the new bill is as before.
- Validation: Given a product has the same code, then the product is added instead.
- Errors: Given no bill has the code, then "Product not found" with the code is shown, as for any unknown code.
- Empty states: None in code.
- Permissions: Given I have no access to Invoices, when I scan a bill code, then "Product not found" is shown.

Business rules:
- It does not work while products of a bill are being replaced (US-BILL-036).
- Only the bill code works here, not the bill number.
- The camera window for products does not know bill codes.

Source: `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._addProductByIndexNoOnPage`), `lib/features/billing/presentation/widgets/bill_scan_sheet.dart` (`findBillForCode`), `lib/core/access/access_control_service.dart` (`AccessControlService.canAccess`)

Inventory IDs: INV-BILL-156

### US-BILL-051: See the details of a bill on web and desktop
Status: Implemented

As a shop owner or employee, I want all details of a bill in one window on a computer, so that I can answer the questions of a customer.

Acceptance criteria:
- Success (top): Given web, macOS or Windows, when I open a bill, then a window shows the bill number, the date with time, its status, "Scan QR" and "Preview bill".
- Success (items): Given the window, then "Sold items" has each product with Quantity, Rate and Amount, and the number of products and units.
- Success (sum): Given the window, then below the items are the subtotal, the extra charges, the discount with its percentage, the tax, the round off and the bill total. Only lines the bill has are shown.
- Success (right side): Given the window, then the right side has the final amount, payment type, paid and pending amount, customer, phone and notes. The pencil beside the payment type corrects it (US-BILL-053).
- Success (change): Given something can still be returned, then "Change this bill" has Sales Return and Replace Products (US-BILL-036).
- Success (after a return): Given goods came back, then the large amount is "Final payable", with the bill total, the return deduction and the refund below it. A returned product has the returned quantity, and is crossed out when all of it came back. A switch decides whether returns are printed (US-BILL-045).
- Validation: Given nothing is left to return, then "Change this bill" is not shown. For a returned bill "Bill Returned" with the date is shown instead.
- Errors: None in code.
- Empty states: Given no customer name, then "Walk-in" is shown. Given no phone or notes, then they are left out. Given nothing was received, then there is no payment type.
- Permissions: Same as the page from which the bill is opened.

Business rules:
- Status is "Pending" when nothing was paid, "Partial payment" when something is still pending, otherwise "Paid". A fully returned bill with nothing pending has no "Paid". "Partial return" or "Fully returned" is added when goods came back.
- Final payable = final amount - returned value, at least 0.
- The paid amount is what the customer paid, before money was handed back. The refund has its own line.
- With tax inside the prices, the tax line says "Prices include GST".
- The bill total below the items is shown only when there is another line than the subtotal.
- The window shows what is saved. Only the payment type can be changed in it. Phones have their own details, also with the payment type.

Source: `lib/features/billing/presentation/widgets/bill_details_desktop.dart` (`BillDetailsDesktop`, `_BillDetailsDesktopState._header`, `_chips`, `_items`, `_totalLines`, `_side`, `_payment`), `lib/features/billing/presentation/pages/bills_list_page.dart` (`showBillDetailsView`, `_BillDetailsDialogState._buildDesktopDetails`, `_loadCashRefund`)

Inventory IDs: INV-BILL-157, INV-BILL-158, INV-BILL-159, INV-BILL-160

### US-BILL-052: Use the bill details with the keyboard
Status: Implemented

As a shop owner or employee, I want to press a key instead of a button in the bill details on a computer, so that I work faster.

Acceptance criteria:
- Success: Given the bill details on web, macOS or Windows (US-BILL-051), when I press Q, P, R or E, then Scan QR, Preview bill, Sales Return or Replace Products opens.
- Validation: Given the bill has no "Change this bill", when I press R or E, then nothing happens. The same is so with Ctrl, Alt or Cmd held.
- Errors: None in code.
- Empty states: None in code.
- Permissions: Same as US-BILL-051.

Business rules:
- The letters of a barcode reader come quicker than 0.12 seconds after each other. They press nothing.
- The letter is shown on its button. At the top it is shown only in windows at least 1100 wide.

Source: `lib/features/billing/presentation/widgets/bill_details_desktop.dart` (`_BillDetailsDesktopState._onKey`, `_keyHint`)

Inventory IDs: INV-BILL-161

### US-BILL-053: Correct the payment type of a bill
Status: Implemented

As a shop owner or employee, I want to correct how the money of a saved bill was received, so that a UPI payment saved as Cash does not stay wrong.

Acceptance criteria:
- Success (open): Given the details of a bill with received money, then there is a row "Payment type" with a pencil. On phones I can press the whole row, on web and desktop the pencil ("Change payment type").
- Success (choose): Given I pressed it, then a sheet shows the bill number, the paid amount and the choices Cash, UPI, Card, Online transfer and Cheque. The present type is ticked. "Other" is a choice only when it is the present type.
- Success (save): Given I chose another type, when I press "Save Changes", then "Payment type changed" is shown, the sheet closes and the details show the new type.
- Success (ledger): Given the bill has a customer, when the type is saved, then the payment of this bill in the customer's ledger has the new type too.
- Success (amounts): Given the type was changed, then paid, pending and status of the bill, the amounts in the ledger and the balance of the customer are as before.
- Validation: Given I did not choose another type, then "Save Changes" cannot be pressed.
- Errors: Given it cannot be saved, then "Payment type could not be changed. Please try again." is shown, the sheet stays open and the bill keeps its old type.
- Empty states: Given nothing was received, then the row is not shown.
- Permissions: Same as the page from which the bill is opened. There is no permission of its own.

Business rules:
- Received means a paid amount above 0.009. After a return it is the paid amount that is left on the bill.
- A bill has one type. With one payment in the ledger, that payment always gets the new type. With several payments, only those that have the old type of the bill change; the others keep theirs.
- The credit of returned goods (US-BILL-036) is never changed.
- A bill without a customer can be changed too.
- It works without internet. How the change reaches other devices is in US-SYNC-013.
- The Bluetooth print has the new type in its "Payment" line.

Source: `lib/features/billing/presentation/widgets/bill_payment_type_sheet.dart` (`showBillPaymentTypeSheet`, `_BillPaymentTypeSheetState._save`), `lib/features/billing/domain/utils/bill_payment_type.dart` (`BillPaymentType`), `lib/features/billing/offline/controllers/bill_offline_controller.dart` (`BillOfflineController.changePaymentMode`), `lib/features/customer/offline/controllers/customer_transaction_offline_controller.dart` (`CustomerTransactionOfflineController.relabelPaymentsOfBill`), `lib/features/billing/presentation/pages/bills_list_page.dart` (`_BillDetailsDialogState._changePaymentType`), `lib/features/billing/presentation/widgets/bill_details_desktop.dart` (`_BillDetailsDesktopState._payment`)

Inventory IDs: INV-BILL-162, INV-BILL-163, INV-BILL-164, INV-BILL-165

### US-BILL-054: Filter the invoices by payment type
Status: Implemented

As a shop owner or employee with access to Invoices, I want to see only the bills paid in one way, so that I can compare them with my cash or my bank account.

Acceptance criteria:
- Success: Given the Invoices page, when I open the payment filter, then I can choose All payments, Cash, UPI, Card, Online transfer, Cheque, Other or Not paid. Only matching bills are shown, and the figures above the list follow.
- Success (phone): Given the cards, then the filter is the chip "Payment type" in the row of filters. It shows the chosen type and a cross that removes it.
- Success (computer): Given the table, then the filter is a button with a list, in the row of filters below the search. It starts at "All payments".
- Success (together): Given a period, "Returns" or a search is set too, then only bills that match all of them are shown.
- Success (report): Given a type is chosen, when I make the Bill Report, then it has only these bills, and its filter text names the payment type.
- Success (clear): Given the cards, when I press "Clear filters", then the payment filter is at "All payments" again.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given no bill matches, then "No bills found" is shown. On the cards "Clear filters" is below it.
- Permissions: Same as the Invoices page.

Business rules:
- A bill has a type only when more than 0.009 was received. A partly paid bill is found under its type, not under Not paid.
- Not paid = nothing received and more than 0.009 pending. A fully returned bill that owes nothing is in neither group.
- A bill paid in several ways is found only under the one type saved on it, and with its whole amount.
- The choice is not saved. The page opens with "All payments".

Source: `lib/features/billing/domain/utils/bill_payment_type.dart` (`BillPaymentFilter.matches`, `label`), `lib/features/billing/presentation/pages/bills_list_page.dart` (`_BillsListPageState._buildPaymentChip`, `_buildTableFilters`, `_setPaymentFilter`, `_filterBills`)

Inventory IDs: INV-BILL-166, INV-BILL-167

### US-BILL-055: See the payment type in the list of invoices
Status: Implemented

As a shop owner or employee with access to Invoices, I want to see in the list how each bill was paid, so that I do not have to open it.

Acceptance criteria:
- Success (phone): Given the cards, then the payment type is below the amount of each bill.
- Success (computer): Given the table, then there is a column "Payment type". I can sort by it and hide it with "Columns".
- Success (narrow table): Given the table has no room for the column, then the type is below the amount instead. With "Compact" it is in the tooltip of the amount.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given nothing was received and money is pending, then "Not paid" is shown in orange. Given nothing was received and nothing is pending, then no type is shown.
- Permissions: Same as the Invoices page.

Business rules:
- For a partly paid bill it is the type of the money received.

Source: `lib/features/billing/presentation/pages/bills_list_page.dart` (`_BillsListPageState._paymentTypeOf`, `_buildBillsTable`, `_buildBillCard`), `lib/common_widgets/app_data_table.dart` (`AppTableColumn.dropsWhenNarrow`, `AppTableLook.narrow`)

Inventory IDs: INV-BILL-168, INV-BILL-169
