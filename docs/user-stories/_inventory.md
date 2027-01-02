# Inventory

## Progress

| Module | Story file | Status | What is left | Date |
|---|---|---|---|---|
| AUTH | `authentication.md` | Partial | Everything except sign-in with email or contact number, sign-up, the server checks at app start, resetting a forgotten password, and turning two-step verification on and off | 2026-12-30 |
| SUB | `subscription.md` | Partial | Everything except the check during sign-in and at app start | 2026-12-26 |
| DASH | `dashboard.md` | Partial | Everything except the Upcoming orders row, how returned goods change sales, returns and profit, which payments count as collected, the menu bar and page heading on web and desktop, the name at the top of the side menu, and when the figures are calculated again | 2027-01-01 |
| BILL | `billing.md` | Partial | Everything except payment while printing a new bill, the payment QR, the Bill Report PDF, selling in any unit, quantity steps, the MRP check, adding employee token points, the order and search of products in Add Items, typing a partial payment on the billing page, the payment QR display (Remote QR), how returned and deleted bills change the ledger, choosing the quantity to return, replacing products of a bill, the wide billing page and invoice figures on web and desktop, selling in a second unit, printing without returns, when the bill list changes by itself, where the customer list comes from, the invoice table on web and desktop, opening a bill by its barcode, the bill details on web and desktop, and the payment type of a bill with its filter | 2027-01-02 |
| CUST | `customer.md` | Partial | Everything except how orders and returned advances are named, recalculating the balance after a download or on opening, which payments count as received, opening the pending report, looking for missing ledger entries, the WhatsApp reminders, the customer table with its filters on web and desktop, and the payment type of a customer payment | 2027-01-02 |
| SUPP | `supplier.md` | Partial | Everything except adding a purchase to the ledger, the order of the ledger, the agency name and supplier person, searching the list, and the supplier table on web and desktop | 2027-01-02 |
| COMP | `company.md` | Partial | Everything except the company table on web and desktop | 2027-01-02 |
| PROD | `product.md` | Partial | Everything except setting nested units on a product, the unit price on a barcode label, managing custom fields, and the product table on web and desktop | 2027-01-02 |
| PURC | `purchase.md` | Partial | Everything except the purchase report download, nested units, what a pack purchase changes on the product, buying in one unit and selling in another, the exact price of an edited purchase, the drug schedule in Add Purchase, adding a supplier while buying, a new custom field in the open form, the purchase table on web and desktop, and the filters | 2027-01-02 |
| PRET | `purchase-return.md` | Partial | Everything except starting a return, and the return history as a table on web and desktop | 2027-01-02 |
| STOCK | `availability.md` | Partial | Everything except the figures, layout and batch column of the stock report, and the stock table on web and desktop | 2027-01-02 |
| EVNT | `event-order.md` | Partial | The GST choice for a whole order, creating a product from the order page, the payment QR sheet, sharing and printing, deleting an order, sync | 2027-01-02 |
| QUOT | `quotation.md` | Partial | Everything except choosing the unit of a product with nested units, the kind of content of a quotation, and the quotation table on web and desktop | 2027-01-02 |
| EXPN | `expense.md` | Partial | Everything except the expense table with its filters on web and desktop | 2027-01-02 |
| EMPL | `employee.md` | Not started | Everything |  |
| GST | `gst.md` | Partial | Content of the Tally and GSTR-1 JSON files (`gst_export_service.dart`), the other checks before filing, the content of the HSN tab, `lib/core/gst` | 2026-12-29 |
| REPT | `reports.md` | Partial | Everything except the content of the Orders report, the common page layout of the report PDFs, the total of the Customers report, the report preview on web and desktop, and the batch number | 2027-01-01 |
| SHOP | `shop.md` | Partial | Everything except the drug licence number | 2026-12-24 |
| SYNC | `sync.md` | Partial | Everything except when changes are sent and downloaded while the app is open, when a download is skipped, finding missing records, avoiding repeated downloads at sign-in, working during a download, and a corrected payment type | 2027-01-02 |
| PRNT | `printing.md` | Partial | Everything except connecting a Bluetooth printer again after Billing or Invoices, the movement of the paper and the printer sign, the Paid and Balance Due lines, the content of the POS receipt, the payment QR, drug licence number and barcode on bills, the pages, language, shop details and speed of bill PDFs, the content of the normal A4 bill with its GST, and the preview on web and desktop | 2027-01-02 |
| CORE | `core.md` | Partial | Everything except the Theme drawer, the phone notifications, capital letters while typing, the side drawers on web and desktop, the popup calendar for a date range, the movement of pages, drawers and popups, sections that wait while hidden, removing old copies of lists, and the table of the lists on web and desktop | 2027-01-02 |
| ADMN | `admin-and-website.md` | Not started | Everything |  |
| TOUR | `app-tour.md` | Partial | Hindi and Marathi texts, the full list of explanations (`tour_book.dart`), and whether each step says exactly what its page does (`tour_catalog.dart`) | 2027-01-02 |

## AUTH

| ID | Type | Name | File | Story |
|---|---|---|---|---|
| INV-AUTH-001 | Screen | Login page | `lib/features/authentication/presentation/pages/login.dart` | US-AUTH-001 |
| INV-AUTH-002 | Form field | Email or contact number | `lib/features/authentication/presentation/pages/login.dart` | US-AUTH-001 |
| INV-AUTH-003 | Form field | Password | `lib/features/authentication/presentation/pages/login.dart` | US-AUTH-001 |
| INV-AUTH-004 | Button | Sign In | `lib/features/authentication/presentation/pages/login.dart` | US-AUTH-001 |
| INV-AUTH-005 | Loading state | Sign In button spinner | `lib/features/authentication/presentation/pages/login.dart` | US-AUTH-001 |
| INV-AUTH-006 | Validation | Email and password required | `lib/features/authentication/presentation/pages/login.dart` | US-AUTH-001 |
| INV-AUTH-007 | Validation | Email must be verified | `lib/features/authentication/presentation/pages/login.dart` | US-AUTH-001 |
| INV-AUTH-008 | Permission | Deactivated employee is refused | `lib/features/authentication/presentation/pages/login.dart` | US-AUTH-001 |
| INV-AUTH-009 | Session rule | 2-hour session timer | `lib/core/services/session_manager.dart` | US-AUTH-001 |
| INV-AUTH-010 | Business rule | Two devices per account | `lib/core/services/active_session_policy.dart` | US-AUTH-002 |
| INV-AUTH-011 | Service method | ActiveSessionService.gateLogin | `lib/core/services/active_session_service.dart` | US-AUTH-002 |
| INV-AUTH-012 | Dialog | Device limit sheet | `lib/core/ui/active_session_prompts.dart` | US-AUTH-002 |
| INV-AUTH-013 | Database table | Firestore users/{uid}/session/active | `lib/core/services/active_session_service.dart` | US-AUTH-002 |
| INV-AUTH-014 | Permission | Own device list only | `firestore.rules` | US-AUTH-002 |
| INV-AUTH-015 | Business rule | Login code required when two-step is on | `lib/features/authentication/presentation/pages/login.dart` | US-AUTH-003 |
| INV-AUTH-016 | API endpoint | sendLoginOtp | `functions/index.js` | US-AUTH-003 |
| INV-AUTH-017 | Service method | ProductSettingsService.reload | `lib/core/services/product_settings_service.dart` | US-AUTH-004 |
| INV-AUTH-018 | Service method | UnitCatalogService.reload | `lib/core/services/unit_catalog_service.dart` | US-AUTH-004 |
| INV-AUTH-019 | Service method | GstSettingsService.reload | `lib/core/services/gst_settings_service.dart` | US-AUTH-004 |
| INV-AUTH-020 | Background job | Report column settings load after sign-in | `lib/features/authentication/presentation/pages/login.dart` | US-AUTH-004 |
| INV-AUTH-021 | Screen | Start page (splash) and its order of checks | `lib/core/ui/splash_page.dart` | US-AUTH-005 |
| INV-AUTH-022 | Business rule | Shared wait of 2 seconds, then confirmed answers from before | `lib/core/services/startup_answer.dart` | US-AUTH-005 |
| INV-AUTH-023 | Business rule | Login page after 18 seconds on the start page | `lib/core/ui/splash_page.dart` | US-AUTH-005 |
| INV-AUTH-024 | Session rule | Late refusal logs out or runs the start page again | `lib/core/ui/splash_page.dart` | US-AUTH-006 |
| INV-AUTH-025 | Offline behaviour | Last confirmed role and modules per user | `lib/core/access/access_control_service.dart` | US-AUTH-007 |
| INV-AUTH-026 | Session rule | Stored role removed at logout or deactivation | `lib/core/access/access_control_service.dart` | US-AUTH-007 |
| INV-AUTH-027 | Button | Forgot password? on the login page | `lib/features/authentication/presentation/pages/login.dart` | US-AUTH-008 |
| INV-AUTH-028 | Screen | Forgot password, with the steps email, code and link | `lib/features/authentication/presentation/pages/forgot_password_page.dart` | US-AUTH-008 |
| INV-AUTH-029 | Validation | Email, 6-digit code, new password and confirmation | `lib/features/authentication/presentation/pages/forgot_password_page.dart` | US-AUTH-008 |
| INV-AUTH-030 | Button | Send again after 60 seconds | `lib/features/authentication/presentation/pages/forgot_password_page.dart` | US-AUTH-008 |
| INV-AUTH-031 | API endpoint | requestPasswordReset | `functions/password_reset.js` | US-AUTH-008 |
| INV-AUTH-032 | API endpoint | confirmPasswordReset | `functions/password_reset.js` | US-AUTH-008 |
| INV-AUTH-033 | Database table | Firestore password_reset_otps, for the server only | `functions/password_reset.js` | US-AUTH-008 |
| INV-AUTH-034 | Business rule | Code valid 10 minutes, 5 tries, 45 seconds apart, 5 an hour | `functions/password_reset.js` | US-AUTH-008 |
| INV-AUTH-035 | Session rule | Sign-ins on all devices end after a reset | `functions/password_reset.js` | US-AUTH-008 |
| INV-AUTH-036 | Integration | Email with the reset code | `functions/index.js` | US-AUTH-008 |
| INV-AUTH-037 | Service method | PasswordResetService.updateRemembered | `lib/core/services/password_reset_service.dart` | US-AUTH-008 |
| INV-AUTH-038 | Integration | Reset link from Firebase when no code can be sent | `lib/core/services/password_reset_service.dart` | US-AUTH-009 |
| INV-AUTH-039 | Button | Code not received? Email me a reset link | `lib/features/authentication/presentation/pages/forgot_password_page.dart` | US-AUTH-009 |
| INV-AUTH-040 | API endpoint | resolvePhoneLogin | `functions/phone_login.js` | US-AUTH-010 |
| INV-AUTH-041 | Validation | Which texts count as a contact number | `lib/core/services/phone_login_service.dart` | US-AUTH-010 |
| INV-AUTH-042 | Business rule | 10 tries per number and 60 per internet address in 15 minutes | `functions/phone_login.js` | US-AUTH-010 |
| INV-AUTH-043 | Database table | Firestore phone_login_limits, for the server only | `functions/phone_login.js` | US-AUTH-010 |
| INV-AUTH-044 | Screen | Sign up, with the steps About you and Sign-in details | `lib/features/authentication/presentation/pages/signup.dart` | US-AUTH-011 |
| INV-AUTH-045 | Validation | First name, contact number, email, password and confirmation | `lib/features/authentication/presentation/pages/signup.dart` | US-AUTH-011 |
| INV-AUTH-046 | Button | Create Account, once only | `lib/features/authentication/presentation/pages/signup.dart` | US-AUTH-011 |
| INV-AUTH-047 | Database table | Firestore users/{uid}, written at sign-up | `lib/features/authentication/presentation/pages/signup.dart` | US-AUTH-011 |
| INV-AUTH-048 | Calculation | Strength of the password | `lib/features/authentication/presentation/pages/signup.dart` | US-AUTH-011 |
| INV-AUTH-049 | Business rule | Design and texts of the email with the code, 3 languages, logo inside | `functions/email_layout.js` | US-AUTH-008 |
| INV-AUTH-050 | Integration | Text for the Firebase email with the link, pasted by hand | `functions/email_templates/firebase_password_reset.html` | US-AUTH-009 |
| INV-AUTH-051 | Background job | Free device slot taken after the app has opened | `lib/core/services/active_session_service.dart` | US-AUTH-002 |
| INV-AUTH-052 | Loading state | Pages that use GST, unit and product settings wait for them after sign-in | `lib/core/ui/owner_settings_gate.dart` | US-AUTH-004 |
| INV-AUTH-053 | Loading state | Shape of the first screen while signing in | `lib/features/authentication/presentation/widgets/landing_preview.dart` | US-AUTH-001 |
| INV-AUTH-054 | Service method | Connections opened while the login page is shown | `lib/features/authentication/presentation/pages/login.dart` | US-AUTH-001 |
| INV-AUTH-055 | Integration | Email with the reset link from the server, 3 languages, logo inside | `functions/password_reset.js` | US-AUTH-009 |
| INV-AUTH-056 | Menu | 2-step verification in the side menu, only when it is on | `lib/features/dashboard/presentation/pages/flyout_menu.dart` | US-AUTH-012 |
| INV-AUTH-057 | Screen | 2-step verification page with its switch | `lib/features/authentication/presentation/pages/two_step_verification_page.dart` | US-AUTH-012 |
| INV-AUTH-058 | API endpoint | setTwoStepVerification, needs a 6-digit code | `functions/index.js` | US-AUTH-012 |
| INV-AUTH-059 | Feature flag | Two-step verification offered or hidden | `lib/core/services/two_step_verification_service.dart` | US-AUTH-013 |
| INV-AUTH-060 | Validation | Code from the email before turning on | `lib/features/authentication/presentation/pages/two_step_verification_page.dart` | US-AUTH-013 |

## SUB

