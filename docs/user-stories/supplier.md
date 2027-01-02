# Supplier (SUPP)

Coverage: partial. Only how a purchase raises what the shop owes a supplier, the order of the supplier ledger, the agency name and supplier person, searching the supplier list, and the supplier table on web and desktop are described here. Adding a supplier while buying is in US-PURC-013. The other fields of the supplier form, deleting, payments, manual entries, return credits, filters and reports are not written yet.

### US-SUPP-001: Add every purchase to the supplier ledger once
Status: Implemented

As the system, I want each purchase from a supplier in the ledger exactly once, so that the shop sees what it really owes.

Acceptance criteria:
- Success: Given a purchase with a supplier and an amount, when it is saved, then its total is added to what the shop owes this supplier.
- Success (same purchase again): Given a purchase that is already in the ledger, when it is posted again, then nothing is added.
- Success (number used again): Given an older purchase with the same device number, such as "local_3" from before a new sign-in, when a new purchase is saved, then the new one is added too.
- Validation: Given a purchase without a supplier or with the amount 0, when it is saved, then nothing is added to the ledger.
- Errors: Given the ledger entry cannot be saved, then the purchase stays saved and no message is shown.
- Empty states: None in code.
- Permissions: None in code for this step.

Business rules:
- A number from the cloud is unique. Two entries with the same device number are the same purchase only when they are less than 1 minute apart.
- Purchases that an older version left out are not added later (see Q-094).

Source: `lib/features/supplier/offline/controllers/supplier_transaction_offline_controller.dart` (`SupplierTransactionOfflineController.addPurchaseTransaction`, `_purchaseReferenceIdsForSupplier`), `lib/features/supplier/domain/utils/supplier_ledger_math.dart` (`SupplierLedgerMath.shouldPostPurchase`, `isSamePurchasePost`), `lib/features/inventory_management/offline/controllers/purchase_offline_controller.dart` (`_postSupplierPayableForPurchase`)

Inventory IDs: INV-SUPP-001, INV-SUPP-002

### US-SUPP-002: See the supplier ledger in the order of entry
Status: Implemented

As a shop owner or employee, I want the entries of one day in the order in which they were made, so that a payment made after a purchase does not show a negative balance.

Acceptance criteria:
- Success: Given a purchase of 1000 today and then a payment of 600 dated today, when I look at the ledger, then the purchase shows the balance 1000 and the payment the balance 400.
- Success (list): Given the ledger of a supplier, when it is shown, then the newest entry is first.
- Validation: None in code for the order.
- Errors: None in code.
- Empty states: None in code for the order.
- Permissions: None in code for this step.

Business rules:
- Entries are ordered by day and then by the time they were entered. The time of the entry date itself is not used, because a date chosen in the calendar has the time 00:00.
- The balance after each entry is calculated again in this order when supplier entries are downloaded.
- A payment dated on a day before the purchase still comes before it.

Source: `lib/features/supplier/domain/utils/supplier_ledger_math.dart` (`SupplierLedgerMath.compareLedgerOrder`), `lib/features/supplier/offline/controllers/supplier_transaction_offline_controller.dart` (`SupplierTransactionOfflineController.getTransactionsBySupplierId`, `recomputePendingPayable`)

Inventory IDs: INV-SUPP-003

### US-SUPP-003: Save a supplier as an agency with a supplier person
Status: Implemented

As a shop owner or employee with access to Suppliers, I want to save the name of the agency and of the person I talk to there, so that I know whom to call.

Acceptance criteria:
- Success (new): Given the form "Add New Supplier", when I fill in "Agency Name" and "Contact Number" and save, then the supplier is saved. "Supplier Person" is optional.
- Success (card): Given a supplier with a supplier person, when I look at the list, then the card shows the person beside a person icon, below the agency name.
- Success (older supplier): Given a supplier saved earlier with first, middle and last name, when I open it for editing, then "Agency Name" shows these names as one text. When I save, this text is the agency name and the separate middle and last names are emptied.
- Success (other devices): Given the supplier is sent to the server, then the supplier person is sent with it and appears on my other devices that have this app version.
- Validation: Given an empty agency name or only spaces, when I save, then "Agency Name is required" is shown and nothing is saved.
- Errors: Given the supplier cannot be saved, then a message is shown and the form stays open.
- Empty states: Given no supplier person, then the card has no line for it.
- Permissions: Given I am an employee without access to Suppliers, then the page is not available to me.

Business rules:
- Spaces at the start and end of the agency name are removed, and several spaces in a row become one.
- There are no fields for first, middle and last name any more. An older supplier keeps its old name until it is saved again.
- Until then the card shows only its first and last name. A middle name appears in the edit form, and on the card only after saving (see Q-125).
- Purchases saved earlier keep the supplier name that was stored on them.
- The amount owed to the supplier and the ledger are not changed by this.
- On suppliers saved before this version the supplier person is empty.

