# Customer (CUST)

Coverage: partial. Only how orders and returned advances are named on the customer pages, and how the balance is recalculated after a download or on opening a customer, are described here. Adding and changing customers, the rest of the ledger, receiving payments and the pending report are not written yet.

### US-CUST-001: See orders and returned advances of a customer
Status: Implemented

As a shop owner or employee with access to Customers, I want the orders and returned advances of a customer named clearly, so that I can explain the ledger to the customer.

Acceptance criteria:
- Success (orders): Given a customer with orders, when I open the customer, then each one is marked "Order", also when it was saved as an event by an older version.
- Success (returned advance): Given an advance that was returned when an order was cancelled, when I look at the customer's transactions, then the text starts with "Order cancel advance refund".
- Success (older entry): Given an entry that an older version saved as "Event cancel advance refund", when I look at it, then it is shown as "Order cancel advance refund". The saved entry is not changed.
- Success (pending): Given a customer who owes money for bills and orders, when I receive a payment, then the pending line shows both parts as "invoices" and "orders".
- Success (report): Given a customer with open orders, when I make the pending report, then they are listed under "Pending orders".
- Validation: None in code.
- Errors: None in code for these texts.
- Empty states: Given a customer without orders, when I open the orders list of that customer, then "No Orders Yet" is shown.
- Permissions: Given an employee without the Customers module, when they use the app, then the customer pages are not offered.

Business rules:
- Only the start of the text is replaced, and only when it begins exactly with "Event cancel advance refund".
- Amounts and balances are the same as before. A returned advance lowers what the customer owes (US-EVNT-006).

Source: `lib/features/customer/presentation/pages/customer_details_page.dart` (`CustomerDetailsPage`), `lib/features/customer/presentation/pages/customer_transactions_page.dart` (`CustomerTransactionsPage`, `_ReceivePaymentSheetState._pendingLine`), `lib/features/customer/presentation/pages/customer_finance_page.dart` (`CustomerFinancePage`), `lib/features/customer/data/services/customer_pending_report_service.dart` (`CustomerPendingReportService`), `lib/features/event_order/domain/utils/event_order_cancel_math.dart` (`EventOrderCancelMath.refundLabel`)

Inventory IDs: INV-CUST-001, INV-CUST-002

### US-CUST-002: Keep the balance of a customer equal to the ledger
Status: Implemented

As the system, I want to recalculate what a customer owes from the ledger, so that the balance is right on every device without sending unchanged customers again.

Acceptance criteria:
- Success (download): Given ledger entries of a customer are downloaded, when they change the balance, then the new balance is saved and the customer is sent to the server.
- Success (nothing changed): Given the same entries are downloaded again, when the balance is already right, then the customer is not changed and not sent.
- Success (open): Given a wrong balance on the device, when I open the ledger or finance page of the customer, then it is corrected and sent. A right balance is left alone.
- Validation: None in code.
- Errors: Given the recalculation fails, then no message is shown and the page shows the data on the device.
- Empty states: Given a customer who is not on the device, then nothing happens.
- Permissions: None in code for this step.

Business rules:
- Balance = bills - payments - returned bills + adjustments (an adjustment can be negative). Open orders are not in it.
- A difference below 0.0001 counts as unchanged.
- When a bill of the customer is deleted on this device, the customer is always sent after the recalculation.

Source: `lib/features/customer/offline/controllers/customer_transaction_offline_controller.dart` (`CustomerTransactionOfflineController.recomputeCustomerPending`, `repairAndRecomputePending`, `importFromServer`), `lib/features/customer/presentation/pages/customer_transactions_page.dart` (`CustomerTransactionsPage`), `lib/features/customer/presentation/pages/customer_finance_page.dart` (`CustomerFinancePage`), `lib/features/billing/offline/controllers/bill_offline_controller.dart` (`BillOfflineController`)

Inventory IDs: INV-CUST-003