| ID | Type | Name | File | Story |
|---|---|---|---|---|
| INV-SUB-001 | API endpoint | getSubscriptionAccess | `functions/index.js` | US-SUB-001 |
| INV-SUB-002 | Service method | SubscriptionService.isValidFromPendingAccess | `lib/core/services/subscription_service.dart` | US-SUB-001 |
| INV-SUB-003 | Business rule | When access counts as paid | `functions/index.js` | US-SUB-001 |
| INV-SUB-004 | Offline behaviour | Last known paid period | `lib/core/services/subscription_service.dart` | US-SUB-001 |
| INV-SUB-005 | Service method | SubscriptionService.isSubscriptionValidQuick | `lib/core/services/subscription_service.dart` | US-SUB-002 |
| INV-SUB-006 | Business rule | Denial after opening shows the subscription screen | `lib/core/services/startup_answer.dart` | US-SUB-002 |
| INV-SUB-007 | Business rule | Late denial after sign-in opens the subscription screen | `lib/features/authentication/presentation/pages/login.dart` | US-SUB-001 |

## BILL

| ID | Type | Name | File | Story |
|---|---|---|---|---|
| INV-BILL-001 | Button | Print (phone) and Print Bill (desktop) | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-001 |
| INV-BILL-002 | Dialog | Record payment sheet | `lib/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart` | US-BILL-001 |
| INV-BILL-003 | Form field | Payment type: Full or Partial | `lib/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart` | US-BILL-001 |
| INV-BILL-004 | Form field | Paid via | `lib/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart` | US-BILL-001 |
| INV-BILL-005 | Form field | Amount received | `lib/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart` | US-BILL-001 |
| INV-BILL-006 | Validation | Partial payment needs an amount | `lib/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart` | US-BILL-001 |
| INV-BILL-007 | Validation | Amount received cannot exceed the total | `lib/core/utils/payment_amount_input.dart` | US-BILL-001 |
| INV-BILL-008 | Button | Confirm & print | `lib/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart` | US-BILL-001 |
| INV-BILL-009 | Button | Full cash (no customer) | `lib/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart` | US-BILL-001 |
| INV-BILL-010 | Button | Pay later | `lib/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart` | US-BILL-002 |
| INV-BILL-011 | Business rule | Unpaid or partly paid bills need a customer | `lib/features/billing/domain/utils/bill_post_print_payment.dart` | US-BILL-002 |
| INV-BILL-012 | Service method | Find or create the typed customer | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-002 |
| INV-BILL-013 | Business rule | Order of saving, ledger, payment and print | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-003 |
| INV-BILL-014 | Service method | InventoryIntegrationService.processBill | `lib/core/services/inventory_integration_service.dart` | US-BILL-003 |
| INV-BILL-015 | Service method | applyBillPostPrintPayment | `lib/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart` | US-BILL-003 |
| INV-BILL-016 | Service method | InventoryIntegrationService.rollbackBillAfterFailedLedger | `lib/core/services/inventory_integration_service.dart` | US-BILL-003 |
| INV-BILL-017 | Status change | Paid, Partially paid, Pending | `lib/features/billing/domain/utils/bill_post_print_payment.dart` | US-BILL-003 |
| INV-BILL-018 | Screen | Bill preview after saving | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-003 |
| INV-BILL-019 | Offline and sync behaviour | Bill, customer and ledger sync after saving | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-003 |
| INV-BILL-020 | Dialog | Record payment sheet for a saved bill (cannot be closed) | `lib/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart` | US-BILL-004 |
| INV-BILL-021 | Button | QR on the billing page | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-005 |
| INV-BILL-022 | Button | Scan QR in the Record payment sheet | `lib/features/billing/presentation/widgets/bill_post_print_payment_sheet.dart` | US-BILL-005 |
| INV-BILL-023 | Calculation | QR amount before saving | `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` | US-BILL-005 |
| INV-BILL-024 | Dialog | Payment QR sheet | `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` | US-BILL-005 |
| INV-BILL-025 | Validation | Shop needs a valid UPI ID | `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` | US-BILL-005 |
| INV-BILL-026 | Calculation | QR amount for a saved bill | `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` | US-BILL-006 |
| INV-BILL-027 | Button | Mark ₹... as received (before: Payment Received) | `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` | US-BILL-006 |
| INV-BILL-028 | Export | Bill Report PDF | `lib/features/billing/data/services/bill_report_pdf_generator.dart` | US-BILL-007 |
| INV-BILL-029 | Business rule | Bill Total, Paid and Pending columns | `lib/features/billing/domain/utils/bill_report_table_columns.dart` | US-BILL-007 |
| INV-BILL-030 | Calculation | Paid and Pending totals in the footer | `lib/features/billing/data/services/bill_report_pdf_generator.dart` | US-BILL-007 |
| INV-BILL-031 | Button | Document icon on the bill list | `lib/features/billing/presentation/pages/bills_list_page.dart` | US-BILL-007 |
| INV-BILL-032 | Empty state | No bills for the report | `lib/features/billing/presentation/pages/bills_list_page.dart` | US-BILL-007 |
| INV-BILL-033 | Business rule | Bill without a customer name is paid in full | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-008 |
| INV-BILL-034 | Form field | Paid via on the billing page | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-008 |
| INV-BILL-035 | Business rule | Customer search by phone before a bill without a name is saved | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-008 |
| INV-BILL-036 | Business rule | Which amount the QR of a saved bill opens on | `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` | US-BILL-009 |
| INV-BILL-037 | Button | Received Amount and Pending Amount switch in the QR sheet | `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` | US-BILL-009 |
| INV-BILL-038 | Button | Done for the received amount | `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` | US-BILL-009 |
| INV-BILL-039 | Button | Unit chips in the batch sheet | `lib/features/billing/presentation/widgets/billing_add_items_widgets.dart` | US-BILL-010 |
| INV-BILL-040 | Button | Unit chips on a bill line | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-010 |
| INV-BILL-041 | Button | Unit choice in the quantity window of Add Items | `lib/features/billing/presentation/widgets/billing_add_items_widgets.dart` | US-BILL-010 |
| INV-BILL-042 | Business rule | Unit a product starts with in the batch sheet, by scan or by code | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-010 |
| INV-BILL-043 | Calculation | Price of a middle unit and of the master unit | `lib/core/services/unit_chain.dart` | US-BILL-010 |
| INV-BILL-044 | Business rule | Step of plus, minus and adding again | `lib/features/billing/presentation/widgets/billing_line_item_widgets.dart` | US-BILL-011 |
| INV-BILL-045 | Validation | Price above the MRP when adding from Add Items | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-012 |
| INV-BILL-046 | Validation | Price above the MRP when saving the bill | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-012 |
| INV-BILL-047 | Button | Reset in the price window of a bill line | `lib/features/billing/presentation/widgets/billing_line_item_widgets.dart` | US-BILL-010 |
| INV-BILL-048 | Background job | Employee token points added after the bill, one bill at a time | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-013 |
| INV-BILL-049 | Service method | EmployeeRepository.addSalesPoints | `lib/features/employee/data/repositories/employee_repository.dart` | US-BILL-013 |
| INV-BILL-050 | Button | Share QR in the payment QR sheet | `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` | US-BILL-014 |
| INV-BILL-051 | Button | Copy the UPI ID in the payment QR sheet | `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` | US-BILL-014 |
| INV-BILL-052 | Button | Print Bill in the payment QR sheet | `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` | US-BILL-015 |
| INV-BILL-053 | Sort | Best sellers first in Add Items | `lib/features/billing/domain/utils/billing_product_ranking.dart` | US-BILL-016 |
| INV-BILL-054 | Business rule | "Top" label on the 10 best sellers | `lib/features/billing/presentation/widgets/billing_add_items_widgets.dart` | US-BILL-016 |
| INV-BILL-055 | Calculation | Number of bills per product name, last 90 days and newest 2000 bills | `lib/core/database/local_store.dart` | US-BILL-016 |
| INV-BILL-056 | Service method | BillOfflineController.getBillCountsByProductName | `lib/features/billing/offline/controllers/bill_offline_controller.dart` | US-BILL-016 |
| INV-BILL-057 | Search | Product search in Add Items | `lib/features/billing/presentation/widgets/billing_add_items_widgets.dart` | US-BILL-017 |
| INV-BILL-058 | Sort | Order of the search results in Add Items | `lib/features/billing/domain/utils/billing_product_ranking.dart` | US-BILL-017 |
| INV-BILL-059 | Business rule | Turning glass border around the QR, still with reduced motion | `lib/common_widgets/glass_qr_frame.dart` | US-BILL-005 |
| INV-BILL-060 | Dialog | Confirm "Mark ₹... as received" | `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` | US-BILL-006 |
| INV-BILL-061 | Form field | Received amount below Full and Partial Payment | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-018 |
| INV-BILL-062 | Button | Quick amounts 25%, 50%, 75% and Full | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-018 |
| INV-BILL-063 | Business rule | Scroll to the received amount when Partial is chosen | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-018 |
| INV-BILL-064 | Validation | Notice that a partial payment needs a customer | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-018 |
| INV-BILL-065 | Empty state | Fully paid instead of a QR | `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` | US-BILL-019 |
| INV-BILL-066 | Calculation | Received percentage and pending amount below the QR | `lib/features/billing/presentation/widgets/bill_payment_qr_sheet.dart` | US-BILL-020 |
| INV-BILL-067 | Service method | BillOfflineController.watchBillById | `lib/features/billing/offline/controllers/bill_offline_controller.dart` | US-BILL-020 |
| INV-BILL-068 | Menu | Remote QR in the side menu | `lib/features/dashboard/presentation/pages/flyout_menu.dart` | US-BILL-021 |
| INV-BILL-069 | Screen | Remote QR page with the pairing QR | `lib/features/billing/presentation/pages/customer_display_settings_page.dart` | US-BILL-021 |
| INV-BILL-070 | Setting | Enable Remote QR in Bill Settings | `lib/features/billing/presentation/pages/bill_settings_page.dart` | US-BILL-021 |
| INV-BILL-071 | Dialog | Pair QR agent, with help and Download CB-Agent | `lib/features/billing/presentation/widgets/remote_qr_pairing_sheet.dart` | US-BILL-021 |
| INV-BILL-072 | Business rule | Content of the pairing QR and order of the network addresses | `lib/core/customer_display/customer_display_protocol.dart` | US-BILL-021 |
| INV-BILL-073 | Integration | Payment QR sent to the paired display and cleared | `lib/core/customer_display/customer_display_link.dart` | US-BILL-022 |
| INV-BILL-074 | Integration | Wi-Fi link to the display, checked every 5 seconds | `lib/core/customer_display/customer_display_link.dart` | US-BILL-023 |
| INV-BILL-075 | Integration | Bluetooth link to the display | `lib/core/customer_display/customer_display_link.dart` | US-BILL-023 |
| INV-BILL-076 | Background job | Address announced on the network every 2 seconds | `lib/core/customer_display/customer_display_link.dart` | US-BILL-023 |
| INV-BILL-077 | Permission | Android receives network broadcasts for the display link | `lib/core/customer_display/lan_multicast.dart` | US-BILL-023 |
| INV-BILL-078 | Button | Disconnect QR agent | `lib/features/billing/presentation/widgets/remote_qr_pairing_sheet.dart` | US-BILL-024 |
| INV-BILL-079 | Integration | Internet route to the display, also from a web browser | `lib/core/customer_display/customer_display_cloud.dart` | US-BILL-025 |
| INV-BILL-080 | Database table | Firestore qr_displays/{channel}, the last display message | `lib/core/customer_display/customer_display_cloud.dart` | US-BILL-025 |
| INV-BILL-081 | Permission | Read a display channel by its secret number, write only by its account | `firestore.rules` | US-BILL-025 |
| INV-BILL-082 | Error state | Advice in the connection popup: what to switch on | `../CB-Agent/lib/l10n/display_strings.dart` | US-BILL-023 |
| INV-BILL-083 | Screen | Payment QR on the display, for all screen sizes | `../CB-Agent/lib/ui/display_home.dart` | US-BILL-026 |
| INV-BILL-084 | Business rule | Turning border around the QR on the display | `../CB-Agent/lib/ui/glass_qr_frame.dart` | US-BILL-026 |
| INV-BILL-085 | Gesture | Press and hold the display to open Offers | `../CB-Agent/lib/ui/display_home.dart` | US-BILL-027 |
| INV-BILL-086 | Screen | Offers list | `../CB-Agent/lib/ui/offers_page.dart` | US-BILL-027 |
| INV-BILL-087 | Screen | Add offer, with Photo or Video | `../CB-Agent/lib/ui/offers_page.dart` | US-BILL-027 |
| INV-BILL-088 | Validation | Photo offer needs image, name, price and seconds | `../CB-Agent/lib/ui/offers_page.dart` | US-BILL-027 |
| INV-BILL-089 | Database table | offers on the display device, version 3 | `../CB-Agent/lib/offers/offer_store.dart` | US-BILL-027 |
| INV-BILL-090 | Form field | Video from the gallery | `../CB-Agent/lib/ui/offers_page.dart` | US-BILL-028 |
| INV-BILL-091 | Setting | Play with sound | `../CB-Agent/lib/ui/offers_page.dart` | US-BILL-028 |
| INV-BILL-092 | Validation | Video must be playable, price more than 0 when typed | `../CB-Agent/lib/ui/offers_page.dart` | US-BILL-028 |
| INV-BILL-093 | Business rule | Offers follow each other on the waiting screen | `../CB-Agent/lib/ui/offer_carousel.dart` | US-BILL-029 |
| INV-BILL-094 | Error state | Video that cannot be played is skipped | `../CB-Agent/lib/ui/offer_video.dart` | US-BILL-029 |
| INV-BILL-095 | Button | Delete an offer | `../CB-Agent/lib/ui/offers_page.dart` | US-BILL-030 |
| INV-BILL-096 | Business rule | Texts with the QR on the display: bill number, how to pay, fixed waiting text | `../CB-Agent/lib/ui/display_home.dart` | US-BILL-022 |
| INV-BILL-097 | Dialog | Unpair this display?, opened by a tap on the logo | `../CB-Agent/lib/ui/display_home.dart` | US-BILL-024 |
| INV-BILL-098 | Button | Scan pairing QR again in the connection popup | `../CB-Agent/lib/ui/display_home.dart` | US-BILL-024 |
| INV-BILL-099 | Dialog | Connection information, opened by the i icon while disconnected | `../CB-Agent/lib/ui/display_home.dart` | US-BILL-023 |
| INV-BILL-100 | Screen | Pair display, with steps and camera | `../CB-Agent/lib/ui/display_home.dart` | US-BILL-021 |
| INV-BILL-101 | Setting | Language of the display | `../CB-Agent/lib/ui/display_home.dart` | US-BILL-021 |
| INV-BILL-102 | Form field | Discount % of an offer | `../CB-Agent/lib/ui/offers_page.dart` | US-BILL-031 |
| INV-BILL-103 | Calculation | Offer price after the discount | `../CB-Agent/lib/offers/offer_product.dart` | US-BILL-031 |
| INV-BILL-104 | Business rule | Discount and old price on the waiting screen | `../CB-Agent/lib/ui/offer_price.dart` | US-BILL-031 |
| INV-BILL-105 | Screen | Edit offer | `../CB-Agent/lib/ui/offers_page.dart` | US-BILL-032 |
| INV-BILL-106 | Dialog | Delete this offer? | `../CB-Agent/lib/ui/offers_page.dart` | US-BILL-030 |
| INV-BILL-107 | Calculation | Label "You saved" on the waiting screen | `../CB-Agent/lib/ui/offer_carousel.dart` | US-BILL-031 |
| INV-BILL-108 | Setting | Language choice in the popup behind the logo | `../CB-Agent/lib/ui/display_home.dart` | US-BILL-033 |
| INV-BILL-109 | Calculation | Split of a return into cleared pending and money paid back | `lib/features/billing/domain/utils/return_settlement.dart` | US-BILL-034 |
| INV-BILL-110 | Business rule | Bill matched with the ledger before a return | `lib/features/billing/presentation/pages/return_bill_page.dart` | US-BILL-034 |
| INV-BILL-111 | Sync behaviour | Downloaded returned bill is not due again | `lib/features/billing/offline/entities/bill_entity.dart` | US-BILL-034 |
| INV-BILL-112 | Business rule | Deleting a bill removes only its own ledger entries | `lib/features/billing/offline/controllers/bill_offline_controller.dart` | US-BILL-035 |
| INV-BILL-113 | Calculation | Value of returned products and service charges | `lib/features/billing/domain/sale_return_math.dart` | US-BILL-034 |
| INV-BILL-114 | Button | Replace Products in the bill details | `lib/features/billing/presentation/pages/bills_list_page.dart` | US-BILL-036 |
| INV-BILL-115 | Screen | Return page for replacing, with Choose New Products | `lib/features/billing/presentation/pages/return_bill_page.dart` | US-BILL-036 |
| INV-BILL-116 | Screen | Billing page for the new products, with summary card | `lib/features/billing/presentation/widgets/bill_replacement_summary.dart` | US-BILL-036 |
| INV-BILL-117 | Calculation | Credit, amount to receive and amount to pay back | `lib/features/billing/domain/utils/bill_replacement.dart` | US-BILL-036 |
| INV-BILL-118 | Validation | Old bill checked again before saving | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-036 |
| INV-BILL-119 | Dialog | Question before paying back or settling nothing | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-036 |
| INV-BILL-120 | Error state | Return saved but new bill not saved | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-037 |
| INV-BILL-121 | Validation | Returned quantity counted and limited in the sold unit | `lib/features/billing/domain/utils/return_line_quantity.dart` | US-BILL-038 |
| INV-BILL-122 | Form field | Choice of pack or loose pieces for a returned line | `lib/features/billing/presentation/pages/return_bill_page.dart` | US-BILL-038 |
| INV-BILL-123 | Business rule | Own key for each line of a bill | `lib/features/billing/offline/entities/bill_entity.dart` | US-BILL-038 |
| INV-BILL-124 | Screen | Wide billing page (web and desktop) | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-039 |
| INV-BILL-125 | Calculation | Items as pieces in the Bill summary | `lib/features/billing/presentation/widgets/bill_items_desktop_table.dart` | US-BILL-039 |
| INV-BILL-126 | Empty state | Scan the first item | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-039 |
| INV-BILL-127 | Search | One box for barcode, code and name | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-040 |
| INV-BILL-128 | Focus rule | Cursor in the box when Billing opens | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-040 |
| INV-BILL-129 | Business rule | Add Items opened with the typed text | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-040 |
| INV-BILL-130 | Form field | Quantity and price in the table | `lib/features/billing/presentation/widgets/bill_items_desktop_table.dart` | US-BILL-041 |
| INV-BILL-131 | Business rule | Batch, expiry and inner unit stay on an edited line | `lib/features/billing/presentation/widgets/bill_items_desktop_table.dart` | US-BILL-041 |
| INV-BILL-132 | Business rule | Colour for an expiry date within 90 days | `lib/features/billing/presentation/widgets/bill_items_desktop_table.dart` | US-BILL-041 |
| INV-BILL-133 | Button | Remove all items | `lib/features/billing/presentation/widgets/bill_items_desktop_table.dart` | US-BILL-041 |
| INV-BILL-134 | Calculation | Cash received and change to return | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-042 |
| INV-BILL-135 | Screen | Bar with the figures of the invoices | `lib/features/billing/presentation/pages/bills_list_page.dart` | US-BILL-043 |
| INV-BILL-136 | Button | Choice of the second unit when adding a product | `lib/features/billing/presentation/widgets/billing_add_items_widgets.dart` | US-BILL-044 |
| INV-BILL-137 | Button | Second unit on the bill line | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-044 |
| INV-BILL-138 | Calculation | Quantity and price in the second unit | `lib/features/billing/domain/entities/bill_item.dart` | US-BILL-044 |
| INV-BILL-139 | Business rule | Second unit in print, PDF and Bill Report | `lib/core/printing/models/print_bill_data.dart` | US-BILL-044 |
| INV-BILL-140 | Setting | Print with or without returned items | `lib/features/billing/presentation/pages/bills_list_page.dart` | US-BILL-045 |
| INV-BILL-141 | Sync behaviour | The bill list follows every change of the bills | `lib/features/billing/presentation/pages/bills_list_page.dart` | US-BILL-046 |
| INV-BILL-142 | Gesture | Pull the bill list down | `lib/features/billing/presentation/pages/bills_list_page.dart` | US-BILL-046 |
| INV-BILL-143 | Empty state | No bills found | `lib/features/billing/presentation/pages/bills_list_page.dart` | US-BILL-046 |
| INV-BILL-144 | Business rule | Customer list from the device, from the server only when the device has none | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-047 |
| INV-BILL-145 | Business rule | Batch always shown in the Bill Report | `lib/features/billing/domain/utils/bill_report_table_columns.dart` | US-BILL-007 |
| INV-BILL-146 | Screen | Invoice table in wide windows on web and desktop | `lib/features/billing/presentation/pages/bills_list_page.dart` | US-BILL-048 |
| INV-BILL-147 | Calculation | Totals of Amount, Returned and Net Sales | `lib/features/billing/presentation/pages/bills_list_page.dart` | US-BILL-048 |
| INV-BILL-148 | Filter | Period, Returns and search in the bar of the table | `lib/features/billing/presentation/pages/bills_list_page.dart` | US-BILL-048 |
| INV-BILL-149 | Button | Print and payment QR on a row | `lib/features/billing/presentation/pages/bills_list_page.dart` | US-BILL-048 |
| INV-BILL-150 | Sort | Date and Amount also set the order of the Bill Report | `lib/features/billing/presentation/pages/bills_list_page.dart` | US-BILL-048 |
| INV-BILL-151 | Button | Scan bill in Invoices | `lib/features/billing/presentation/pages/bills_list_page.dart` | US-BILL-049 |
| INV-BILL-152 | Dialog | Window for the bill code, with camera on phones | `lib/features/billing/presentation/widgets/bill_scan_sheet.dart` | US-BILL-049 |
| INV-BILL-153 | Search | Bill code in the search field of Invoices and on the return page | `lib/features/billing/offline/controllers/bill_offline_controller.dart` | US-BILL-049 |
| INV-BILL-154 | Dialog | Choice between bills with the same code | `lib/features/billing/presentation/widgets/bill_scan_sheet.dart` | US-BILL-049 |
| INV-BILL-155 | Error state | No bill found with this code, and a sync | `lib/features/billing/presentation/widgets/bill_scan_sheet.dart` | US-BILL-049 |
| INV-BILL-156 | Business rule | Bill code in the product code field of Billing | `lib/features/billing/presentation/pages/billing_page.dart` | US-BILL-050 |
| INV-BILL-157 | Dialog | Bill details on web and desktop | `lib/features/billing/presentation/widgets/bill_details_desktop.dart` | US-BILL-051 |
| INV-BILL-158 | Business rule | Status of payment and return on the bill details | `lib/features/billing/presentation/widgets/bill_details_desktop.dart` | US-BILL-051 |
| INV-BILL-159 | Calculation | From the subtotal to the bill total, and final payable after a return | `lib/features/billing/presentation/widgets/bill_details_desktop.dart` | US-BILL-051 |
| INV-BILL-160 | Button | Sales Return and Replace Products below Change this bill | `lib/features/billing/presentation/widgets/bill_details_desktop.dart` | US-BILL-051 |
| INV-BILL-161 | Gesture | Keys Q, P, R and E on the bill details | `lib/features/billing/presentation/widgets/bill_details_desktop.dart` | US-BILL-052 |
| INV-BILL-162 | Button | Payment type with a pencil on the bill details | `lib/features/billing/presentation/pages/bills_list_page.dart` | US-BILL-053 |
| INV-BILL-163 | Dialog | Sheet to choose the payment type | `lib/features/billing/presentation/widgets/bill_payment_type_sheet.dart` | US-BILL-053 |
| INV-BILL-164 | Business rule | Only the type of the bill and its ledger payments changes, no amount | `lib/features/billing/offline/controllers/bill_offline_controller.dart` | US-BILL-053 |
| INV-BILL-165 | Error state | Payment type could not be changed, the old one stays | `lib/features/billing/presentation/widgets/bill_payment_type_sheet.dart` | US-BILL-053 |
| INV-BILL-166 | Filter | Payment type of the invoices | `lib/features/billing/presentation/pages/bills_list_page.dart` | US-BILL-054 |
| INV-BILL-167 | Business rule | Which bills have a type and which are not paid | `lib/features/billing/domain/utils/bill_payment_type.dart` | US-BILL-054 |
| INV-BILL-168 | Sort | Column Payment type in the invoice table | `lib/features/billing/presentation/pages/bills_list_page.dart` | US-BILL-055 |
| INV-BILL-169 | Business rule | Payment type below the amount on cards and in a narrow table | `lib/features/billing/presentation/pages/bills_list_page.dart` | US-BILL-055 |

