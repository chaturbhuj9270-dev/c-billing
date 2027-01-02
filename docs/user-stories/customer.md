# Customer (CUST)

Coverage: partial. Only how orders and returned advances are named on the customer pages, how the balance and the bills are recalculated after a download or on opening a customer, how ledger entries find their bill, which payments count as received, opening the pending report, looking for missing ledger entries, the WhatsApp reminders for pending amounts, the customer table with its filters on web and desktop, and the payment type of a customer payment are described here. Adding and changing customers, the rest of the ledger, receiving payments and the whole content of the pending report are not written yet.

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
- Success (bills): Given a bill was saved with a wrong paid or pending amount, for example a fully returned bill that became due again, when the customer is opened or ledger entries are downloaded, then the bill is corrected from the ledger.
- Validation: None in code.
- Errors: Given the recalculation fails, then no message is shown and the page shows the data on the device.
- Empty states: Given a customer who is not on the device, then nothing happens.
- Permissions: None in code for this step.

Business rules:
- Balance = bills - payments - returned bills + adjustments (an adjustment can be negative). Open orders are not in it.
- After a return, a bill can only be due for its total minus the returned goods. The value of returned goods is described in US-BILL-034.
- If the ledger has more payments for a bill than the paid and pending amounts saved on it, the total of the bill is used instead of the saved amounts.
- Payments that name no bill are applied to the oldest bills first. A bill without any entry in the ledger keeps its saved amounts, unless both are 0.
- If the ledger has payments for a bill that is not found on the device, a returned bill without its own payment entry keeps its saved paid amount.
- A difference below 0.0001 counts as unchanged. For the amounts of a bill it is 0.05.
- When a bill of the customer is deleted on this device, the customer is always sent after the recalculation.
- The recalculation after a download does not run while a bill is being saved on the Billing page (US-SYNC-006).

Source: `lib/features/customer/offline/controllers/customer_transaction_offline_controller.dart` (`CustomerTransactionOfflineController.recomputeCustomerPending`, `repairAndRecomputePending`, `reconcileBillBalancesFromLedger`, `importFromServer`), `lib/features/customer/presentation/pages/customer_transactions_page.dart` (`CustomerTransactionsPage`), `lib/features/customer/presentation/pages/customer_finance_page.dart` (`CustomerFinancePage`), `lib/features/billing/offline/controllers/bill_offline_controller.dart` (`BillOfflineController`)

Inventory IDs: INV-CUST-003, INV-CUST-030

### US-CUST-003: Send WhatsApp reminders to chosen customers
Status: Implemented

As a shop owner or employee with the Customers module, I want to send a reminder to many customers who owe money at once, so that I do not have to press Send in each WhatsApp chat.

Acceptance criteria:
- Success (open): Given the Customers page, when I tap "WhatsApp reminders", then a page opens with the customers who owe money, highest amount first. The top shows how many messages are left this month.
- Success (choose): Given the list, when I tap customers or "Select all", then they are selected, up to 200. The button at the bottom shows the number and the total amount.
- Success (confirm): Given selected customers, when I tap "Send to" with the number, then a sheet shows the count, the total and the message for the first customer. Nothing is sent before I confirm there.
- Success (sent): Given I confirmed, when all were sent, then "... reminders sent" is shown and the selection is cleared.
- Success (some left out): Given some customers got no reminder, when the sending ends, then a list shows their names under each reason.
- Validation: Given a customer without a valid Indian mobile number, or one who is not synced, then the customer is shown but cannot be selected.
- Validation: Given a selected customer without a saved agreement, when I confirm, then I must first tick that they agreed (US-CUST-004). If saving that fails, nothing is sent.
- Errors: Given the time is outside 9 AM to 8 PM in India, or the shop name or phone is missing in Shop Details, when I send, then a message says so and nothing is sent.
- Errors: Given no answer comes back, when I sent, then the app says that some may have been sent and to check History. It does not send again by itself.
- Errors: Given the page cannot be loaded the first time, then the reason is shown with "Retry": not started yet, no internet, no access or could not load. Nothing is kept to send later.
- Empty states: Given nobody owes money, then "No customer has a pending amount" is shown. A search without a match says that nothing was found.
- Permissions: Given an inactive employee, an employee without the Customers module or a shop without paid access, when the page asks the server, then it is refused.

