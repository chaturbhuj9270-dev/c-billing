# Sync (SYNC)

Coverage: partial. Only when the app sends and gets changes while it is open, when a download is skipped, how missing records are found, which records are not downloaded twice at sign-in, working while records are being downloaded, and how a corrected payment type reaches other devices, are described here. The other parts of the full download after sign-in, how each kind of record is sent and merged, removing records deleted on another device, the database on the device and the server access rules are not written yet.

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
- After records were sent, the other devices get a signal about 0.4 seconds later (US-SYNC-003), also when the download that follows in the same sync fails. If the app closes before that, the signal is sent later (US-SYNC-010).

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
- Success (open a page): Given I open a page, switch a tab or return to the app, then its records are downloaded, unless that was done a short while ago or nothing changed since the last download (US-SYNC-009). If a sync is already running, no second one follows.
- Success (missed signals): Given this device missed several signals, when the next one comes, then every kind of record that changed meanwhile and that the open pages use is downloaded.
- Validation: None in code.
- Errors: Given the download fails, then the records on the device stay as they are and no message comes from this part.
- Empty states: Given the signal is about records that no open page uses, then nothing is downloaded until such a page is opened. One exception: a kind whose download was skipped less than 1 minute before is downloaded.
- Permissions: Given an employee, then the signal and records of the shop owner's data are used.

Business rules:
- A device sends the signal only after it sent own changes, never after a download. This now also holds for salary slips.
- A device ignores its own signal.
- The signal counts the changes of each kind of record separately.
- A new bill also signals the products, because sending it lowers their stock on the server. The device that sent the bill reads the products back at their next download.
- A customer who is on the server but not on this device is changed or deleted directly on the server. This gives a signal for the customers too.
- The bill list also syncs the bills each time it opens. The end of a sync is no reason for the next one (US-BILL-046).
- A downloaded record is shown at once in the open section. A hidden section shows it when it is opened again (US-CORE-015), and the dashboard follows its own rule (US-DASH-007).
- Shortest time between two downloads: 30 seconds for opening a page, 25 seconds for switching a tab. After returning to the app or getting the connection back it is 90 seconds per kind of record, and at most one such round in 120 seconds.

Source: `lib/core/services/live_sync_service.dart` (`LiveSyncService._onClockSnapshot`, `watchScreen`, `refreshNow`, `_softRefreshWave`), `lib/core/services/live_sync_runner.dart` (`LiveSyncRunner.requestSync`), `lib/core/services/sync_signal_service.dart` (`SyncSignalService.bump`), `lib/core/services/sync_signal_policy.dart` (`SyncSignalPolicy.shouldPullCollections`, `entitiesToRefresh`, `countersForWrite`), `lib/core/services/sync_pull_gate.dart` (`SyncPullGate.onServerClock`, `skippedRecently`), `lib/core/services/live_sync_policy.dart` (`LiveSyncPolicy`), `lib/features/employee/data/services/salary_slip_sync_service.dart` (`SalarySlipSyncService.syncNow`), `lib/features/billing/data/services/bill_sync_service.dart` (`BillSyncService._signalUpload`), `lib/features/customer/presentation/pages/enhanced_customer_page.dart` (`_EnhancedCustomerPageState._signalDirectWrite`)

Inventory IDs: INV-SYNC-005, INV-SYNC-006, INV-SYNC-007, INV-SYNC-019, INV-SYNC-020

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

### US-SYNC-006: Make a bill while the data is still being downloaded
Status: Implemented

As a shop owner or employee with billing access, I want to save and see my first bill right after signing in, so that a customer does not wait until all data of the shop is on the device.