## PRNT

| ID | Type | Name | File | Story |
|---|---|---|---|---|
| INV-PRNT-001 | Business rule | When Balance Due is printed | `lib/core/printing/models/print_bill_data.dart` | US-PRNT-001 |
| INV-PRNT-002 | Business rule | Bill without saved paid and pending amounts | `lib/core/printing/models/print_bill_data.dart` | US-PRNT-001 |
| INV-PRNT-003 | Export | Paid and Balance Due in the POS and Normal bill PDF | `lib/core/printing/services/pdf_bill_service.dart` | US-PRNT-001 |
| INV-PRNT-004 | Integration | Paid and Balance Due on a thermal printer | `lib/core/printing/formatters/esc_pos_bill_formatter.dart` | US-PRNT-001 |
| INV-PRNT-005 | Export | Paid and Balance Due on the POS receipt of an order | `lib/features/event_order/data/services/event_order_pdf_service.dart` | US-PRNT-001 |
| INV-PRNT-006 | Export | POS receipt PDF: parts and order | `lib/core/printing/services/pdf_bill_service.dart` | US-PRNT-002 |
| INV-PRNT-007 | Business rule | Title of the receipt | `lib/core/printing/models/print_bill_data.dart` | US-PRNT-002 |
| INV-PRNT-008 | Business rule | Small line below an item | `lib/core/printing/receipt_item_details.dart` | US-PRNT-002 |
| INV-PRNT-009 | Calculation | Taxable amount and tax lines | `lib/core/printing/models/print_bill_data.dart` | US-PRNT-002 |
| INV-PRNT-010 | Integration | Payment QR and bank account on the receipt | `lib/core/printing/services/pdf_bill_service.dart` | US-PRNT-002 |
| INV-PRNT-011 | Business rule | Receipt labels in the app language | `lib/core/printing/print_bill_labels.dart` | US-PRNT-003 |
| INV-PRNT-012 | Business rule | Long Marathi and Hindi text continues on the next line | `lib/core/printing/indic_pdf_text.dart` | US-PRNT-003 |
| INV-PRNT-013 | Integration | Bluetooth receipt | `lib/core/printing/formatters/esc_pos_bill_formatter.dart` | US-PRNT-004 |
| INV-PRNT-014 | Button | Print in Return Bill | `lib/features/billing/presentation/pages/return_bill_page.dart` | US-PRNT-004 |
| INV-PRNT-015 | Calculation | Subtotal and tax of an order on the POS receipt | `lib/features/event_order/data/services/event_order_pdf_service.dart` | US-PRNT-002 |
| INV-PRNT-016 | Business rule | Long A4 bill and A4 order invoice continue on more pages | `lib/core/printing/a4_invoice_pages.dart` | US-PRNT-005 |
| INV-PRNT-017 | Business rule | Long POS receipt on A4 paper continues on more pages | `lib/core/printing/services/pdf_bill_service.dart` | US-PRNT-005 |
| INV-PRNT-018 | Service method | ShopRepository.getShopDetailsForPrint | `lib/features/shop/data/repositories/shop_repository.dart` | US-PRNT-006 |
| INV-PRNT-019 | Business rule | Logo, signature and QR picture made ready for printing | `lib/core/printing/shop_print_images.dart` | US-PRNT-006 |
| INV-PRNT-020 | Service method | PdfBillService.writePdfFile, only when a bill is shared | `lib/core/printing/services/pdf_bill_service.dart` | US-PRNT-007 |
| INV-PRNT-021 | Business rule | Longest wait for the column settings before printing | `lib/core/printing/services/print_bill_custom_fields_enricher.dart` | US-PRNT-007 |
| INV-PRNT-022 | Business rule | Sharpness of the PDF preview on the screen | `lib/common_widgets/file_preview_page.dart` | US-PRNT-007 |
| INV-PRNT-023 | Service method | ShopRepository.getShopDetailsForPreview | `lib/features/shop/data/repositories/shop_repository.dart` | US-PRNT-006 |
| INV-PRNT-024 | Business rule | Bill drawn again when shop details changed; print and share wait for the check | `lib/core/printing/bill_pdf_source.dart` | US-PRNT-006 |
| INV-PRNT-025 | Loading state | Preview page opens before the bill is made | `lib/common_widgets/file_preview_page.dart` | US-PRNT-007 |
| INV-PRNT-026 | Error state | Unable to load preview, with Retry | `lib/common_widgets/file_preview_page.dart` | US-PRNT-007 |
| INV-PRNT-027 | Business rule | Column settings, fonts, logo, pictures and Marathi or Hindi shop texts made ready when a billing screen opens | `lib/core/printing/bill_pdf_source.dart` | US-PRNT-007 |
| INV-PRNT-028 | Business rule | When a printed bill has a payment QR, and whether it has an amount | `lib/core/printing/upi_payment_uri.dart` | US-PRNT-008 |
| INV-PRNT-029 | Business rule | Drug licence number printed only for a medical shop | `lib/features/shop/domain/entities/shop.dart` | US-PRNT-009 |
| INV-PRNT-030 | Business rule | Drug licence number in the header of the normal A4 bill | `lib/core/printing/services/pdf_bill_service.dart` | US-PRNT-009 |
| INV-PRNT-031 | Loading state | Progress circle only after 600 milliseconds | `lib/common_widgets/file_preview_page.dart` | US-PRNT-007 |
| INV-PRNT-032 | Background job | Shop details loaded after sign-in, before the first download | `lib/core/services/sync_bootstrap.dart` | US-PRNT-006 |
| INV-PRNT-033 | Loading state | Preview waits at most 700 milliseconds for the shop details | `lib/features/shop/data/repositories/shop_repository.dart` | US-PRNT-006 |
| INV-PRNT-034 | Integration | Shared Bluetooth connection ends when Billing or Invoices is closed, and can be made again | `lib/core/printing/services/pos_printer_service.dart` | US-PRNT-010 |
| INV-PRNT-035 | Loading state | Document comes out like paper in the preview | `lib/common_widgets/file_preview_page.dart` | US-PRNT-011 |
| INV-PRNT-036 | Loading state | Printer sign on the Print buttons | `lib/core/ui/app_motion.dart` | US-PRNT-011 |
| INV-PRNT-037 | Business rule | Code of a bill from the second it was created | `lib/features/billing/domain/utils/bill_barcode.dart` | US-PRNT-012 |
| INV-PRNT-038 | Export | Barcode at the end of POS, A4 and Bluetooth bills | `lib/core/printing/services/pdf_bill_service.dart` | US-PRNT-012 |
| INV-PRNT-039 | Export | Normal A4 bill PDF: parts and order | `lib/core/printing/services/pdf_bill_service.dart` | US-PRNT-013 |
| INV-PRNT-040 | Business rule | Customer name, phone and GSTIN on the normal A4 bill by the setting | `lib/core/printing/services/pdf_bill_service.dart` | US-PRNT-013 |
| INV-PRNT-041 | Calculation | Totals of the normal A4 bill in the order of the receipt | `lib/core/printing/services/pdf_bill_service.dart` | US-PRNT-013 |
| INV-PRNT-042 | Calculation | GST of a bill for each rate | `lib/core/printing/gst_rate_summary.dart` | US-PRNT-014 |
| INV-PRNT-043 | Calculation | Tax charged on one item, after discount and out of an inclusive price | `lib/core/printing/gst_rate_summary.dart` | US-PRNT-014 |
| INV-PRNT-044 | Screen | Preview of bills, quotations and orders in the whole window (web and desktop) | `lib/common_widgets/file_preview_page.dart` | US-PRNT-015 |
| INV-PRNT-045 | Button | Print, Download, Scan QR and WhatsApp at the top right of that preview | `lib/common_widgets/file_preview_page.dart` | US-PRNT-015 |
| INV-PRNT-046 | Business rule | Page width by the size of the paper | `lib/common_widgets/file_preview_page.dart` | US-PRNT-015 |