Business rules:
- Owing money means more than 0.009. The amount is the balance plus what is open on orders that are not cancelled and not turned into a bill, as on the Customers page.
- The server works out the amount again from its own data. If it differs by more than 0.009 from the amount on the screen, the customer gets no reminder ("Amount not synced yet"). The same happens when an open order with an amount due is linked only to a customer number of one phone and has the same mobile number.
- One reminder per customer and day in India. After a message that WhatsApp refused, another one is allowed the same day. After an unclear answer it is not.
- The limit is per customer record of one shop, not per mobile number (see Q-075).
- A valid number has 10 digits, starts with 6 to 9 and may have 0, 91 or 0091 in front.
- The reminder goes to the number last saved in the app. A number that only an older record has is used when there is no other.
- When WhatsApp reports a problem that affects every message, such as the token, payment or text, the rest is not sent ("WhatsApp service problem").
- The message is in the language of the app: Hindi, Marathi or otherwise English. It holds the customer name, shop name, amount, date and shop phone.
- An unclear answer counts as sent in the result, and is "Not confirmed" in History.
- The row on the Customers page is hidden when there is little height, for example while the keyboard is open.
- Balances, payments, bills, orders and stock are only read.

Source: `lib/features/customer/presentation/pages/whatsapp_reminders_page.dart` (`WhatsAppRemindersEntry`, `WhatsAppRemindersPage`, `_WhatsAppRemindersPageState._confirmAndSend`, `_showResult`, `_ConfirmSheet`), `lib/features/customer/presentation/pages/enhanced_customer_page.dart` (`EnhancedCustomerPage`), `lib/features/customer/data/services/whatsapp_reminder_service.dart` (`WhatsAppReminderService.send`, `mobile`, `problemOf`), `functions/whatsapp.js` (`sendNow`, `sendForShop`, `authorize`, `claim`, `sendToMeta`), `functions/whatsapp_rules.js` (`planReminder`, `orderDues`, `normalizePhone`, `withinSendingHours`, `templateMessage`)

Inventory IDs: INV-CUST-004, INV-CUST-005, INV-CUST-006, INV-CUST-007, INV-CUST-008, INV-CUST-009, INV-CUST-010, INV-CUST-011, INV-CUST-012, INV-CUST-013

### US-CUST-004: Record that a customer agreed to WhatsApp reminders
Status: Implemented

As a shop owner or employee with the Customers module, I want to record once that a customer agreed, so that only people who agreed get messages.

Acceptance criteria:
- Success (while sending): Given selected customers without an agreement, when I tick the box in the confirm sheet and send, then the agreement is saved first.
- Success (without sending): Given such customers are selected, when I tap "Save agreement" and confirm, then they are shown as "Agreed" and nothing is sent.
- Success (take back): Given a customer shown as "Agreed", when I tap the stop button and confirm, then the agreement is removed and no reminder is sent until I confirm it again.
- Validation: Given the mobile number of a customer changed, then the customer is shown as "Agreement needed" again.
- Errors: Given saving fails, then "Could not save. Please try again." or the reason is shown.
- Empty states: Given all selected customers agreed, then "Save agreement" is not shown.
- Permissions: Same as US-CUST-003.

Business rules:
- The agreement is stored on the server for the customer and the mobile number the server has at that moment, chosen as in US-CUST-003. It is shared by all devices of the shop.
- The privacy page in the project says which data goes to WhatsApp (Meta), that the customer must agree first and that STOP ends the reminders.

Source: `lib/features/customer/presentation/pages/whatsapp_reminders_page.dart` (`_WhatsAppRemindersPageState._saveAgreement`, `_removeAgreement`, `_changeAgreement`, `_agreed`), `lib/features/customer/data/services/whatsapp_reminder_service.dart` (`WhatsAppReminderService.save`), `functions/whatsapp.js` (`saveSettings`), `hosting/public/privacy.html`