Acceptance criteria:
- Success: Given the first download after sign-in is running, when I confirm the payment of a bill, then saving downloaded records pauses, the bill, the ledger entry and the payment are saved, and the pause ends before the preview opens.
- Success (preview): Given downloaded records are being saved, when the PDF of a bill or quotation is made for its preview, then saving them pauses until the PDF is ready.
- Success (screen): Given many records are being saved, when I tap or scroll, then the app keeps reacting.
- Success (stock): Given the first download, when products appear in Billing, then their stock was asked for first, so the bill reduces it.
- Success (stock changed meanwhile): Given a bill has just reduced the stock of a product, when an older version of that stock comes later in the same download, then the reduced stock stays.
- Validation: None in code.
- Errors: Given saving the bill fails, when the error is shown, then the download goes on.
- Errors (payment): Given the payment of the saved bill was not recorded, when the payment sheet opens again (US-BILL-004), then the download goes on while I choose.
- Errors (stock): Given the stock cannot be downloaded, then the products are downloaded anyway (see Q-115).
- Empty states: Given no products are on the device and no sync is running, when I open Billing, then stock and then products are downloaded in the background. If a sync is running, Billing starts no download of its own.
- Empty states (quotation): Given no products are on the device, when the product list of a quotation opens, then it waits for the download of stock and then products.
- Permissions: None in code.

Business rules:
- This holds for every download, not only the first one, and for customers, customer transactions, suppliers, supplier transactions, companies, products, purchases, purchase batches, bills, orders, expenses and salary slips.
- Records are saved in steps. After 8 milliseconds of work the screen gets a turn. A step ends after about 300 milliseconds. Only one step runs at a time.
- A bill or PDF waits for the running step, but at most 5 seconds. After that it goes on beside that step.
- The pause starts after the payment is chosen, never while the app waits for the user. For a replacement it also covers the return of the old products.
- Only saving a bill on the Billing page and making these PDFs pause the download. Other saves, such as a purchase, a return, an order or a payment on the ledger page, do not.
- Only saving on the device is paused. Records can still arrive from the server meanwhile.
- After the first step, a customer, supplier, company, product, purchase batch or supplier transaction that already exists is read again before it is replaced. If it was removed from the device meanwhile, it is skipped.
- In the first download the stock is downloaded once. Requests for it that come at the same time share that download. If nothing came or it failed, it is asked for once more.
- The balances of customers and suppliers are recalculated after their transactions, also in these steps and not while a bill is being saved.

Source: `lib/core/database/local_import.dart` (`LocalImport.rows`, `step`, `pause`, `first`), `lib/features/billing/presentation/pages/billing_page.dart` (`_BillingPageState._saveBill`, `_loadProducts`), `lib/core/printing/bill_pdf_source.dart` (`BillPdfSource._build`), `lib/core/services/sync_bootstrap.dart` (`SyncBootstrap.loadStockAndProducts`, `_runFullRefreshJobs`), `lib/features/inventory_management/data/services/purchase_batch_sync_service.dart` (`PurchaseBatchSyncService.forceFullSync`, `_runFullSync`), `lib/features/quotation/presentation/widgets/quotation_products_panel.dart` (`_QuotationProductsPanelState._loadProducts`), `lib/features/inventory_management/offline/controllers/purchase_batch_offline_controller.dart` (`PurchaseBatchOfflineController.importFromServer`), `lib/features/product/offline/controllers/product_offline_controller.dart` (`ProductOfflineController.importFromServer`), `lib/features/customer/offline/controllers/customer_transaction_offline_controller.dart` (`CustomerTransactionOfflineController.importFromServer`), `lib/features/supplier/offline/controllers/supplier_transaction_offline_controller.dart` (`SupplierTransactionOfflineController.importFromServer`)

Inventory IDs: INV-SYNC-012, INV-SYNC-013, INV-SYNC-014, INV-SYNC-015, INV-SYNC-016

### US-SYNC-007: Stop saving the old shop's records when the shop changes
Status: Implemented

As the system, I want to stop saving downloaded records when the data on the device is cleared, so that records of one shop do not appear in another.

Acceptance criteria:
- Success: Given downloaded records are being saved, when the data on the device is cleared for another shop or at logout, then the step that is running stops, the data is cleared, and the rest of these records are not saved.
- Success (new shop): Given the data was cleared, when the records of the new shop are downloaded, then they are saved normally.
- Validation: None in code.
- Errors: Given the saving was stopped this way, then no message is shown for it.
- Errors (still on the way): Given records of the old shop have not arrived yet when the data is cleared, then this check does not stop them (see Q-116).
- Empty states: Given no records are being saved, when the data is cleared, then it is cleared at once.
- Permissions: None in code.