## CORE

| ID | Type | Name | File | Story |
|---|---|---|---|---|
| INV-CORE-001 | Setting | Font in the Theme drawer | `lib/features/dashboard/presentation/widgets/theme_sheet.dart` | US-CORE-001 |
| INV-CORE-002 | Business rule | List of fonts and the default | `lib/core/theme/app_font.dart` | US-CORE-001 |
| INV-CORE-003 | Service method | ThemeService.setFont | `lib/core/services/theme_service.dart` | US-CORE-001 |
| INV-CORE-004 | Menu | Font name in the Theme row of the side menu | `lib/core/services/theme_service.dart` | US-CORE-001 |
| INV-CORE-005 | Business rule | Hindi and Marathi letters stay in Poppins | `lib/core/theme/app_font.dart` | US-CORE-001 |
| INV-CORE-006 | Dialog | Theme drawer from the side menu | `lib/features/dashboard/presentation/widgets/theme_sheet.dart` | US-CORE-001 |
| INV-CORE-007 | Business rule | Preview of the choices before applying | `lib/features/dashboard/presentation/widgets/theme_sheet.dart` | US-CORE-001 |
| INV-CORE-008 | Setting | Light, Dark or System | `lib/features/dashboard/presentation/widgets/theme_sheet.dart` | US-CORE-002 |
| INV-CORE-009 | Setting | Accent colour | `lib/features/dashboard/presentation/widgets/theme_sheet.dart` | US-CORE-003 |
| INV-CORE-010 | Dialog | Custom accent colour | `lib/features/dashboard/presentation/widgets/theme_sheet.dart` | US-CORE-003 |
| INV-CORE-011 | Notification | Order reminders: when, also for an order taken late for the same day, and with which text | `lib/core/notifications/notification_rules.dart` | US-CORE-004 |
| INV-CORE-012 | Background job | Set reminders on the phone, also after a restart | `lib/core/notifications/notification_gateway.dart` | US-CORE-004 |
| INV-CORE-013 | Service method | loadOrdersToRemind | `lib/core/database/local_store.dart` | US-CORE-004 |
| INV-CORE-014 | Notification | Low stock and out of stock alert | `lib/core/notifications/app_notifications.dart` | US-CORE-005 |
| INV-CORE-015 | Business rule | A product is reported only when its stock got worse | `lib/core/notifications/notification_rules.dart` | US-CORE-005 |
| INV-CORE-016 | Service method | loadStockItems | `lib/core/database/local_store.dart` | US-CORE-005 |
| INV-CORE-017 | Screen | Notifications page | `lib/core/notifications/notification_settings_page.dart` | US-CORE-006 |
| INV-CORE-018 | Setting | Switches for the two order reminders and low stock | `lib/core/notifications/notification_settings.dart` | US-CORE-006 |
| INV-CORE-019 | Setting | Reminder time | `lib/core/notifications/notification_settings.dart` | US-CORE-006 |
| INV-CORE-020 | Button | Send a test notification | `lib/core/notifications/notification_settings_page.dart` | US-CORE-006 |
| INV-CORE-021 | Menu | Notifications in the side menu, Android and iOS only | `lib/features/dashboard/presentation/pages/flyout_menu.dart` | US-CORE-006 |
| INV-CORE-022 | Dialog | One-time explanation before the phone asks | `lib/core/notifications/notification_settings_page.dart` | US-CORE-007 |
| INV-CORE-023 | Permission | Phone permission, with a banner when it is off | `lib/core/notifications/notification_settings_page.dart` | US-CORE-007 |
| INV-CORE-024 | Deep link | Tap on a notification opens Orders or Availability | `lib/core/notifications/app_notifications.dart` | US-CORE-008 |
| INV-CORE-025 | Session rule | Signing out cancels all notifications | `lib/core/notifications/app_notifications.dart` | US-CORE-009 |
| INV-CORE-026 | Business rule | Capital first letter in every word of names, addresses and titles | `lib/core/utils/app_text_case.dart` | US-CORE-010 |
| INV-CORE-027 | Business rule | Capital letter at the start of each sentence in notes and descriptions | `lib/core/utils/app_text_case.dart` | US-CORE-010 |
| INV-CORE-028 | Business rule | Units after a number stay small | `lib/core/utils/app_text_case.dart` | US-CORE-010 |
| INV-CORE-029 | Empty state | Description and notes fields without a sample text | `lib/features/billing/presentation/pages/billing_page.dart` | US-CORE-011 |
| INV-CORE-030 | Business rule | Only the typed word changes, a corrected first letter stays | `lib/core/utils/app_text_case.dart` | US-CORE-010 |
| INV-CORE-031 | Dialog | Side drawer at the right edge (web and desktop) | `lib/common_widgets/glass_bottom_sheet.dart` | US-CORE-012 |
| INV-CORE-032 | Business rule | One X in a drawer | `lib/common_widgets/desktop_drawer_scope.dart` | US-CORE-012 |
| INV-CORE-033 | Dialog | Popup calendar for a date range | `lib/common_widgets/range_calendar_sheet.dart` | US-CORE-013 |
| INV-CORE-034 | Filter | Quick choices Today, Last 7 days, This month, Last month | `lib/common_widgets/range_calendar_sheet.dart` | US-CORE-013 |
| INV-CORE-035 | Form field | Typed first and last date | `lib/common_widgets/range_calendar_sheet.dart` | US-CORE-013 |
| INV-CORE-036 | Validation | Only a full range inside the allowed days can be applied | `lib/common_widgets/range_calendar_sheet.dart` | US-CORE-013 |
| INV-CORE-037 | Error state | Message for typed dates that cannot be read | `lib/common_widgets/range_calendar_sheet.dart` | US-CORE-013 |
| INV-CORE-038 | Business rule | Movement of pages, drawers and popups | `lib/core/ui/app_motion.dart` | US-CORE-014 |
| INV-CORE-039 | Business rule | Sections of the main screen glide in and keep their content | `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` | US-CORE-014 |
| INV-CORE-040 | Business rule | Sections do not move when animations are switched off | `lib/core/ui/app_motion.dart` | US-CORE-014 |
| INV-CORE-041 | Business rule | Hidden sections wait and catch up when opened | `lib/core/ui/pane_visibility.dart` | US-CORE-015 |
| INV-CORE-042 | Background job | Remove old copies of lists at the start | `lib/core/services/local_user_data_guard.dart` | US-CORE-016 |
| INV-CORE-043 | Screen | Table of a list in wide windows on web and desktop | `lib/common_widgets/app_data_table.dart` | US-CORE-017 |
| INV-CORE-044 | Calculation | Total row of all matching records | `lib/common_widgets/app_data_table.dart` | US-CORE-017 |
| INV-CORE-045 | Button | Pages of 50 rows | `lib/common_widgets/app_data_table.dart` | US-CORE-017 |
| INV-CORE-046 | Loading state | Grey lines, and the message of an empty table | `lib/common_widgets/app_data_table.dart` | US-CORE-017 |
| INV-CORE-047 | Business rule | Table from a width of 980 on web, macOS and Windows | `lib/core/ui/desktop_canvas.dart` | US-CORE-017 |
| INV-CORE-048 | Sort | Headings of a table | `lib/common_widgets/app_data_table.dart` | US-CORE-018 |
| INV-CORE-049 | Form field | Tick boxes that add up rows | `lib/common_widgets/app_data_table.dart` | US-CORE-019 |
| INV-CORE-050 | Setting | Compact, saved for each list on the device | `lib/common_widgets/app_data_table.dart` | US-CORE-020 |
| INV-CORE-051 | Setting | Columns, saved for each list on the device | `lib/common_widgets/app_data_table.dart` | US-CORE-020 |
| INV-CORE-052 | Business rule | A column can be left out when the table is too narrow | `lib/common_widgets/app_data_table.dart` | US-CORE-017 |

## PURC