Inventory IDs: INV-CUST-014, INV-CUST-015, INV-CUST-016, INV-CUST-017

### US-CUST-005: Send WhatsApp reminders on a schedule
Status: Implemented

As a shop owner, I want reminders to go out every week or month by themselves, so that I do not have to think of them.

Acceptance criteria:
- Success (set): Given the reminders page, when I turn on "Send automatically", choose the day, time, minimum amount and language and save, then the schedule is on and shown in short.
- Success (run): Given a schedule, when its time comes, then every customer who agreed and owes at least the minimum gets a reminder, without the app being open.
- Success (turn off): Given a schedule, when I turn the switch off, then nothing more is sent by itself. The settings are kept.
- Success (last run): Given reminders were sent before, by hand or by the schedule, then the card shows the last date and how many were sent and not sent.
- Validation: Given a value outside the allowed ones reaches the server, then the schedule is refused.
- Errors: Given the shop name or phone is missing, a run is more than a day late or the shop has no paid access, when the time comes, then nothing is sent and the next date is planned.
- Errors: Given the daily limit of all shops is used up, when a run is not finished, then it goes on the next day with the customers who are left, unless the next planned run comes first.
- Empty states: Given no schedule is on, then "Off. Weekly or monthly, to customers who agreed." is shown.
- Permissions: Given an employee, then the schedule is not shown, and the server refuses to change it.

Business rules:
- Off by default. Choices: Monday to Sunday or date 1 to 28, at a full hour from 9 AM to 7 PM in India. First suggestion: every week, Monday, 10 AM, no minimum, language of the app.
- The server looks for due shops at 5 minutes past each hour from 9 AM to 7 PM.
- The minimum amount counts only for the schedule, not for sending by hand.
- The amount comes from the data on the server. A payment that is not synced yet is not counted. The sheet tells the owner to keep the app online.
- The other rules of US-CUST-003 also apply, but there is no amount on a screen to compare with.
- When the monthly limit is reached during a run, the remaining customers are left out of that run.

Source: `lib/features/customer/presentation/pages/whatsapp_reminders_page.dart` (`_ScheduleSheet`, `_WhatsAppRemindersPageState._scheduleCard`, `_editSchedule`, `_saveSchedule`), `lib/features/customer/data/services/whatsapp_reminder_service.dart` (`ReminderSchedule`), `functions/whatsapp.js` (`runSchedules`, `saveSettings`, `runReminderSchedules`), `functions/whatsapp_rules.js` (`parseSchedule`, `nextRunAt`)

Inventory IDs: INV-CUST-018, INV-CUST-019, INV-CUST-020

### US-CUST-006: See what happened to the WhatsApp reminders
Status: Implemented

As a shop owner or employee with the Customers module, I want to see if reminders arrived, so that I know whom to call.

Acceptance criteria:
- Success: Given reminders were sent, when I open "History", then the last 100 are shown, newest first, with name, date, time, amount and state.
- Success (update): Given WhatsApp reports that a message was delivered or read, when I load the page again, then the new state is shown.
- Validation: None in code.
- Errors: Given WhatsApp reports later that a message failed, then it is shown as "Failed" and the message is given back to the monthly count.
- Empty states: Given no reminder was sent, then "No reminders sent yet" is shown.
- Permissions: Same as US-CUST-003.

Business rules:
- States: "Sending", "Sent", "Delivered", "Read", "Failed" and "Not confirmed". A later state is never replaced by an earlier one, and a delivered or read message does not become failed.
- Reminders of the schedule and those sent by hand are in the same list. Only calls signed by WhatsApp (Meta) can report a state.
- The app cannot read or write this data directly, only through the server.