Business rules:
- When the server names another shop for a signed-in account, the app also waits until the running sync has ended (US-AUTH-006).

Source: `lib/core/database/local_import.dart` (`LocalImport.clear`, `rows`), `lib/core/services/local_database.dart` (`LocalDatabase.clearAllData`), `lib/core/services/local_user_data_guard.dart` (`LocalUserDataGuard.ensureBoundToCurrentUser`, `clearAllUserData`), `lib/core/services/logout_service.dart` (`LogoutService.logout`)

Inventory IDs: INV-SYNC-017

### US-SYNC-008: Keep a new customer payment apart from an older one
Status: Implemented

As a shop owner or employee, I want a payment I save during a download to count as a new payment, so that the customer's balance is right.

Acceptance criteria:
- Success: Given a customer has an older payment of 100 on the server, when I save a new payment of 100 while the ledger is being downloaded, then both payments count.
- Success (already sent): Given an entry was saved on this device before the download started and only its server number is missing here, when the same entry is downloaded, then the two are joined and it counts once.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given nothing was saved during the download, then downloaded entries are compared with all unsent entries on the device.
- Permissions: None in code.

Business rules:
- Before the ledger is requested, the app notes the newest entry on the device. Later entries are never joined with a downloaded one.
- This holds for all kinds of customer ledger entries, in the first and in later downloads. The supplier ledger has no such check (see Q-117).

Source: `lib/features/customer/offline/controllers/customer_transaction_offline_controller.dart` (`CustomerTransactionOfflineController.newestLocalId`, `importFromServer`, `_findUnsyncedTwin`, `_linkOrSkipCoveredPayment`), `lib/features/customer/data/services/customer_transaction_sync_service.dart` (`CustomerTransactionSyncService.forceFullRefresh`, `_pullServerChanges`), `lib/core/database/local_store.dart` (`newestTransactionId`)

Inventory IDs: INV-SYNC-018

### US-SYNC-009: Skip a download when nothing changed
Status: Implemented

As the system, I want to skip a download when the records on the server have not changed, so that the shop's data costs less to read and every device still has the same records.

Acceptance criteria:
- Success: Given the server confirmed that a kind of record did not change since this device last downloaded and saved it, when a page, a tab or the start of the app asks for it, then nothing is downloaded. Waiting records of this device are still sent.
- Success (changed elsewhere): Given another device changed that kind, when it is asked for, then it is downloaded.
- Success (own changes): Given only this device changed that kind, when it is asked for less than 5 minutes after the last download, then it is not downloaded. After that it is.
- Success (after 1 hour): Given the last real download of that kind is 1 hour old or older, when it is asked for, then it is downloaded, also when no change is known. This finds records of a device that could not send its signal.
- Success (pull down): Given a list, the ledger of a customer or supplier, My GST or the dashboard, when I pull it down, then the server is asked even when nothing seems to have changed. The refresh button of both ledgers does the same.
- Success (after a restart): Given the app was closed, when it is opened again within the hour and nothing changed, then the records are not downloaded again.
- Validation: None in code.
- Errors (no answer): Given the server has not confirmed the state of the shop, when a download is asked for, then the app waits at most 3 seconds for it and then tries the download as usual.
- Errors (failed download): Given a download failed or its records were not saved, then it does not count, and the next one starts from the time of the last good one.
- Empty states: Given the device has no records of that kind, or the time of its last download is not known, then all of them are downloaded.
- Permissions: Given an employee, then the state of the shop owner's data counts.

Business rules:
- Each kind of record is checked on its own.
- When a device with an older version of the app sent a signal, every kind is downloaded at its next request, because that version does not count per kind.
- A change that comes during a download leads to one more download.
- The saved times of the last downloads are read before the first page can ask for records. Without them everything would be downloaded.
- Clearing the data at logout or for another shop also clears these times.
- Only opening the ledger of a customer or supplier, or My GST, follows the normal rules above and can be skipped.
- Pulling down My GST leaves out a kind that was asked for less than 25 seconds before. Its next download is then not skipped.
- Pulling down the quotations only reads the device.