| ID | Type | Name | File | Story |
|---|---|---|---|---|
| INV-PURC-001 | Export | Purchase report PDF | `lib/features/inventory_management/presentation/pages/enhanced_purchase_screen.dart` | US-PURC-001 |
| INV-PURC-002 | Menu | Three-dot menu: Download (Purchase tab) | `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` | US-PURC-001 |
| INV-PURC-003 | Button | Page heading: Download (web and desktop) | `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` | US-PURC-001 |
| INV-PURC-004 | Button | Document icon in the expanded purchase view | `lib/features/inventory_management/presentation/pages/enhanced_purchase_screen.dart` | US-PURC-001 |
| INV-PURC-005 | Empty state | No purchases for the report | `lib/features/inventory_management/presentation/pages/enhanced_purchase_screen.dart` | US-PURC-001 |
| INV-PURC-006 | Button | Download arrow in the filter bar (removed 2026-12-23) | `lib/features/inventory_management/presentation/widgets/purchase_filter_widget.dart` | US-PURC-002 |
| INV-PURC-007 | Dialog | Add Custom Unit drawer | `lib/features/inventory_management/presentation/widgets/add_custom_unit_sheet.dart` | US-PURC-003 |
| INV-PURC-008 | Button | Add unit inside a unit, and remove a level | `lib/features/inventory_management/presentation/widgets/add_custom_unit_sheet.dart` | US-PURC-003 |
| INV-PURC-009 | Form field | Usual quantity per level (removed 2026-12-24) | `lib/features/inventory_management/presentation/pages/purchase_settings_page.dart` | US-PURC-003 |
| INV-PURC-010 | Validation | Checks on the levels of a master unit, shown in the drawer | `lib/features/inventory_management/presentation/widgets/add_custom_unit_sheet.dart` | US-PURC-003 |
| INV-PURC-011 | Business rule | Missing units inside a master unit are created | `lib/core/services/unit_catalog_service.dart` | US-PURC-003 |
| INV-PURC-012 | Offline and sync | Units saved on the device and in the owner's cloud account | `lib/core/services/unit_catalog_service.dart` | US-PURC-003 |
| INV-PURC-013 | Permission | Only the owner can write product settings in the cloud | `firestore.rules` | US-PURC-003 |
| INV-PURC-014 | Form field | Quantity per level in Add Purchase | `lib/features/inventory_management/presentation/pages/purchase_page.dart` | US-PURC-004 |
| INV-PURC-015 | Calculation | Stock and cost in the smallest unit | `lib/core/services/unit_chain.dart` | US-PURC-004 |
| INV-PURC-016 | Validation | Every quantity is needed for a purchase | `lib/features/inventory_management/presentation/pages/purchase_page.dart` | US-PURC-004 |
| INV-PURC-017 | Validation | Product with stock in another unit cannot switch | `lib/features/inventory_management/presentation/pages/purchase_page.dart` | US-PURC-004 |
| INV-PURC-018 | Business rule | Buying by a middle unit | `lib/features/inventory_management/presentation/pages/purchase_page.dart` | US-PURC-005 |
| INV-PURC-019 | Business rule | A pack purchase keeps the other product details | `lib/features/product/offline/controllers/product_offline_controller.dart` | US-PURC-006 |
| INV-PURC-020 | Business rule | Levels after editing a purchase | `lib/core/services/unit_chain.dart` | US-PURC-006 |
| INV-PURC-021 | Business rule | A new level is scrolled into view | `lib/features/inventory_management/presentation/widgets/add_custom_unit_sheet.dart` | US-PURC-003 |
| INV-PURC-022 | Form field | Bottle fields of older products in Add Purchase | `lib/features/inventory_management/presentation/pages/purchase_page.dart` | US-PURC-004 |
| INV-PURC-023 | Business rule | Typed quantities stay when the same nested master unit is chosen again | `lib/features/inventory_management/presentation/pages/purchase_page.dart` | US-PURC-004 |
| INV-PURC-024 | Form field | Sale price of each middle unit in Add Purchase | `lib/features/inventory_management/presentation/pages/purchase_page.dart` | US-PURC-007 |
| INV-PURC-025 | Form field | Sale price of each middle unit in Edit Purchase | `lib/features/inventory_management/presentation/pages/enhanced_purchase_screen.dart` | US-PURC-007 |
| INV-PURC-026 | Validation | Price of a middle unit must be above its cost | `lib/features/inventory_management/domain/utils/sale_price_policy.dart` | US-PURC-007 |
| INV-PURC-027 | Setting | Buy In One Unit, Sell In Another | `lib/features/inventory_management/presentation/pages/purchase_settings_page.dart` | US-PURC-008 |
| INV-PURC-028 | Form field | Purchase Unit, Sold Unit and both quantities | `lib/features/inventory_management/presentation/pages/purchase_page.dart` | US-PURC-008 |
| INV-PURC-029 | Calculation | Cost per sold unit and supplier total | `lib/features/inventory_management/presentation/pages/purchase_page.dart` | US-PURC-008 |
| INV-PURC-030 | Validation | No new stock unit while old stock is left | `lib/features/inventory_management/presentation/pages/purchase_page.dart` | US-PURC-008 |
| INV-PURC-031 | Validation | One stock unit per product in the purchase cart | `lib/features/inventory_management/presentation/pages/purchase_cart_session_page.dart` | US-PURC-008 |
| INV-PURC-032 | Business rule | Units and sizes the product remembers | `lib/core/services/purchase_unit_link.dart` | US-PURC-008 |
| INV-PURC-033 | Form field | Also Sell In, size and price | `lib/features/inventory_management/presentation/pages/purchase_page.dart` | US-PURC-009 |
| INV-PURC-034 | Calculation | Price of the second unit from the main price | `lib/core/services/unit_catalog_service.dart` | US-PURC-009 |
| INV-PURC-035 | Business rule | Untouched price keeps its exact value | `lib/features/inventory_management/presentation/pages/enhanced_purchase_screen.dart` | US-PURC-010 |
| INV-PURC-036 | Form field | Drug Schedule in Add New Product from Add Purchase (medical shops) | `lib/features/inventory_management/presentation/pages/purchase_page.dart` | US-PURC-011 |
| INV-PURC-037 | Form field | Drug Schedule on the purchase form (medical shops) | `lib/features/inventory_management/presentation/pages/purchase_page.dart` | US-PURC-012 |
| INV-PURC-038 | Business rule | A changed drug schedule is saved on the product with the purchase or the cart line | `lib/features/inventory_management/presentation/pages/purchase_page.dart` | US-PURC-012 |
| INV-PURC-039 | Business rule | A schedule outside H, H1 and X is shown as its own choice | `lib/features/inventory_management/presentation/widgets/drug_schedule_field.dart` | US-PURC-012 |
| INV-PURC-040 | Dialog | Add a supplier from a purchase or product form | `lib/features/inventory_management/presentation/widgets/quick_add_party_sheet.dart` | US-PURC-013 |
| INV-PURC-041 | Business rule | A supplier with the same name is chosen instead of added | `lib/features/inventory_management/domain/utils/quick_add_party_logic.dart` | US-PURC-013 |
| INV-PURC-042 | Business rule | New custom fields appear in the open purchase form after the settings | `lib/features/inventory_management/presentation/pages/purchase_page.dart` | US-PURC-014 |
| INV-PURC-043 | Setting | Column Batch of the purchase report | `lib/core/services/purchase_report_settings_service.dart` | US-PURC-001 |
| INV-PURC-044 | Screen | Purchase table in wide windows on web and desktop | `lib/features/inventory_management/presentation/widgets/purchase_desktop_table.dart` | US-PURC-015 |
| INV-PURC-045 | Calculation | Total row: quantity and amount of all matching purchases | `lib/features/inventory_management/presentation/widgets/purchase_desktop_table.dart` | US-PURC-015 |
| INV-PURC-046 | Button | Pages of 50 rows | `lib/common_widgets/app_data_table.dart` | US-PURC-015 |
| INV-PURC-047 | Empty state | No purchases, or none that match | `lib/features/inventory_management/presentation/widgets/purchase_list_widget.dart` | US-PURC-015 |
| INV-PURC-048 | Loading state | Grey lines in the purchase table | `lib/common_widgets/app_data_table.dart` | US-PURC-015 |
| INV-PURC-049 | Business rule | Table from a width of 980, cards below it and on phones | `lib/features/inventory_management/presentation/pages/enhanced_purchase_screen.dart` | US-PURC-015 |
| INV-PURC-050 | Sort | Headings of the purchase table | `lib/common_widgets/app_data_table.dart` | US-PURC-016 |
| INV-PURC-051 | Search | Product or company in the purchase table | `lib/features/inventory_management/presentation/widgets/purchase_desktop_table.dart` | US-PURC-017 |
| INV-PURC-052 | Business rule | Summary and report follow the search | `lib/features/inventory_management/presentation/pages/enhanced_purchase_screen.dart` | US-PURC-017 |
| INV-PURC-053 | Filter | Period: All, Today, Month, Year, Custom | `lib/features/inventory_management/presentation/widgets/purchase_filter_widget.dart` | US-PURC-018 |
| INV-PURC-054 | Filter | Supplier, chosen in the window Select Supplier | `lib/features/inventory_management/presentation/widgets/purchase_filter_widget.dart` | US-PURC-018 |
| INV-PURC-055 | Form field | Tick boxes of the rows and of the heading | `lib/common_widgets/app_data_table.dart` | US-PURC-019 |
| INV-PURC-056 | Calculation | Number and sum of the ticked purchases | `lib/common_widgets/app_data_table.dart` | US-PURC-019 |
| INV-PURC-057 | Setting | Compact, saved on the device | `lib/common_widgets/app_data_table.dart` | US-PURC-020 |
| INV-PURC-058 | Setting | Columns of the purchase table, saved on the device | `lib/common_widgets/app_data_table.dart` | US-PURC-020 |
| INV-PURC-059 | Gesture | Press, right-click and long press on a row | `lib/common_widgets/app_data_table.dart` | US-PURC-021 |
| INV-PURC-060 | Business rule | Batch number with expiry in the purchase table | `lib/features/inventory_management/presentation/widgets/purchase_desktop_table.dart` | US-PURC-015 |

## PROD

| ID | Type | Name | File | Story |
|---|---|---|---|---|
| INV-PROD-001 | Form field | Quantity per level in the product form | `lib/features/inventory_management/presentation/pages/enhanced_product_page.dart` | US-PROD-001 |
| INV-PROD-002 | Validation | Every quantity is needed for a product | `lib/features/inventory_management/presentation/pages/enhanced_product_page.dart` | US-PROD-001 |
| INV-PROD-003 | Validation | Product with stock in another unit cannot switch | `lib/features/inventory_management/presentation/pages/enhanced_product_page.dart` | US-PROD-001 |
| INV-PROD-004 | Form field | Default sales unit offers every level | `lib/features/inventory_management/presentation/pages/enhanced_product_page.dart` | US-PROD-001 |
| INV-PROD-005 | Business rule | How the levels are stored on a product | `lib/core/services/unit_chain.dart` | US-PROD-001 |
| INV-PROD-006 | Form field | Bottle fields of older products in the product form | `lib/features/inventory_management/presentation/pages/enhanced_product_page.dart` | US-PROD-001 |
| INV-PROD-007 | Business rule | Quantities kept or restored when a master unit is tapped | `lib/features/inventory_management/presentation/pages/enhanced_product_page.dart` | US-PROD-001 |
| INV-PROD-008 | Form field | Sale price of each middle unit in Edit Product | `lib/features/inventory_management/presentation/pages/enhanced_product_page.dart` | US-PROD-001 |
| INV-PROD-009 | Business rule | Unit and price on a barcode label | `lib/features/inventory_management/domain/utils/barcode_label_unit_price.dart` | US-PROD-002 |
| INV-PROD-010 | Dialog | Window to add or edit a custom field, with its checks | `lib/features/inventory_management/presentation/widgets/custom_column_editor.dart` | US-PROD-003 |
| INV-PROD-011 | Dialog | Question before deleting a custom field | `lib/features/inventory_management/presentation/widgets/custom_column_editor.dart` | US-PROD-003 |
| INV-PROD-012 | Screen | Product Settings with the list of custom fields and dragging | `lib/features/inventory_management/presentation/pages/product_settings_page.dart` | US-PROD-003 |
| INV-PROD-013 | Setting | Card "Product Custom Fields" in Purchase Settings | `lib/features/inventory_management/presentation/pages/purchase_settings_page.dart` | US-PROD-003 |
| INV-PROD-014 | Service method | Add, change, delete, enable and order custom fields, shown before saving | `lib/core/services/product_settings_service.dart` | US-PROD-003 |
| INV-PROD-015 | Screen | Product table in wide windows on web and desktop | `lib/features/inventory_management/presentation/widgets/product_list_widget.dart` | US-PROD-004 |
| INV-PROD-016 | Filter | Category and search in the bar of the table | `lib/features/inventory_management/presentation/pages/enhanced_product_page.dart` | US-PROD-004 |
| INV-PROD-017 | Button | Flat View and Grouped View in the bar of the table | `lib/features/inventory_management/presentation/pages/enhanced_product_page.dart` | US-PROD-004 |
| INV-PROD-018 | Business rule | Status by the low stock limit, or 5 | `lib/features/inventory_management/presentation/widgets/product_list_widget.dart` | US-PROD-004 |

## QUOT

| ID | Type | Name | File | Story |
|---|---|---|---|---|
| INV-QUOT-001 | Business rule | Units offered and first selected in a quotation | `lib/features/quotation/presentation/widgets/quotation_products_panel.dart` | US-QUOT-001 |
| INV-QUOT-002 | Calculation | Price per unit in a quotation | `lib/features/quotation/presentation/widgets/quotation_products_panel.dart` | US-QUOT-001 |
| INV-QUOT-003 | Business rule | New quotations have the type Products, without a choice | `lib/features/quotation/presentation/pages/quotation_screen.dart` | US-QUOT-002 |
| INV-QUOT-004 | Dialog | Other service charges in a quotation | `lib/features/quotation/presentation/pages/quotation_screen.dart` | US-QUOT-002 |
| INV-QUOT-005 | Business rule | Type choice and schedule only for older quotations with services | `lib/features/quotation/presentation/pages/quotation_screen.dart` | US-QUOT-003 |
| INV-QUOT-006 | Form field | Service charges and discount keep their decimals, empty instead of 0 | `lib/features/quotation/presentation/pages/quotation_screen.dart` | US-QUOT-003 |
| INV-QUOT-007 | Business rule | Cleared texts of a quotation are saved empty | `lib/features/quotation/presentation/pages/quotation_screen.dart` | US-QUOT-004 |
| INV-QUOT-008 | Screen | Quotation table in wide windows on web and desktop | `lib/features/quotation/presentation/pages/quotation_list_page.dart` | US-QUOT-005 |
| INV-QUOT-009 | Search | Title, customer, number or phone number | `lib/features/quotation/presentation/pages/quotation_list_page.dart` | US-QUOT-005 |
| INV-QUOT-010 | Button | Print on a row, one at a time | `lib/features/quotation/presentation/pages/quotation_list_page.dart` | US-QUOT-005 |

## PRET

| ID | Type | Name | File | Story |
|---|---|---|---|---|
| INV-PRET-001 | Button | Start return in the page heading on web and desktop | `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` | US-PRET-001 |
| INV-PRET-002 | Button | Round + button on the tab New Return on a phone | `lib/features/purchase_return/presentation/pages/purchase_return_screen.dart` | US-PRET-001 |
| INV-PRET-003 | Dialog | List of suppliers before a return | `lib/features/inventory_management/presentation/widgets/purchase_supplier_pick_sheet.dart` | US-PRET-001 |
| INV-PRET-004 | Screen | Return history as a table in wide windows on web and desktop | `lib/features/purchase_return/presentation/widgets/purchase_return_table.dart` | US-PRET-002 |
| INV-PRET-005 | Gesture | Press a row to open or close its products | `lib/features/purchase_return/presentation/widgets/purchase_return_table.dart` | US-PRET-002 |
| INV-PRET-006 | Empty state | No returns yet | `lib/features/purchase_return/presentation/widgets/purchase_return_table.dart` | US-PRET-002 |