Source: `lib/features/customer/presentation/pages/whatsapp_reminders_page.dart` (`_WhatsAppRemindersPageState._history`), `lib/features/customer/data/services/whatsapp_reminder_service.dart` (`WhatsAppReminderService.status`), `functions/whatsapp.js` (`status`, `handleWebhook`, `whatsappWebhook`), `functions/whatsapp_rules.js` (`nextStatus`, `parseWebhook`, `validSignature`), `firestore.rules`

Inventory IDs: INV-CUST-021, INV-CUST-022, INV-CUST-023, INV-CUST-024

### US-CUST-007: Stop WhatsApp reminders after a STOP reply
Status: Implemented

As the system, I want to block a number that answers STOP, so that this person gets no more reminders.

Acceptance criteria:
- Success: Given a person got a reminder, when they answer STOP, then their number is blocked for all shops.
- Success (next time): Given a blocked number, when a shop sends to it, then nothing is sent and the reason is "Customer replied STOP".
- Validation: Given the answer holds more than the stop word, such as a sentence, then it is not treated as STOP.
- Errors: None in code.
- Empty states: None in code.
- Permissions: Given a shop confirms the agreement again, then the number stays blocked. Nothing in the app removes the block (see Q-074).

Business rules:
- Stop words: stop, unsubscribe, cancel, and Hindi and Marathi words for it. Capital letters and simple punctuation do not matter.

Source: `functions/whatsapp.js` (`handleWebhook`, `sendForShop`), `functions/whatsapp_rules.js` (`isStop`, `parseWebhook`)

Inventory IDs: INV-CUST-025

### US-CUST-008: Control WhatsApp reminders for all shops
Status: Implemented

As a platform admin, I want to switch the reminders on and limit them, so that costs stay under control.

Acceptance criteria:
- Success (switch on): Given the setting is on and has a WhatsApp phone number ID, when shops open the page, then they can send.
- Success (monthly limit): Given a shop has used its messages of the month, then it cannot send more until the next month. Customers above the limit are left out with "Monthly limit reached".
- Success (daily limit): Given all shops together have used the messages of the day, when a shop sends, then the rest is left out with "Daily limit reached, try tomorrow".
- Success (higher price): Given WhatsApp (Meta) treats the text as marketing, when it reports this, then sending stops for all shops and the page says "WhatsApp reminders are paused".
- Validation: Given a limit is not a whole number of 0 or more, then the default is used.
- Errors: Given the setting is missing or off, when shops open the page, then "WhatsApp reminders are not started yet" is shown and sending is not possible. Agreements and the schedule can still be saved.
- Empty states: None in code.
- Permissions: Given an app user, then the setting cannot be changed from the app. There is no page for it; it is changed directly on the server.

Business rules:
- Defaults: 500 messages per shop and month, 250 per day for all shops. Days and months follow the time in India.
- Refused messages are given back to both counts. A message that fails later is given back only to the month.
- The pause for marketing does not happen when the setting allows marketing prices.

Source: `functions/whatsapp.js` (`loadConfig`, `reserve`, `giveBack`, `handleWebhook`, `createFunctions`), `functions/index.js`, `lib/features/customer/presentation/pages/whatsapp_reminders_page.dart` (`_WhatsAppRemindersPageState._customersTab`, `_bottomBar`), `firestore.rules`

Inventory IDs: INV-CUST-026, INV-CUST-027, INV-CUST-028

### US-CUST-009: Keep ledger entries with their bill after a new sign-in
Status: Implemented

As the system, I want payments and returns to find their bill also when the bill has a new number on the device, so that a paid bill does not become due again.

Acceptance criteria:
- Success: Given an entry with the old device number of a bill, such as "local_5", when the bill has another number after a new sign-in or on another device, then the entry still counts for that bill.
- Success (number used again): Given another bill of the customer now has the number 5, when the balance is calculated, then the old entry does not count for this other bill.
- Success (opening the bill): Given the ledger of a customer, when an entry belongs to a bill on the device, then it is linked to that bill.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given no bill fits, then the entry counts for no bill. The balance of the customer does not change, because it is the sum of all entries.
- Permissions: None in code for this step.