Source: `lib/core/services/sync_pull_gate.dart` (`SyncPullGate.begin`, `commit`, `forget`, `onServerClock`, `onStoredClock`, `onClockLost`, `safetyInterval`, `ownChangesGap`, `clockTimeout`), `lib/core/services/sync_query_helper.dart` (`SyncQueryHelper.fetchChanged`, `pullSince`), `lib/core/services/live_sync_service.dart` (`LiveSyncService._onClockSnapshot`, `refreshNow`), `lib/common_widgets/pull_to_refresh.dart` (`PullToRefresh.syncAndReload`), `lib/core/services/sync_bootstrap.dart` (`SyncBootstrap.startAfterLogin`, `_restorePersistedCursors`, `resetSyncCursors`), `lib/core/services/sync_signal_policy.dart` (`SyncSignalPolicy.parseEntityRevisions`, `uncountedRevisions`)

Inventory IDs: INV-SYNC-021, INV-SYNC-022, INV-SYNC-023, INV-SYNC-024, INV-SYNC-025, INV-SYNC-026

### US-SYNC-010: Tell other devices about a change even after the app was closed
Status: Implemented

As the system, I want to keep a signal that was not sent yet, so that other devices learn about a change that is already on the server.

Acceptance criteria:
- Success: Given records were sent and the app closes before the signal, when the app is opened again with the same shop, then the signal is sent.
- Success (logout): Given a signal is waiting, when I log out, then it is sent before the data on the device is cleared.
- Validation: None in code.
- Errors: Given the signal cannot be written, then it stays saved on the device and is sent together with the next signal, or by itself after 2 minutes, again and again until it succeeds. If the app closes before that, it is sent at the next start with the same shop.
- Errors (logout): Given the signal is not written within 3 seconds at logout, then the logout goes on.
- Empty states: Given no signal is waiting, when the app opens, then none is sent for this reason.
- Permissions: Given an employee logs out, then the shop may not be known any more at that moment (see Q-004).

Business rules:
- Changes that follow each other within about 0.4 seconds share one signal. A new signal does not wait for the 2 minutes of a failed one.
- A kind of record is removed from the saved signal only after the server has it.
- Until the signal arrives, other devices find the change at the latest when they ask for that kind 1 hour or more after their last download (US-SYNC-009).
- At logout the signal is sent after the waiting records. If sending these takes longer than 8 seconds, the signal is not sent at that moment.

Source: `lib/core/services/sync_signal_service.dart` (`SyncSignalService.bump`, `flush`, `resumePending`, `_remember`, `_writeBump`), `lib/core/services/live_sync_service.dart` (`LiveSyncService.start`), `lib/core/services/sync_bootstrap.dart` (`SyncBootstrap.flushPendingBeforeLogout`), `lib/core/services/logout_service.dart` (`LogoutService.logout`, `onSessionExpired`)

Inventory IDs: INV-SYNC-027

### US-SYNC-011: Find records that are missing on this device
Status: Implemented

As the system, I want to compare the number of records on the server with the number on the device, so that missing records are downloaded without repeating a full download for nothing.

Acceptance criteria:
- Success: Given the server has more records of a kind than the device, when they are counted, then all records of that kind are downloaded.
- Success (same difference): Given a full download did not change the two numbers, when they are counted again within 1 day, then no full download follows, only a normal one, which can be skipped (US-SYNC-009).
- Success (other difference): Given one of the two numbers changed, when they are counted, then a full download is allowed again.
- Validation: None in code.
- Errors: Given the counting fails, then nothing happens and no message is shown.
- Empty states: Given both numbers are the same, then nothing is downloaded and the remembered difference is forgotten.
- Permissions: Given an employee, then the records of the shop owner are counted.