## STOCK

| ID | Type | Name | File | Story |
|---|---|---|---|---|
| INV-STOCK-001 | Export | Stock report PDF | `lib/core/services/inventory_report_service.dart` | US-STOCK-001 |
| INV-STOCK-002 | Calculation | Low Stock and Out Of Stock counts | `lib/core/services/inventory_report_service.dart` | US-STOCK-001 |
| INV-STOCK-003 | Business rule | Landscape page with more than 7 columns | `lib/core/services/inventory_report_service.dart` | US-STOCK-001 |
| INV-STOCK-004 | Setting | Column Batch of the stock report | `lib/core/services/stock_report_settings_service.dart` | US-STOCK-001 |
| INV-STOCK-005 | Screen | Stock table in wide windows on web and desktop | `lib/features/availability/presentation/pages/availability_page.dart` | US-STOCK-002 |
| INV-STOCK-006 | Filter | All, In Stock, Low Stock, Out of Stock and EXPIRED with their numbers | `lib/features/availability/presentation/pages/availability_page.dart` | US-STOCK-002 |
| INV-STOCK-007 | Sort | Expired first, then out of stock, low stock and the others | `lib/features/availability/presentation/pages/availability_page.dart` | US-STOCK-002 |
| INV-STOCK-008 | Calculation | Total of Stock Value for the products shown | `lib/features/availability/presentation/pages/availability_page.dart` | US-STOCK-002 |
| INV-STOCK-009 | Gesture | Press a row to open or close its batches | `lib/features/availability/presentation/pages/availability_page.dart` | US-STOCK-003 |
| INV-STOCK-010 | Button | Add stock and Adjust below the batches | `lib/features/availability/presentation/pages/availability_page.dart` | US-STOCK-003 |
| INV-STOCK-011 | Business rule | Oldest batch with expiry and number of other batches in the stock table | `lib/features/availability/presentation/pages/availability_page.dart` | US-STOCK-002 |

## EVNT

| ID | Type | Name | File | Story |
|---|---|---|---|---|
| INV-EVNT-001 | Screen | New Order form | `lib/features/event_order/presentation/pages/event_order_screen.dart` | US-EVNT-001 |
| INV-EVNT-002 | Validation | Customer name and order name are needed | `lib/features/event_order/presentation/pages/event_order_screen.dart` | US-EVNT-001 |
| INV-EVNT-003 | Validation | Advance not higher than the total | `lib/features/event_order/domain/utils/event_order_math.dart` | US-EVNT-001 |
| INV-EVNT-004 | Calculation | Total and due of an order | `lib/features/event_order/domain/utils/event_order_math.dart` | US-EVNT-001 |
| INV-EVNT-005 | Service method | EventOrderCubit.updateEventOrder | `lib/features/event_order/presentation/cubit/event_order_cubit.dart` | US-EVNT-002 |
| INV-EVNT-006 | Business rule | Find the order on the device by its local or server number | `lib/features/event_order/presentation/cubit/event_order_cubit.dart` | US-EVNT-002 |
| INV-EVNT-007 | Business rule | Older event booking keeps its kind and amounts | `lib/features/event_order/domain/utils/event_order_math.dart` | US-EVNT-003 |
| INV-EVNT-008 | Dialog | Add, edit and delete a schedule item | `lib/features/event_order/presentation/pages/event_order_screen.dart` | US-EVNT-014 |
| INV-EVNT-009 | Form field | Order Charges on every order | `lib/features/event_order/presentation/pages/event_order_screen.dart` | US-EVNT-001 |
| INV-EVNT-010 | Screen | Order list | `lib/features/event_order/presentation/pages/event_order_list_page.dart` | US-EVNT-004 |
| INV-EVNT-011 | Filter | Status chips with numbers | `lib/features/event_order/presentation/pages/event_order_list_page.dart` | US-EVNT-004 |
| INV-EVNT-012 | Filter | Date chips, starting on All | `lib/features/event_order/presentation/pages/event_order_list_page.dart` | US-EVNT-004 |
| INV-EVNT-013 | Search | Search orders by name, customer or phone | `lib/features/event_order/offline/controllers/event_order_offline_controller.dart` | US-EVNT-004 |
| INV-EVNT-014 | Empty state | No orders found, loading and error of the list | `lib/features/event_order/presentation/pages/event_order_list_page.dart` | US-EVNT-004 |
| INV-EVNT-015 | Export | Order report PDF | `lib/features/event_order/data/services/event_order_report_pdf_generator.dart` | US-EVNT-005 |
| INV-EVNT-016 | Dialog | Cancel order with a reason | `lib/features/event_order/presentation/pages/event_order_list_page.dart` | US-EVNT-006 |
| INV-EVNT-017 | Business rule | Returned advance as credit in the customer ledger | `lib/features/event_order/presentation/cubit/event_order_cubit.dart` | US-EVNT-006 |
| INV-EVNT-018 | Screen | Custom columns of orders and schedule | `lib/features/event_order/presentation/pages/event_order_custom_columns_page.dart` | US-EVNT-007 |
| INV-EVNT-019 | Business rule | Custom fields shown on every order | `lib/features/event_order/presentation/pages/event_order_screen.dart` | US-EVNT-007 |
| INV-EVNT-020 | Validation | Required custom fields | `lib/features/event_order/presentation/pages/event_order_screen.dart` | US-EVNT-007 |
| INV-EVNT-021 | Setting | Bill type for orders | `lib/features/event_order/data/services/event_order_format_settings.dart` | US-EVNT-008 |
| INV-EVNT-022 | Business rule | Every booking is named an order on screen, print and QR | `lib/features/event_order/data/services/event_order_pdf_service.dart` | US-EVNT-009 |
| INV-EVNT-023 | Form field | Product code or barcode in Add Items | `lib/features/event_order/presentation/pages/event_order_screen.dart` | US-EVNT-010 |
| INV-EVNT-024 | Business rule | A product added again raises the quantity of its line | `lib/features/event_order/presentation/pages/event_order_screen.dart` | US-EVNT-010 |
| INV-EVNT-025 | Dialog | Add Items drawer of an order | `lib/features/event_order/presentation/widgets/order_add_items_sheet.dart` | US-EVNT-011 |
| INV-EVNT-026 | Search | Search products in Add Items, best sellers first | `lib/features/event_order/presentation/widgets/order_add_items_sheet.dart` | US-EVNT-011 |
| INV-EVNT-027 | Dialog | Unit, quantity, rate and discount of an ordered product | `lib/features/event_order/presentation/widgets/order_add_items_sheet.dart` | US-EVNT-012 |
| INV-EVNT-028 | Calculation | Whole stock units and rate per stock unit | `lib/features/event_order/presentation/widgets/order_add_items_sheet.dart` | US-EVNT-012 |
| INV-EVNT-029 | Form field | Quantity of an order line, typed or with - and + | `lib/features/event_order/presentation/widgets/order_add_items_sheet.dart` | US-EVNT-013 |
| INV-EVNT-030 | Button | GST switch of an order line | `lib/features/event_order/presentation/pages/event_order_screen.dart` | US-EVNT-013 |
| INV-EVNT-031 | Gesture | Swipe a line away, and remove all lines with the bin | `lib/features/event_order/presentation/pages/event_order_screen.dart` | US-EVNT-013 |
| INV-EVNT-032 | Button | Schedule switch, with a question before items are removed | `lib/features/event_order/presentation/pages/event_order_screen.dart` | US-EVNT-014 |
| INV-EVNT-033 | Business rule | Stored kind follows order charges and schedule items | `lib/features/event_order/domain/utils/event_order_math.dart` | US-EVNT-001 |
| INV-EVNT-034 | Empty state | Amount fields of an order empty with a placeholder | `lib/features/event_order/presentation/pages/event_order_screen.dart` | US-EVNT-001 |
| INV-EVNT-035 | Business rule | Charges and schedule items never counted in a saved order are not loaded | `lib/features/event_order/presentation/pages/event_order_screen.dart` | US-EVNT-002 |
| INV-EVNT-036 | Business rule | Cleared texts of an order are saved empty | `lib/features/event_order/presentation/pages/event_order_screen.dart` | US-EVNT-002 |
| INV-EVNT-037 | Button | New Order in the page heading on web and desktop | `lib/features/event_order/presentation/pages/event_order_list_page.dart` | US-EVNT-001 |
| INV-EVNT-038 | Screen | Order table in wide windows on web and desktop | `lib/features/event_order/presentation/pages/event_order_list_page.dart` | US-EVNT-015 |
| INV-EVNT-039 | Calculation | Sums of Total, Advance and Due | `lib/features/event_order/presentation/pages/event_order_list_page.dart` | US-EVNT-015 |
| INV-EVNT-040 | Button | Invoice and print on a row | `lib/features/event_order/presentation/pages/event_order_list_page.dart` | US-EVNT-015 |
| INV-EVNT-041 | Menu | Scan QR, Share, Cancel order and Delete behind the three dots of a row | `lib/features/event_order/presentation/pages/event_order_list_page.dart` | US-EVNT-015 |

## CUST

| ID | Type | Name | File | Story |
|---|---|---|---|---|
| INV-CUST-001 | Business rule | Older refund entries shown as order refunds | `lib/features/event_order/domain/utils/event_order_cancel_math.dart` | US-CUST-001 |
| INV-CUST-002 | Business rule | Orders named Order on the customer pages and pending report | `lib/features/customer/presentation/pages/customer_details_page.dart` | US-CUST-001 |
| INV-CUST-003 | Calculation | Balance from the ledger, sent only when it changed | `lib/features/customer/offline/controllers/customer_transaction_offline_controller.dart` | US-CUST-002 |
| INV-CUST-004 | Button | WhatsApp reminders row on the Customers page | `lib/features/customer/presentation/pages/enhanced_customer_page.dart` | US-CUST-003 |
| INV-CUST-005 | Screen | WhatsApp reminders page with loading, empty and error states | `lib/features/customer/presentation/pages/whatsapp_reminders_page.dart` | US-CUST-003 |
| INV-CUST-006 | Search | Name or mobile number of a customer who owes money | `lib/features/customer/presentation/pages/whatsapp_reminders_page.dart` | US-CUST-003 |
| INV-CUST-007 | Validation | Who can be selected, Select all up to 200 | `lib/features/customer/presentation/pages/whatsapp_reminders_page.dart` | US-CUST-003 |
| INV-CUST-008 | Dialog | Confirm sheet with count, total and message | `lib/features/customer/presentation/pages/whatsapp_reminders_page.dart` | US-CUST-003 |
| INV-CUST-009 | Dialog | Result with the reasons for customers left out | `lib/features/customer/presentation/pages/whatsapp_reminders_page.dart` | US-CUST-003 |
| INV-CUST-010 | API endpoint | sendPendingReminders | `functions/whatsapp.js` | US-CUST-003 |
| INV-CUST-011 | Calculation | Amount on the server compared with the screen | `functions/whatsapp_rules.js` | US-CUST-003 |
| INV-CUST-012 | Business rule | 9 AM to 8 PM and one reminder per customer and day | `functions/whatsapp.js` | US-CUST-003 |
| INV-CUST-013 | Integration | WhatsApp Cloud API of Meta | `functions/whatsapp.js` | US-CUST-003 |
| INV-CUST-014 | Dialog | Save agreement and stop reminders to a customer | `lib/features/customer/presentation/pages/whatsapp_reminders_page.dart` | US-CUST-004 |
| INV-CUST-015 | API endpoint | saveReminderSettings | `functions/whatsapp.js` | US-CUST-004 |
| INV-CUST-016 | Database table | Firestore users/{owner}/whatsapp/agreed | `functions/whatsapp.js` | US-CUST-004 |
| INV-CUST-017 | Business rule | WhatsApp text on the privacy page | `hosting/public/privacy.html` | US-CUST-004 |
| INV-CUST-018 | Dialog | Schedule sheet and switch, owner only | `lib/features/customer/presentation/pages/whatsapp_reminders_page.dart` | US-CUST-005 |
| INV-CUST-019 | Background job | runReminderSchedules, every hour from 9:05 AM to 7:05 PM | `functions/whatsapp.js` | US-CUST-005 |
| INV-CUST-020 | Database table | Firestore whatsapp_due and users/{owner}/whatsapp/main | `functions/whatsapp.js` | US-CUST-005 |
| INV-CUST-021 | Tab | History of reminders | `lib/features/customer/presentation/pages/whatsapp_reminders_page.dart` | US-CUST-006 |
| INV-CUST-022 | API endpoint | getReminderStatus | `functions/whatsapp.js` | US-CUST-006 |
| INV-CUST-023 | Database table | Firestore users/{owner}/whatsapp_messages | `functions/whatsapp.js` | US-CUST-006 |
| INV-CUST-024 | API endpoint | whatsappWebhook, signed calls from Meta | `functions/whatsapp.js` | US-CUST-006 |
| INV-CUST-025 | Business rule | STOP blocks a number for all shops (Firestore whatsapp_blocked) | `functions/whatsapp.js` | US-CUST-007 |
| INV-CUST-026 | Setting | Firestore app_config/whatsapp, off until set | `functions/whatsapp.js` | US-CUST-008 |
| INV-CUST-027 | Business rule | Limits per shop and month and per day (Firestore whatsapp_usage) | `functions/whatsapp.js` | US-CUST-008 |
| INV-CUST-028 | Business rule | Pause when Meta charges marketing prices | `functions/whatsapp.js` | US-CUST-008 |
| INV-CUST-029 | Business rule | Ledger entry finds its bill by total and moment | `lib/features/customer/offline/utils/bill_ledger_links.dart` | US-CUST-009 |
| INV-CUST-030 | Calculation | Paid and pending of bills rebuilt from the ledger | `lib/features/customer/offline/controllers/customer_transaction_offline_controller.dart` | US-CUST-002 |
| INV-CUST-031 | Calculation | Received total of a customer without return credit | `lib/features/customer/presentation/pages/customer_transactions_page.dart` | US-CUST-010 |
| INV-CUST-032 | Button | Pending report on the customer card | `lib/features/customer/presentation/widgets/customer_list_widget.dart` | US-CUST-011 |
| INV-CUST-033 | Loading state | Pending report made while its preview is open | `lib/features/customer/data/services/customer_pending_report_source.dart` | US-CUST-011 |
| INV-CUST-034 | Business rule | Whole ledger downloaded once for a customer without entries | `lib/features/customer/data/services/customer_transaction_sync_service.dart` | US-CUST-012 |
| INV-CUST-035 | Screen | Customer table in wide windows on web and desktop | `lib/features/customer/presentation/widgets/customer_list_widget.dart` | US-CUST-013 |
| INV-CUST-036 | Calculation | Total of the pending amounts above 0 | `lib/features/customer/domain/customer_overview_pending.dart` | US-CUST-013 |
| INV-CUST-037 | Button | Collect, pending report, wallet, history, call, SMS and WhatsApp on a row | `lib/features/customer/presentation/widgets/customer_list_widget.dart` | US-CUST-013 |
| INV-CUST-038 | Menu | Right-click or long press on a row | `lib/features/customer/presentation/pages/enhanced_customer_page.dart` | US-CUST-013 |
| INV-CUST-039 | Filter | Pending Amount in the bar of the table | `lib/features/customer/presentation/widgets/customer_filter_widget.dart` | US-CUST-014 |
| INV-CUST-040 | Filter | Period in which the customer was added | `lib/features/customer/presentation/widgets/customer_filter_widget.dart` | US-CUST-014 |
| INV-CUST-041 | Business rule | A customer payment gives the bills it pays its type | `lib/features/customer/offline/controllers/customer_transaction_offline_controller.dart` | US-CUST-015 |
| INV-CUST-042 | Business rule | Online Transfer and Bank Transfer are read as online | `lib/features/customer/domain/entities/customer_transaction.dart` | US-CUST-016 |