Business rules:
- A bill number from the cloud is unique and is used first.
- For a device number, the "bill created" entry with the same number decides: the bill must have the same total (0.05 allowed) and be created within 10 minutes of that entry. The nearest one is taken.
- If the total was changed later, the bill with that number is taken when the time still fits. Without a "bill created" entry, the bill with that number is taken.
- The saved entries themselves are not changed (see Q-093).

Source: `lib/features/customer/offline/utils/bill_ledger_links.dart` (`BillLedgerLinks.billFor`), `lib/features/customer/offline/controllers/customer_transaction_offline_controller.dart` (`CustomerTransactionOfflineController.reconcileBillBalancesFromLedger`, `cashRefundForBill`, `_ledgerRowsOfBill`), `lib/features/customer/presentation/pages/customer_transactions_page.dart` (`CustomerTransactionsPage`)

Inventory IDs: INV-CUST-029

### US-CUST-010: See what was received from a customer without return credit
Status: Implemented

As a shop owner or employee, I want only new money in the received total of a customer, so that a replacement of products does not count the same money twice.

Acceptance criteria:
- Success: Given the ledger of a customer, when it is shown, then "Received" is the sum of the payments in the chosen period, without return credits (US-BILL-036).
- Success (ledger): Given a return credit, when I look at the ledger, then it is still listed as a payment and lowers the balance.
- Validation: None in code.
- Errors: None in code for this calculation.
- Empty states: Given no payments, then the total is 0.
- Permissions: None in code for this calculation.

Business rules:
- The credit is recognised by the start of its text, "Return credit from ".

Source: `lib/features/customer/presentation/pages/customer_transactions_page.dart` (`CustomerTransactionsPage`), `lib/features/billing/domain/utils/bill_replacement.dart` (`BillReplacement.isCreditRow`)

Inventory IDs: INV-CUST-031

### US-CUST-011: Open the pending report of a customer without waiting
Status: Implemented

As a shop owner or employee with access to Customers, I want the report of what a customer owes to open at once, so that I can print or send it while the customer is waiting.

Acceptance criteria:
- Success: Given a customer with a pending amount, when I tap "Pending report" on the customer card, then the preview page opens at once with the name and the pending amount, and the statement appears when it is made. The Customers page shows no loader.
- Success (slow): Given the statement is not shown after 600 milliseconds, then a small progress circle is shown until it appears.
- Success (new installation): Given the shop details are not on this device yet, when I open the report, then it is shown without them after a short wait and drawn again when they arrive (US-PRNT-006).
- Success (send): Given the check of the shop details is still running, when I tap Print, Share or WhatsApp, then that waits for it. The WhatsApp message has the pending amount and the shop name, and the same text is in the PDF.
- Validation: Given the report is already open, when I tap the button again, then the second tap is ignored.
- Errors: Given the statement cannot be made or takes longer than 90 seconds, then the preview shows "Unable to load preview", "Failed to generate PDF" with a short reason, and Retry.
- Empty states: Given a customer without a pending amount, then the button is not shown. Given a customer without a phone number, then the message is not prepared for a chat.
- Permissions: Same as US-CUST-001.

Business rules:
- The total is the pending amount shown on the customer card. The report changes nothing in the ledger.
- The PDF is titled "Pending Amount Statement". It shows the number of pending bills and orders, the total pending in a black box, the message, the open bills and orders with their amounts, and other amounts. At the end the payment QR stands next to TOTAL PENDING; without a UPI ID or with nothing to pay there is no QR.
- The page layout follows US-REPT-002. On web and desktop the preview fills the whole window, with Print, Download and WhatsApp at the top right (US-REPT-004).
- Reading the open bills and orders may take 8 seconds each. If it takes longer or fails, they are left out without a message, and their amount is in the row "Opening balance / adjustments" (see Q-101).
- The file is named "Pending_Report_<customer name>.pdf".

