# Sync (SYNC)

Coverage: partial. Only when the app sends and gets changes while it is open is described here. The full download after sign-in, how each kind of record is sent and merged, removing records deleted on another device, the database on the device and the server access rules are not written yet.

These records are kept in step: customers, customer transactions, suppliers, supplier transactions, companies, products, purchases, purchase batches, bills, orders, expenses and salary slips. Each kind syncs on its own.

### US-SYNC-001: Send a saved change to the server
Status: Implemented

As a shop owner or employee, I want what I save to reach the server by itself, so that my other devices show it and it is safe.

Acceptance criteria:
- Success: Given an internet connection, when I save a record, then it is sent in the background about half a second later. I can go on working.
- Success (one save, one sync): Given I saved one record, when it has been sent, then no further sync follows from it on this device.
- Success (edit during a sync): Given a sync of the same kind of record is running, when I save another one, then it is sent about 0.3 seconds after that sync ends.
- Success (others keep failing): Given older records of the same kind cannot be sent, when I save or correct a record, then it is sent at once and does not wait for their next try. This also holds within 1 second after a sync.
- Success (new customer or supplier): Given a new customer or supplier with ledger entries, when the customer or supplier has been sent, then the entries follow directly.
- Validation: None in code.
- Errors: Given the record cannot be sent, when the sync ends, then it stays saved on the device and is tried again (US-SYNC-002). If the server already had it, it can be created twice (see Q-073).
- Empty states: Given nothing waits to be sent, when a record on the device changes because of the sync itself, then no sync is started.
- Permissions: Given an employee, then the changes go to the shop owner's data. Salary slips are synced only for the shop owner.

Business rules:
- What a sync writes on the device itself, such as downloaded records or the mark "sent", is never a reason for a new sync.
- A new or edited record is recognised by its content, not by the number of waiting records.
- A ledger entry is sent only when its customer or supplier is on the server.
- Bills have one more reason: when another part of the app asks for a sync of the bills while one is running, one more follows directly after it.
- After records were sent, the other devices get a signal about 0.4 seconds later (US-SYNC-003).

Source: `lib/core/services/live_sync_service.dart` (`LiveSyncService._attachLocalWatcher`, `_attachServiceListener`, `_buildEntities`, `_pushWaiting`, `_LiveEntity._waitingRows`), `lib/core/services/live_sync_runner.dart` (`LiveSyncRunner.waiting`, `onSynced`, `onLocalWrite`, `pushIfPending`, `_afterSync`), `lib/core/services/live_sync_policy.dart` (`LiveSyncPolicy.localPushDebounce`, `repeatDelay`), `lib/features/employee/data/services/salary_slip_sync_service.dart` (`SalarySlipSyncService.syncNow`), `lib/features/billing/data/services/bill_sync_service.dart` (`BillSyncService.syncNow`)

Inventory IDs: INV-SYNC-001, INV-SYNC-002, INV-SYNC-008

### US-SYNC-002: Try again when a change could not be sent
Status: Implemented

As a shop owner or employee, I want unsent changes to be tried again by themselves, so that nothing is lost after a bad connection.

Acceptance criteria:
- Success: Given a record that could not be sent, when the sync ends, then it is tried again after 2, 5, 15, 30, 60 and 120 seconds, and then every 300 seconds. It is never given up while the app is open.
- Success (network back): Given waiting records, when the internet connection returns, then they are sent at once.
- Success (app back): Given waiting records, when I return to the app, then they are sent at once.
- Success (new save): Given waiting records, when I save or correct something of the same kind, then all of them are tried after about half a second.
- Validation: None in code.
- Errors: Given the device has no connection at all, when a retry is due, then nothing is sent and the next try is when the connection returns, the app is opened again or something is saved.
- Empty states: Given nothing waits, when the connection returns, then nothing is sent for this reason.
- Permissions: None in code.

Business rules:
- When all records have been sent, or a new one is waiting, the waiting times start again at 2 seconds.

Source: `lib/core/services/live_sync_policy.dart` (`LiveSyncPolicy.pushRetryDelay`), `lib/core/services/live_sync_runner.dart` (`LiveSyncRunner._afterSync`, `retryNow`), `lib/core/services/live_sync_service.dart` (`LiveSyncService._retryPendingPushes`, `_onConnectivity`, `didChangeAppLifecycleState`), `lib/features/supplier/data/services/supplier_sync_service.dart` (`SupplierSyncService.syncNow`), `lib/features/company/data/services/company_sync_service.dart` (`CompanySyncService.syncNow`)

Inventory IDs: INV-SYNC-003, INV-SYNC-004

### US-SYNC-003: Get changes made on another device
Status: Implemented

As a shop owner or employee, I want to see what was saved on another device, so that everyone in the shop works with the same data.

Acceptance criteria:
- Success: Given the app is open here, when another device has sent changes, then this device gets a signal and downloads the changed kinds of records that the open pages use.
- Success (signal during a sync): Given a sync of that kind is running, when the signal comes, then one more sync follows about 0.3 seconds after it.
- Success (open a page): Given I open a page, switch a tab or return to the app, then its records are downloaded, unless that was done a short while ago. If a sync is already running, no second one follows.
- Validation: None in code.
- Errors: Given the download fails, then the records on the device stay as they are and no message comes from this part.
- Empty states: Given the signal is about records that no open page uses, then nothing is downloaded until such a page is opened.
- Permissions: Given an employee, then the signal and records of the shop owner's data are used.

Business rules:
- A device sends the signal only after it sent own changes, never after a download. This now also holds for salary slips.
- A device ignores its own signal.
- Shortest time between two downloads: 30 seconds for opening a page, 25 seconds for switching a tab. After returning to the app or getting the connection back it is 90 seconds per kind of record, and at most one such round in 120 seconds.