## SUPP

| ID | Type | Name | File | Story |
|---|---|---|---|---|
| INV-SUPP-001 | Service method | SupplierTransactionOfflineController.addPurchaseTransaction | `lib/features/supplier/offline/controllers/supplier_transaction_offline_controller.dart` | US-SUPP-001 |
| INV-SUPP-002 | Business rule | Same device number counts as the same purchase only within 1 minute | `lib/features/supplier/domain/utils/supplier_ledger_math.dart` | US-SUPP-001 |
| INV-SUPP-003 | Sort | Supplier ledger by day, then by time of entry | `lib/features/supplier/domain/utils/supplier_ledger_math.dart` | US-SUPP-002 |
| INV-SUPP-004 | Form field | Agency Name, required | `lib/features/supplier/presentation/pages/enhanced_supplier_page.dart` | US-SUPP-003 |
| INV-SUPP-005 | Form field | Supplier Person, optional | `lib/features/supplier/presentation/pages/enhanced_supplier_page.dart` | US-SUPP-003 |
| INV-SUPP-006 | Database table | Supplier person in suppliers, on the device and on the server | `lib/core/database/app_database.dart` | US-SUPP-003 |
| INV-SUPP-007 | Business rule | Older name in parts becomes one agency name when saved | `lib/features/supplier/presentation/pages/enhanced_supplier_page.dart` | US-SUPP-003 |
| INV-SUPP-008 | Search | Supplier list by agency or person | `lib/features/supplier/presentation/widgets/supplier_list_widget.dart` | US-SUPP-004 |
| INV-SUPP-009 | Business rule | Figures above the list follow the same search as the list | `lib/features/supplier/presentation/widgets/supplier_summary_widget.dart` | US-SUPP-004 |
| INV-SUPP-010 | Screen | Supplier table in wide windows on web and desktop | `lib/features/supplier/presentation/widgets/supplier_list_widget.dart` | US-SUPP-005 |
| INV-SUPP-011 | Calculation | Total of the pending amounts above 0 | `lib/features/supplier/presentation/widgets/supplier_list_widget.dart` | US-SUPP-005 |
| INV-SUPP-012 | Button | Pay, supplier ledger, call, SMS and WhatsApp on a row | `lib/features/supplier/presentation/widgets/supplier_list_widget.dart` | US-SUPP-005 |
| INV-SUPP-013 | Menu | Right-click or long press on a row | `lib/features/supplier/presentation/pages/enhanced_supplier_page.dart` | US-SUPP-005 |

## COMP

| ID | Type | Name | File | Story |
|---|---|---|---|---|
| INV-COMP-001 | Screen | Company table in wide windows on web and desktop | `lib/features/company/presentation/widgets/company_list_widget.dart` | US-COMP-001 |
| INV-COMP-002 | Search | Name, phone, code, address, email or contact person | `lib/features/company/presentation/widgets/company_list_widget.dart` | US-COMP-001 |
| INV-COMP-003 | Menu | Press, right-click or long press on a row | `lib/features/company/presentation/pages/enhanced_company_page.dart` | US-COMP-001 |

## EXPN

| ID | Type | Name | File | Story |
|---|---|---|---|---|
| INV-EXPN-001 | Screen | Expense table in wide windows on web and desktop | `lib/features/expense/presentation/pages/expenses_page.dart` | US-EXPN-001 |
| INV-EXPN-002 | Filter | Period: All, This Month, This Year, Last Year, Custom | `lib/features/expense/presentation/pages/expenses_page.dart` | US-EXPN-001 |
| INV-EXPN-003 | Filter | Category, in the bar or by its card | `lib/features/expense/presentation/pages/expenses_page.dart` | US-EXPN-001 |
| INV-EXPN-004 | Search | Title, description or vendor | `lib/features/expense/presentation/pages/expenses_page.dart` | US-EXPN-001 |
| INV-EXPN-005 | Button | Edit and Delete on a row | `lib/features/expense/presentation/pages/expenses_page.dart` | US-EXPN-001 |
| INV-EXPN-006 | Export | Report button in the bar of the table | `lib/features/expense/presentation/pages/expenses_page.dart` | US-EXPN-001 |
| INV-EXPN-007 | Empty state | No Expenses Yet, or No results found with a search or filter | `lib/features/expense/presentation/pages/expenses_page.dart` | US-EXPN-001 |

## DASH

| ID | Type | Name | File | Story |
|---|---|---|---|---|
| INV-DASH-001 | Button | Upcoming orders row with number | `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` | US-DASH-001 |
| INV-DASH-002 | Business rule | Which orders count as upcoming | `lib/features/event_order/offline/controllers/event_order_offline_controller.dart` | US-DASH-001 |
| INV-DASH-003 | Calculation | Returns, net sales and profit of bills | `lib/features/dashboard/data/datasources/dashboard_local_datasource.dart` | US-DASH-002 |
| INV-DASH-004 | Calculation | Sales and profit in the sales chart | `lib/features/dashboard/presentation/widgets/sales_analysis_chart.dart` | US-DASH-002 |
| INV-DASH-005 | Calculation | Total Collected without return credit | `lib/features/dashboard/data/datasources/dashboard_local_datasource.dart` | US-DASH-003 |
| INV-DASH-006 | Menu | Menu bar with Sales, Inventory, Purchasing and Business (web and desktop) | `lib/features/dashboard/presentation/widgets/web_side_menu.dart` | US-DASH-004 |
| INV-DASH-007 | Button | Collapse and expand the menu bar, only in a window at least 1100 wide | `lib/features/dashboard/presentation/widgets/web_side_menu.dart` | US-DASH-004 |
| INV-DASH-008 | Button | Account tile that opens the side menu | `lib/features/dashboard/presentation/widgets/web_side_menu.dart` | US-DASH-004 |
| INV-DASH-009 | Button | Page heading: Download, Settings and Report Settings | `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` | US-DASH-005 |
| INV-DASH-010 | Button | Page heading: Bill report, Barcode and settings of Invoices and Products | `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` | US-DASH-005 |
| INV-DASH-011 | Business rule | Which name is shown for the signed-in person | `lib/core/access/access_control_service.dart` | US-DASH-006 |
| INV-DASH-012 | Loading state | Saved figures or placeholders until the new figures are ready | `lib/features/dashboard/presentation/cubit/optimized_dashboard_cubit.dart` | US-DASH-007 |
| INV-DASH-013 | Business rule | At least 45 seconds between two refreshes that nobody asked for | `lib/core/services/dashboard_ui_refresh_policy.dart` | US-DASH-007 |
| INV-DASH-014 | Gesture | Pull the dashboard down | `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` | US-DASH-007 |
| INV-DASH-015 | Error state | Red line with Retry | `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` | US-DASH-007 |
| INV-DASH-016 | Form field | Name in My Profile, filled with the name of the account | `lib/features/dashboard/presentation/pages/profile_page.dart` | US-DASH-006 |

## REPT

| ID | Type | Name | File | Story |
|---|---|---|---|---|
| INV-REPT-001 | Export | Orders Report of a period | `lib/features/reports/data/services/unified_report_data_service.dart` | US-REPT-001 |
| INV-REPT-002 | Export | Common page layout of the report PDFs | `lib/core/printing/report_layout.dart` | US-REPT-002 |
| INV-REPT-003 | Business rule | Writing of figures, long names and status words in reports | `lib/core/printing/report_layout.dart` | US-REPT-002 |
| INV-REPT-004 | Empty state | No records for this selection | `lib/core/printing/report_layout.dart` | US-REPT-002 |
| INV-REPT-005 | Export | PDF of the Business Reports and expenses | `lib/features/reports/data/services/unified_report_export_service.dart` | US-REPT-002 |
| INV-REPT-006 | Calculation | Total pending of all customers | `lib/features/reports/data/services/unified_report_data_service.dart` | US-REPT-003 |
| INV-REPT-007 | Screen | Report preview in the whole window (web and desktop) | `lib/common_widgets/file_preview_page.dart` | US-REPT-004 |
| INV-REPT-008 | Button | WhatsApp, Print and Download at the top of the report preview | `lib/common_widgets/file_preview_page.dart` | US-REPT-004 |
| INV-REPT-009 | Button | Information icon that shows the details | `lib/common_widgets/file_preview_page.dart` | US-REPT-004 |
| INV-REPT-010 | Gesture | Page width by buttons or pinch, and scrolling | `lib/common_widgets/file_preview_page.dart` | US-REPT-004 |
| INV-REPT-011 | Business rule | Black and white look with the main figure in a black box | `lib/core/printing/report_style.dart` | US-REPT-002 |
| INV-REPT-012 | Business rule | Batch column in the Business Reports with goods | `lib/features/reports/data/services/unified_report_data_service.dart` | US-REPT-005 |
| INV-REPT-013 | Calculation | Finding the batch numbers of a purchase, product or return | `lib/features/inventory_management/domain/utils/report_batch_numbers.dart` | US-REPT-005 |

## GST

| ID | Type | Name | File | Story |
|---|---|---|---|---|
| INV-GST-001 | Screen | My GST home page | `lib/features/gst/presentation/pages/gst_module_page.dart` | US-GST-001 |
| INV-GST-002 | Filter | Period: Month, Last month, 3 months, Full year, Custom | `lib/features/gst/presentation/pages/gst_module_page.dart` | US-GST-001 |
| INV-GST-003 | Calculation | GST to pay in cash, by CGST, SGST and IGST | `lib/features/gst/domain/gst_home_figures.dart` | US-GST-001 |
| INV-GST-004 | Calculation | Order of using credit, month by month | `lib/features/gst/domain/gst_tally_report_engine.dart` | US-GST-001 |
| INV-GST-005 | Permission | My GST for the owner only | `lib/core/access/app_module.dart` | US-GST-001 |
| INV-GST-006 | Empty state | No bills in this period, and loading | `lib/features/gst/presentation/pages/gst_module_page.dart` | US-GST-001 |
| INV-GST-007 | Error state | GST summary could not be loaded | `lib/features/gst/presentation/pages/gst_module_page.dart` | US-GST-001 |
| INV-GST-008 | Business rule | Note on bills without GST | `lib/features/gst/presentation/pages/gst_module_page.dart` | US-GST-002 |
| INV-GST-009 | Button | See these bills, on the home page | `lib/features/gst/presentation/pages/gst_module_page.dart` | US-GST-002 |
| INV-GST-010 | Validation | Check SALES_WITHOUT_GST | `lib/features/gst/domain/gst_summary_engine.dart` | US-GST-002 |
| INV-GST-011 | Button | See these bills, in Fix before filing | `lib/features/gst/presentation/pages/gst_fix_issues_page.dart` | US-GST-002 |
| INV-GST-012 | Business rule | Sales and purchases card | `lib/features/gst/presentation/pages/gst_module_page.dart` | US-GST-003 |
| INV-GST-013 | Tab | Sales in Tax details | `lib/features/gst/presentation/pages/gst_tax_details_page.dart` | US-GST-003 |
| INV-GST-014 | Filter | All bills, Without GST and customer type lists | `lib/features/gst/presentation/pages/gst_tax_details_page.dart` | US-GST-003 |
| INV-GST-015 | Tab | Purchases in Tax details | `lib/features/gst/presentation/pages/gst_tax_details_page.dart` | US-GST-003 |
| INV-GST-016 | Calculation | Due dates of GSTR-1, GSTR-3B and CMP-08 | `lib/features/gst/domain/gst_models.dart` | US-GST-004 |
| INV-GST-017 | Business rule | Days left or overdue | `lib/features/gst/presentation/pages/gst_module_page.dart` | US-GST-004 |
| INV-GST-018 | Export | GST report as PDF | `lib/features/gst/data/services/gst_tally_pdf_builder.dart` | US-GST-005 |
| INV-GST-019 | Export | GST report as Excel CSV | `lib/features/gst/data/services/gst_tally_csv_builder.dart` | US-GST-005 |
| INV-GST-020 | Dialog | Choose the format to send | `lib/features/gst/presentation/gst_export_actions.dart` | US-GST-005 |
| INV-GST-021 | Dialog | Export a NIL report? | `lib/features/gst/presentation/pages/gst_module_page.dart` | US-GST-005 |
| INV-GST-022 | Business rule | Sales register with every bill | `lib/features/gst/data/services/gst_tally_data_loader.dart` | US-GST-005 |
| INV-GST-023 | Business rule | Purchase register with purchases without GST and returns | `lib/features/gst/data/services/gst_tally_data_loader.dart` | US-GST-005 |
| INV-GST-024 | Export | Tally and GSTR-1 JSON files hold GST bills only | `lib/features/gst/data/services/gst_export_service.dart` | US-GST-005 |
| INV-GST-025 | Calculation | Sales check (section 7) | `lib/features/gst/domain/gst_ca_workings.dart` | US-GST-006 |
| INV-GST-026 | Calculation | Sales by GST rate, mixed bills divided (section 8) | `lib/features/gst/domain/gst_tally_report_engine.dart` | US-GST-006 |
| INV-GST-027 | Calculation | GSTR-3B working (section 9) | `lib/features/gst/domain/gst_ca_workings.dart` | US-GST-006 |
| INV-GST-028 | Calculation | GSTR-1 working (section 10) | `lib/features/gst/domain/gst_ca_workings.dart` | US-GST-006 |
| INV-GST-029 | Calculation | HSN summary (section 11) | `lib/features/gst/domain/gst_ca_workings.dart` | US-GST-006 |
| INV-GST-030 | Calculation | Month by month (section 12) | `lib/features/gst/domain/gst_ca_workings.dart` | US-GST-006 |
| INV-GST-031 | Validation | Check before filing in the report | `lib/features/gst/domain/gst_ca_workings.dart` | US-GST-007 |
| INV-GST-032 | Calculation | Credit given up on purchase returns | `lib/features/gst/data/services/gst_tally_data_loader.dart` | US-GST-008 |
| INV-GST-033 | Calculation | Tax at 1% for composition dealers on the screen | `lib/features/gst/presentation/pages/gst_module_page.dart` | US-GST-009 |
| INV-GST-034 | Calculation | CMP-08 working in the report | `lib/features/gst/domain/gst_ca_workings.dart` | US-GST-009 |
| INV-GST-035 | Calculation | Net profit of the period | `lib/features/gst/domain/gst_tally_report_engine.dart` | US-GST-010 |
| INV-GST-036 | Business rule | Cost and profit card | `lib/features/gst/presentation/pages/gst_module_page.dart` | US-GST-010 |
| INV-GST-037 | Screen | Wide My GST page (web and desktop) | `lib/features/gst/presentation/widgets/gst_desktop_home.dart` | US-GST-011 |
| INV-GST-038 | Button | Top bar: Tax details, download and Send report to my CA | `lib/features/gst/presentation/widgets/gst_desktop_home.dart` | US-GST-011 |
| INV-GST-039 | Filter | Period buttons in the top bar | `lib/features/gst/presentation/widgets/gst_desktop_home.dart` | US-GST-011 |
| INV-GST-040 | Validation | Report only for the period that is loaded | `lib/features/gst/presentation/pages/gst_module_page.dart` | US-GST-011 |
| INV-GST-041 | Screen | Sales, returns, purchases and product codes as tables | `lib/features/gst/presentation/widgets/gst_register_table.dart` | US-GST-012 |
| INV-GST-042 | Tab | Tabs and wording in one row | `lib/features/gst/presentation/pages/gst_tax_details_page.dart` | US-GST-012 |
| INV-GST-043 | Button | Button at each point to fix | `lib/features/gst/presentation/pages/gst_fix_issues_page.dart` | US-GST-013 |

