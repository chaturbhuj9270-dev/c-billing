# Supplier (SUPP)

Coverage: partial. Only how a purchase raises what the shop owes a supplier, and the order of the supplier ledger, are described here. Adding and changing suppliers, payments, manual entries, return credits, filters and reports are not written yet.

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