Business rules:
- The records of the open pages are counted 2 minutes after the sync starts, and the changed kinds 5 seconds after a signal from another device. Each kind is counted at most once in 15 minutes.
- Each kind is downloaded in full for this reason at most once in 30 minutes while the app is open.
- When the server has fewer records, records deleted on another device are removed here. That part is not described yet.

Source: `lib/core/services/live_sync_service.dart` (`LiveSyncService._reconcile`, `_reconcileWatched`, `_refreshEntities`), `lib/core/services/sync_cursor_store.dart` (`SyncCursorStore.isNewCountGap`, `clearCountGap`), `lib/core/services/sync_cost_policy.dart` (`SyncCostPolicy.shouldInvalidateCursorForCountGap`), `lib/core/services/live_sync_policy.dart` (`LiveSyncPolicy.reconcileMinGap`, `cursorInvalidateMinGap`, `sessionReconcileDelay`)

Inventory IDs: INV-SYNC-028

### US-SYNC-012: Avoid repeated downloads at sign-in
Status: Implemented

As the system, I want to read purchases and companies once in the first download and not repeat a request the server refused, so that signing in costs less.

Acceptance criteria:
- Success: Given the device has no data, when the first download runs, then the purchases and the companies are each downloaded once.
- Validation: None in code.
- Errors: Given the download of a kind fails, when the others have ended, then it is tried once more after 2 seconds.
- Errors (refused): Given the server refuses a kind, for example because the shop has no active plan, then it is not tried again in this round.
- Empty states: Given the first request brings no purchases or no companies, then they are asked for a second time.
- Permissions: None in code for this step. The server decides what it refuses.

Business rules:
- The same rule for failed and refused kinds is used at every start of the app and when waiting records are sent at logout.

Source: `lib/core/services/sync_bootstrap.dart` (`SyncBootstrap._runJobs`, `_safe`, `_runFullRefreshJobs`), `lib/features/inventory_management/data/services/purchase_sync_service.dart` (`PurchaseSyncService.forceFullSync`), `lib/features/company/data/services/company_sync_service.dart` (`CompanySyncService.forceFullSync`)

Inventory IDs: INV-SYNC-029, INV-SYNC-030

### US-SYNC-013: Bring a corrected payment type to other devices
Status: Implemented

As a shop owner or employee, I want a corrected payment type on all devices, so that the bill and the ledger say the same everywhere.

Acceptance criteria:
- Success (send): Given I corrected the payment type of a bill that was sent before (US-BILL-053), when there is a connection, then the bill and its payment in the ledger are sent again.
- Success (other device): Given another device downloads the bill with the new type and the same paid amount, then it gives the payment in its own ledger the new type too. It sends nothing back for this.
- Validation: Given the bill on the other device has a change that was not sent yet, then the download does not replace it.
- Errors: Given the ledger payment was deleted on the server meanwhile, then it stays deleted there and no error is shown. Given sending fails for another reason, then it is tried again (US-SYNC-002).
- Empty states: Given the payment was never sent, then it is created on the server with the new type.
- Permissions: The server needs the same rights as for other ledger entries.

Business rules:
- Of a ledger entry that is on the server, only the payment type is sent again, never the amount.
- On the server the types are CASH, UPI, CARD, ONLINE, CHEQUE and OTHER.
- The other device learns the new type from the bill, because it downloads only new ledger entries. If the paid amount of the bill changed as well, its ledger keeps the old type (see Q-144).

Source: `lib/features/customer/data/services/customer_transaction_sync_service.dart` (`CustomerTransactionSyncService._pushLocalChanges`, `_serverPaymentMode`), `lib/features/customer/data/services/customer_transaction_api_service.dart` (`CustomerTransactionApiService.updatePaymentMode`, `getTransactions`), `lib/features/billing/offline/controllers/bill_offline_controller.dart` (`BillOfflineController.importFromServer`), `lib/features/customer/offline/controllers/customer_transaction_offline_controller.dart` (`CustomerTransactionOfflineController.relabelPaymentsOfBill`)

Inventory IDs: INV-SYNC-031, INV-SYNC-032