Source: `lib/core/services/live_sync_service.dart` (`LiveSyncService._onClockSnapshot`, `watchScreen`, `refreshNow`, `_softRefreshWave`), `lib/core/services/live_sync_runner.dart` (`LiveSyncRunner.requestSync`), `lib/core/services/sync_signal_service.dart` (`SyncSignalService.bump`), `lib/core/services/sync_signal_policy.dart` (`SyncSignalPolicy.shouldPullCollections`, `entitiesToRefresh`), `lib/core/services/live_sync_policy.dart` (`LiveSyncPolicy`), `lib/features/employee/data/services/salary_slip_sync_service.dart` (`SalarySlipSyncService.syncNow`)

Inventory IDs: INV-SYNC-005, INV-SYNC-006, INV-SYNC-007

### US-SYNC-004: Keep an edit made while the record is being sent
Status: Implemented

As a shop owner or employee, I want a change I make while a record is being sent to reach the server too, so that no device keeps an old version.

Acceptance criteria:
- Success: Given a record is being sent, when I edit it before the sending ends, then it stays waiting and is sent again with my edit.
- Success (bill): Given a new bill is being sent, when a payment is saved on it meanwhile, then the bill is sent again with the payment.
- Success (delete): Given a record that is already on the server is being sent, when I delete it meanwhile, then it stays marked as deleted. See US-SYNC-005 for when the delete is sent.
- Validation: None in code.
- Errors: Given the second sending fails, then the record is tried again (US-SYNC-002).
- Empty states: Given nothing was changed meanwhile, when the sending ends, then the record is marked as sent.
- Permissions: None in code.

Business rules:
- The record on the device is compared with what was sent. The time of the last change alone does not count as an edit.
- This holds for bills, companies, customers, suppliers, products, purchases, purchase batches, orders, expenses and salary slips. For customer and supplier ledger entries only a delete is kept.

Source: `lib/core/services/sync_sent_check.dart` (`sameContentAsSent`), `lib/features/billing/offline/controllers/bill_offline_controller.dart` (`BillOfflineController.markAsSynced`), `lib/features/product/offline/controllers/product_offline_controller.dart` (`ProductOfflineController.markAsSynced`), `lib/features/customer/offline/controllers/customer_offline_controller.dart` (`CustomerOfflineController.markAsSynced`, `updateWithServerResponse`), `lib/features/event_order/data/services/event_order_sync_service.dart` (`EventOrderSyncService._pushLocalChanges`), `lib/features/customer/offline/controllers/customer_transaction_offline_controller.dart` (`CustomerTransactionOfflineController.updateWithServerResponse`), `lib/features/supplier/offline/controllers/supplier_transaction_offline_controller.dart` (`SupplierTransactionOfflineController.updateWithServerResponse`)

Inventory IDs: INV-SYNC-009

### US-SYNC-005: Send a delete to the server
Status: Implemented

As a shop owner or employee, I want a record I deleted to be deleted on the server too, so that it does not come back.

Acceptance criteria:
- Success: Given a record that is on the server, when I delete it, then it is hidden at once, deleted on the server and only then removed from the device.
- Success (never sent): Given a record that was never sent, when I delete it, then it is hidden at once and removed from the device by the next sync, without a request to the server.
- Success (first sending): Given a new record is being sent for the first time, when I delete it before the sending ends, then the next sync deletes it on the server too.
- Validation: None in code.
- Errors: Given the delete does not reach the server, when the sync ends, then the record stays marked as deleted and the delete is tried again (US-SYNC-002).
- Empty states: None in code.
- Permissions: None in code.

Business rules:
- This holds for bills, companies, customers, suppliers, products, purchases, orders, expenses, salary slips and customer ledger entries. The sync treats deleted supplier ledger entries the same way.
- Without a connection a deleted record stays hidden on the device until the next sync.
- If the server already has a new record but the device could not store its server number, the delete is not sent for it (see Q-073).

Source: `lib/features/product/offline/controllers/product_offline_controller.dart` (`ProductOfflineController.deleteProduct`, `clearDeletedRecords`), `lib/features/product/data/services/product_sync_service.dart` (`ProductSyncService`), `lib/features/event_order/offline/controllers/event_order_offline_controller.dart` (`EventOrderOfflineController.deleteEventOrder`, `purgeDeletedRecords`), `lib/features/event_order/data/services/event_order_sync_service.dart` (`EventOrderSyncService._pushLocalChanges`), `lib/features/billing/offline/controllers/bill_offline_controller.dart` (`BillOfflineController.removeAfterServerDelete`), `lib/features/customer/offline/controllers/customer_offline_controller.dart` (`CustomerOfflineController.deleteCustomer`), `lib/features/customer/data/services/customer_transaction_sync_service.dart` (`CustomerTransactionSyncService._pushLocalChanges`), `lib/features/supplier/data/services/supplier_transaction_sync_service.dart` (`SupplierTransactionSyncService._pushLocalChanges`), `lib/features/supplier/offline/controllers/supplier_offline_controller.dart` (`SupplierOfflineController.deleteSupplier`), `lib/features/company/offline/controllers/company_offline_controller.dart` (`CompanyOfflineController.deleteCompany`), `lib/features/expense/offline/controllers/expense_offline_controller.dart` (`ExpenseOfflineController.deleteExpense`), `lib/features/employee/offline/controllers/salary_slip_offline_controller.dart` (`SalarySlipOfflineController.softDelete`), `lib/features/inventory_management/offline/controllers/purchase_offline_controller.dart` (`PurchaseOfflineController.deletePurchase`)

Inventory IDs: INV-SYNC-010, INV-SYNC-011