## SHOP

| ID | Type | Name | File | Story |
|---|---|---|---|---|
| INV-SHOP-001 | Form field | Drug licence no. (DL), with help line | `lib/features/shop/presentation/pages/shop_details_page.dart` | US-SHOP-001 |
| INV-SHOP-002 | Business rule | Drug licence field only for shop type Medical | `lib/features/shop/domain/entities/shop_type.dart` | US-SHOP-001 |
| INV-SHOP-003 | Permission | Shop Details only for the shop owner | `lib/core/access/app_module.dart` | US-SHOP-001 |

## SYNC

| ID | Type | Name | File | Story |
|---|---|---|---|---|
| INV-SYNC-001 | Sync behaviour | Send a saved record after half a second | `lib/core/services/live_sync_service.dart` | US-SYNC-001 |
| INV-SYNC-002 | Business rule | A sync's own writes start no new sync | `lib/core/services/live_sync_runner.dart` | US-SYNC-001 |
| INV-SYNC-003 | Business rule | Growing wait before a retry, up to 5 minutes | `lib/core/services/live_sync_policy.dart` | US-SYNC-002 |
| INV-SYNC-004 | Offline behaviour | Send waiting records when the connection or the app is back | `lib/core/services/live_sync_service.dart` | US-SYNC-002 |
| INV-SYNC-005 | Database table | Firestore users/{ownerId}/syncMeta/clock, the signal to other devices | `lib/core/services/sync_signal_service.dart` | US-SYNC-003 |
| INV-SYNC-006 | Sync behaviour | Download on a signal, on opening a page, a tab or the app | `lib/core/services/live_sync_service.dart` | US-SYNC-003 |
| INV-SYNC-007 | Business rule | Downloading salary slips gives no signal | `lib/features/employee/data/services/salary_slip_sync_service.dart` | US-SYNC-003 |
| INV-SYNC-008 | Sync behaviour | Ledger entries follow a new customer or supplier | `lib/core/services/live_sync_service.dart` | US-SYNC-001 |
| INV-SYNC-009 | Business rule | Compare a record with what was sent before marking it as sent | `lib/core/services/sync_sent_check.dart` | US-SYNC-004 |
| INV-SYNC-010 | Sync behaviour | Remove a deleted record only after the server delete | `lib/features/event_order/data/services/event_order_sync_service.dart` | US-SYNC-005 |
| INV-SYNC-011 | Sync behaviour | Remove a deleted ledger entry only after the server delete | `lib/features/customer/data/services/customer_transaction_sync_service.dart` | US-SYNC-005 |
| INV-SYNC-012 | Sync behaviour | Save downloaded records in short steps | `lib/core/database/local_import.dart` | US-SYNC-006 |
| INV-SYNC-013 | Business rule | Saving a bill pauses the download | `lib/features/billing/presentation/pages/billing_page.dart` | US-SYNC-006 |
| INV-SYNC-014 | Business rule | Making a bill or quotation PDF pauses the download | `lib/core/printing/bill_pdf_source.dart` | US-SYNC-006 |
| INV-SYNC-015 | Sync behaviour | Stock is downloaded before products | `lib/core/services/sync_bootstrap.dart` | US-SYNC-006 |
| INV-SYNC-016 | Sync behaviour | One shared stock download in the first sync | `lib/features/inventory_management/data/services/purchase_batch_sync_service.dart` | US-SYNC-006 |
| INV-SYNC-017 | Session rule | Clearing the data stops records that are being saved | `lib/core/database/local_import.dart` | US-SYNC-007 |
| INV-SYNC-018 | Business rule | A new ledger entry is not joined with an older downloaded one | `lib/features/customer/offline/controllers/customer_transaction_offline_controller.dart` | US-SYNC-008 |
| INV-SYNC-019 | Business rule | A new bill also signals the products | `lib/features/billing/data/services/bill_sync_service.dart` | US-SYNC-003 |
| INV-SYNC-020 | Sync behaviour | Signal after a customer is changed or deleted directly on the server | `lib/features/customer/presentation/pages/enhanced_customer_page.dart` | US-SYNC-003 |
| INV-SYNC-021 | Business rule | Skip a download when the server shows no change | `lib/core/services/sync_pull_gate.dart` | US-SYNC-009 |
| INV-SYNC-022 | Business rule | Own changes are read back at most every 5 minutes | `lib/core/services/sync_pull_gate.dart` | US-SYNC-009 |
| INV-SYNC-023 | Business rule | A real download when the last one is 1 hour old | `lib/core/services/sync_pull_gate.dart` | US-SYNC-009 |
| INV-SYNC-024 | Offline behaviour | Wait at most 3 seconds for the state of the shop | `lib/core/services/sync_pull_gate.dart` | US-SYNC-009 |
| INV-SYNC-025 | Gesture | Pulling down always asks the server | `lib/common_widgets/pull_to_refresh.dart` | US-SYNC-009 |
| INV-SYNC-026 | Sync behaviour | Times of the last downloads are read before pages ask for records | `lib/core/services/sync_bootstrap.dart` | US-SYNC-009 |
| INV-SYNC-027 | Sync behaviour | Unsent signal is kept and sent after 2 minutes, with the next signal, at the next start or at logout | `lib/core/services/sync_signal_service.dart` | US-SYNC-010 |
| INV-SYNC-028 | Business rule | Full download for missing records, once a day for the same difference | `lib/core/services/sync_cursor_store.dart` | US-SYNC-011 |
| INV-SYNC-029 | Sync behaviour | Purchases and companies are downloaded once at sign-in | `lib/features/inventory_management/data/services/purchase_sync_service.dart` | US-SYNC-012 |
| INV-SYNC-030 | Error state | A refused download is not tried again in the same round | `lib/core/services/sync_bootstrap.dart` | US-SYNC-012 |
| INV-SYNC-031 | Sync behaviour | Payment type of a sent ledger entry is sent again, nothing else of it | `lib/features/customer/data/services/customer_transaction_sync_service.dart` | US-SYNC-013 |
| INV-SYNC-032 | Sync behaviour | A downloaded bill with another type changes the type in the ledger here | `lib/features/billing/offline/controllers/bill_offline_controller.dart` | US-SYNC-013 |

## TOUR

| ID | Type | Name | File | Story |
|---|---|---|---|---|
| INV-TOUR-001 | Dialog | Welcome question with Start Tour and Later | `lib/features/app_tour/tour_welcome.dart` | US-TOUR-001 |
| INV-TOUR-002 | Button | Choice of language in the welcome question | `lib/features/app_tour/tour_welcome.dart` | US-TOUR-001 |
| INV-TOUR-003 | Business rule | Asked once for each login on each device | `lib/features/app_tour/app_tour.dart` | US-TOUR-001 |
| INV-TOUR-004 | Screen | Tour above the real page, with frame, finger and card | `lib/features/app_tour/tour_player.dart` | US-TOUR-002 |
| INV-TOUR-005 | Button | Next, Back, Skip and Finish | `lib/features/app_tour/tour_player.dart` | US-TOUR-002 |
| INV-TOUR-006 | Gesture | Tap on the dark page, keys and Back button of the phone | `lib/features/app_tour/tour_player.dart` | US-TOUR-002 |
| INV-TOUR-007 | Business rule | The page below takes no press | `lib/features/app_tour/tour_player.dart` | US-TOUR-002 |
| INV-TOUR-008 | Empty state | Step without a button on the page, explained in the middle | `lib/features/app_tour/tour_player.dart` | US-TOUR-002 |
| INV-TOUR-009 | Business rule | No moving effects when the device asks for less motion | `lib/features/app_tour/tour_player.dart` | US-TOUR-002 |
| INV-TOUR-010 | Button | "?" on a page | `lib/features/app_tour/app_tour.dart` | US-TOUR-003 |
| INV-TOUR-011 | Menu | App Tour in the side menu | `lib/features/dashboard/presentation/pages/flyout_menu.dart` | US-TOUR-004 |
| INV-TOUR-012 | Screen | List of tours with progress | `lib/features/app_tour/tour_hub_page.dart` | US-TOUR-004 |
| INV-TOUR-013 | Permission | Only tours of allowed modules | `lib/features/app_tour/app_tour.dart` | US-TOUR-004 |
| INV-TOUR-014 | Setting | Seen marks, saved on the device for each login | `lib/features/app_tour/app_tour.dart` | US-TOUR-004 |
| INV-TOUR-015 | Dialog | Hint "New Here?" on the first visit | `lib/features/app_tour/tour_welcome.dart` | US-TOUR-005 |
| INV-TOUR-016 | Business rule | Hints only after Start Tour, once for each module, for 9 seconds | `lib/features/app_tour/app_tour.dart` | US-TOUR-005 |
| INV-TOUR-017 | Button | Next unseen tour on the last step (removed 2026-12-30) | `lib/features/app_tour/tour_player.dart` | US-TOUR-006 |
| INV-TOUR-018 | Button | "?" in the heading of a popup, drawer or page | `lib/features/app_tour/app_tour.dart` | US-TOUR-007 |
| INV-TOUR-019 | Button | Round "?" beside a window without one in its heading | `lib/features/app_tour/tour_badge.dart` | US-TOUR-007 |
| INV-TOUR-020 | Business rule | Explanation of each field, choice, list and button of a window | `lib/features/app_tour/tour_guide.dart` | US-TOUR-007 |
| INV-TOUR-021 | Business rule | No "?" on lists of choices and progress windows | `lib/features/app_tour/tour_badge.dart` | US-TOUR-007 |
| INV-TOUR-022 | Business rule | Tour opens a drawer or popup, explains it and closes it | `lib/features/app_tour/tour_player.dart` | US-TOUR-008 |
| INV-TOUR-023 | Button | Skip This Part | `lib/features/app_tour/tour_player.dart` | US-TOUR-008 |
| INV-TOUR-024 | Business rule | Also On This Page | `lib/features/app_tour/tour_player.dart` | US-TOUR-008 |
| INV-TOUR-025 | Business rule | Tour presses only marked buttons, none that saves, sends, prints or makes a file | `lib/features/app_tour/tour_catalog.dart` | US-TOUR-008 |
| INV-TOUR-026 | Menu | Show Tour Of This Page in the three-dot menu of the phone tabs | `lib/common_widgets/action_menu.dart` | US-TOUR-003 |
| INV-TOUR-027 | Business rule | Module tours leave out the menus, Back and Close | `lib/features/app_tour/tour_guide.dart` | US-TOUR-008 |
| INV-TOUR-028 | Business rule | Step "The Table" in ten tours on web, Windows and macOS | `lib/features/app_tour/tour_catalog.dart` | US-TOUR-002 |
| INV-TOUR-029 | Business rule | Step "Customer Is Back?" in the tour of Invoices | `lib/features/app_tour/tour_catalog.dart` | US-TOUR-002 |
| INV-TOUR-030 | Business rule | Steps "Cash Or UPI?" and "Wrong Payment Type?" in the tour of Invoices | `lib/features/app_tour/tour_catalog.dart` | US-TOUR-002 |