Source: `lib/features/customer/presentation/pages/enhanced_customer_page.dart` (`_EnhancedCustomerPageState._openPendingReport`), `lib/features/customer/data/services/customer_pending_report_source.dart` (`CustomerPendingReportSource.load`, `refreshed`, `message`), `lib/features/customer/data/services/customer_pending_report_service.dart` (`CustomerPendingReportService.load`, `buildPdf`), `lib/features/customer/presentation/widgets/customer_list_widget.dart` (`CustomerListWidget`), `lib/common_widgets/file_preview_page.dart` (`FilePreviewPage`)

Inventory IDs: INV-CUST-032, INV-CUST-033

### US-CUST-012: Look for missing entries when a customer's ledger is empty
Status: Implemented

As a shop owner or employee with access to Customers, I want the ledger to be looked up on the server when a customer shows no entries here, so that nothing is missing on a new device.

Acceptance criteria:
- Success: Given the ledger page of a customer without entries on this device, when I open it for the first time since the app started, then the ledger of the whole shop is downloaded once and the page shows what was found.
- Success (next customers): Given that was done, when I open another customer without entries, then it is not repeated until the app is restarted or the data on the device is cleared.
- Success (empty device): Given the device has no ledger entry of any customer, when I open such a page, then the whole ledger is always asked for.
- Validation: None in code.
- Errors: Given the download fails, then no message is shown and the page shows the data on the device. This attempt also counts as done.
- Empty states: Given the customer has no entries on the server either, then the ledger stays empty.
- Permissions: Same as the customer's ledger page.

Business rules:
- Before this check, the page asks for the changed records as usual (US-SYNC-009). Pulling the page down or tapping its refresh button runs the same steps, but always asks the server for the changed records.
- The balance is calculated from the ledger as before (US-CUST-002).

Source: `lib/features/customer/presentation/pages/customer_transactions_page.dart` (`_syncAndLoadTransactions`), `lib/features/customer/data/services/customer_transaction_sync_service.dart` (`CustomerTransactionSyncService.mayLoadFullLedger`, `forceFullRefresh`, `resetSyncState`)

Inventory IDs: INV-CUST-034

### US-CUST-013: See my customers in a table on a computer
Status: Implemented

As a shop owner or employee with access to Customers, I want my customers in a table on a computer, so that I see who owes money.

The rules of every table (sorting, pages, Compact, Columns) are in US-CORE-017, US-CORE-018 and US-CORE-020.

Acceptance criteria:
- Success: Given the Customers page in a wide window, when it opens, then each customer is a row with Customer, Phone, Address, Pending, Sync and Actions. The one added last is first.
- Success (total): Given the table, then the total of Pending is the same amount as "Pending Amount" above it.
- Success (collect): Given a customer who owes money, when I press "Collect" on the row, then the window to receive a payment opens. Beside it is the button for the pending report (US-CUST-011).
- Success (buttons): Given a row, then it has buttons for the wallet and the history and, with a phone number, for a call, an SMS and WhatsApp.
- Success (search): Given a text in the search, then customers stay with it in the first or last name or the phone number.
- Success (open): Given a row, when I press it, then the details open. A right-click or long press opens a menu to see the details or the balance, collect when something is pending, edit and delete.
- Validation: Given nothing is pending, then the row has no "Collect" and no pending report.
- Errors: None in code.
- Empty states: Given no customers, then "No customers yet" and "Create your first customer to get started" are shown. Given none matches, then "No results found" and "Try a different search" are shown.
- Permissions: Same as US-CUST-001.

Business rules:
- The total counts only amounts above 0. Money paid in advance by one customer does not lower it.
- On the birthday of a customer, "Birthday today" is by the name.
- Added On is hidden at first. Customer, Pending and Actions cannot be hidden.

Source: `lib/features/customer/presentation/widgets/customer_list_widget.dart` (`CustomerListWidget._buildTable`, `_filteredAndSortedCustomers`), `lib/features/customer/presentation/pages/enhanced_customer_page.dart` (`_EnhancedCustomerPageState.build`, `_showCustomerContextMenu`), `lib/features/customer/domain/customer_overview_pending.dart` (`sumCustomerOverviewPending`)

Inventory IDs: INV-CUST-035, INV-CUST-036, INV-CUST-037, INV-CUST-038