Source: `lib/features/supplier/presentation/pages/enhanced_supplier_page.dart` (`_wholeName`, `_showEditSupplierSheet`, `_buildSupplierFormSheet`, `_buildInputField`, `_saveSupplier`), `lib/features/supplier/presentation/widgets/supplier_list_widget.dart` (`_SupplierCard`), `lib/features/supplier/offline/controllers/supplier_offline_controller.dart` (`SupplierOfflineController.addSupplier`, `updateSupplier`), `lib/features/supplier/offline/entities/supplier_entity.dart` (`SupplierEntity.fromServer`, `toSyncPayload`), `lib/core/database/app_database.dart` (`SupplierRecords.contactPerson`, `_addMissingColumns`), `lib/features/supplier/data/services/supplier_api_service.dart` (`SupplierApiService.updateSupplier`)

Inventory IDs: INV-SUPP-004, INV-SUPP-005, INV-SUPP-006, INV-SUPP-007

### US-SUPP-004: Find a supplier by agency or person
Status: Implemented

As a shop owner or employee with access to Suppliers, I want to search by the agency or the person, so that I find a supplier by the name I remember.

Acceptance criteria:
- Success: Given the supplier list, when I type a part of the agency name or of the supplier person, then the matching suppliers are shown.
- Success (other details): Given the supplier list, when I type a part of the contact number, supplier code, email or GST number, then the matching suppliers are shown.
- Success (figures): Given any search, when the list changes, then the number of suppliers and the pending amount above it are for the same suppliers, on phones and computers.
- Validation: Capital and small letters make no difference.
- Errors: None in code.
- Empty states: Given nothing matches, then a message says that no results were found.
- Permissions: Same as US-SUPP-003.

Business rules:
- The list and the figures use the same search.
- For an older supplier, the middle name is not searched here (see Q-125).
- When a supplier is chosen for a purchase, the person is not searched (see Q-128).

Source: `lib/features/supplier/presentation/widgets/supplier_list_widget.dart` (`searchSuppliers`, `SupplierListWidget._filteredAndSortedSuppliers`), `lib/features/supplier/presentation/widgets/supplier_summary_widget.dart` (`SupplierSummaryWidget.build`)

Inventory IDs: INV-SUPP-008, INV-SUPP-009

### US-SUPP-005: See my suppliers in a table on a computer
Status: Implemented

As a shop owner or employee with access to Suppliers, I want my suppliers in a table on a computer, so that I see whom I have to pay.

The rules of every table (sorting, pages, Compact, Columns) are in US-CORE-017, US-CORE-018 and US-CORE-020.

Acceptance criteria:
- Success: Given the Suppliers page in a wide window, when it opens, then each supplier is a row with Code, Supplier with the supplier person below, Phone, Address, GST Number, Pending payable, Sync and Actions.
- Success (total): Given the table, then the total of Pending payable is the same amount as in the figures above it.
- Success (pay): Given a supplier I owe money, when I press "Pay" on the row, then the window to record a payment opens.
- Success (buttons): Given a row, then it has a button for the supplier ledger and, with a phone number, for a call, an SMS and WhatsApp.
- Success (open): Given a row, when I press it, then the supplier opens for editing. A right-click or long press opens a menu with Supplier ledger, recording a payment when something is due, Edit, Call and Delete.
- Validation: Given 0.009 or less is pending, then the row has no "Pay".
- Errors: None in code.
- Empty states: Given no suppliers, then "No suppliers yet" and "Create your first supplier to get started" are shown. Given none matches, then "No results found" and "Try a different search" are shown.
- Permissions: Same as US-SUPP-003.

Business rules:
- The search is the one of US-SUPP-004.
- The total counts only amounts above 0. Money paid in advance to one supplier does not lower it.
- A supplier that is not active has "Inactive" by its name. The supplier person is then in the tooltip.
- Email and Added On are hidden at first. Supplier, Pending payable and Actions cannot be hidden.

Source: `lib/features/supplier/presentation/widgets/supplier_list_widget.dart` (`SupplierListWidget._buildTable`), `lib/features/supplier/presentation/pages/enhanced_supplier_page.dart` (`_EnhancedSupplierPageState.build`, `_showContextMenu`, `_openRecordPayment`, `_openSupplierLedger`), `lib/features/supplier/presentation/widgets/supplier_summary_widget.dart` (`SupplierSummaryWidget._totalPendingPayable`), `lib/core/services/communication_service.dart` (`CommunicationActionIcons`)

Inventory IDs: INV-SUPP-010, INV-SUPP-011, INV-SUPP-012, INV-SUPP-013