### US-CUST-014: Filter the customer table
Status: Implemented

As a shop owner or employee with access to Customers, I want to see only customers with a pending amount or those added in a period, so that I work through the right ones.

Acceptance criteria:
- Success (pending): Given the customer table (US-CUST-013), when I press "Pending Amount" in the bar, then only customers whose pending amount is not 0 are shown. Pressing it again shows all.
- Success (period): Given All, This Month, This Year, Last Year and Custom, when I choose one, then only customers added in that period are shown. Custom opens the calendar (US-CORE-013).
- Validation: None in code.
- Errors: None in code.
- Empty states: Given none matches, then "No results found" is shown.
- Permissions: Same as US-CUST-001.

Business rules:
- "Pending Amount" also shows customers who paid in advance, because their amount is below 0.
- It does not change the order of the table. The heading Pending sorts.
- A customer without a date of adding is hidden while a period is chosen.
- The number of customers above the table follows the search and the period, but not "Pending Amount".
- On phones and in narrower windows "Pending Amount" is a choice for sorting that hides customers with 0 too.

Source: `lib/features/customer/presentation/widgets/customer_filter_widget.dart` (`_CustomerFilterWidgetState._buildToolbar`, `customerDateFilterRange`, `customerCreatedInRange`), `lib/features/customer/presentation/pages/enhanced_customer_page.dart` (`_EnhancedCustomerPageState._buildFilters`), `lib/features/customer/presentation/widgets/customer_list_widget.dart` (`CustomerListWidget._filteredAndSortedCustomers`), `lib/features/customer/presentation/widgets/customer_summary_widget.dart` (`CustomerSummaryWidget._filteredCustomers`)

Inventory IDs: INV-CUST-039, INV-CUST-040

### US-CUST-015: Give bills the payment type of a customer payment
Status: Implemented

As a shop owner or employee with the Customers module, I want the bills paid by a customer payment to get its payment type, so that the invoices show how the money came in.

Acceptance criteria:
- Success: Given a customer with open bills, when I receive a payment by UPI on the customer page, then the bills it pays have the payment type UPI.
- Success (partly paid before): Given a bill partly paid in cash, when the rest is received by UPI, then the bill has the type UPI. Its first payment stays Cash in the ledger.
- Validation: None in code.
- Errors: None in code for this step.
- Empty states: Given the payment is saved without a type, then the bills keep theirs.
- Permissions: Same as receiving a payment.

Business rules:
- The oldest open bills are paid first. Each paid bill gets its own payment in the ledger.
- "Bank Transfer" is saved on the bill as Online transfer.
- Bills that were paid on the customer page before this change keep their old type. It can be corrected (US-BILL-053).

Source: `lib/features/customer/offline/controllers/customer_transaction_offline_controller.dart` (`CustomerTransactionOfflineController.addPaymentTransaction`, `_allocatePaymentToBillsAsTransactions`), `lib/features/customer/presentation/pages/customer_transactions_page.dart` (`CustomerTransactionsPage`), `lib/features/customer/presentation/pages/customer_details_page.dart` (`CustomerDetailsPage`)

Inventory IDs: INV-CUST-041

### US-CUST-016: See how a payment was made in the customer details
Status: Implemented

As a shop owner or employee with the Customers module, I want each payment to show its real type, so that an online payment does not look like cash.

Acceptance criteria:
- Success: Given a payment saved as "Online Transfer", "Bank Transfer" or "Online", when I open the customer details, then it shows "Online Transfer".
- Validation: None in code.
- Errors: Given a type the app does not know, then "Cash" is shown.
- Empty states: Given an entry without a type, then no type is shown.
- Permissions: Same as the customer page.

Business rules:
- Only the text is read in another way. The saved entry is not changed.

Source: `lib/features/customer/domain/entities/customer_transaction.dart` (`PaymentModeExtension.fromString`, `displayName`), `lib/features/customer/presentation/pages/customer_details_page.dart` (`_mapTransaction`)

Inventory IDs: INV-CUST-042
