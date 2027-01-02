# Purchase return (PRET)

Coverage: partial. Only starting a return, and the return history as a table on web and desktop are described here. The return cart, its calculations, its effect on stock and on the supplier ledger, the cards of the return history and sync are not written yet.

### US-PRET-001: Start a purchase return
Status: Implemented

As a shop owner or employee with access to Purchase Return, I want to start a return by choosing the supplier, so that I can send goods back.

Acceptance criteria:
- Success (web and desktop): Given the Purchase Return section on web, Windows or macOS, when I tap "Start return" in the page heading, then the list of suppliers opens.
- Success (phone): Given the tab "New Return", when I tap the round "+" button, then the same list opens. The tab "Return History" does not have this button.
- Success (supplier): Given this list, when I choose a supplier or add a new one, then the return page for this supplier opens.
- Success (saved): Given the return was saved, when its page closes, then the tab "Return History" is shown and its list is loaded again.
- Validation: Given I close the list without a supplier, then nothing is started.
- Errors: Given the suppliers cannot be loaded, then the list is shown as empty.
- Empty states: Given no suppliers, then "No suppliers available" and "Add Supplier" are shown.
- Permissions: Given an employee without the Purchase Return module, then the section is not offered.

Business rules:
- Only active suppliers are listed, with what the shop still owes them. They can be found by name, code or contact number.
- The list is the same as for a new purchase, and also has "Add Purchase" below its title (Q-112).

Source: `lib/features/purchase_return/presentation/pages/purchase_return_screen.dart` (`PurchaseReturnScreenActions.start`, `_PurchaseReturnScreenState._startReturnCart`), `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` (`_webHeaderAction`), `lib/features/inventory_management/presentation/widgets/purchase_supplier_pick_sheet.dart` (`PurchaseSupplierPickSheet.show`), `lib/core/access/app_module.dart` (`AppModule.purchaseReturn`)

Inventory IDs: INV-PRET-001, INV-PRET-002, INV-PRET-003

### US-PRET-002: See the return history in a table on a computer
Status: Implemented

As a shop owner or employee with access to Purchase Return, I want the old returns in a table on a computer, so that I see what went back and for how much.

The rules of every table (sorting, pages, ticking, Compact, Columns) are in US-CORE-017 to US-CORE-020.

Acceptance criteria:
- Success: Given the tab "Return History" in a wide window, when it opens, then each return is a row with Date, Supplier, Products, Items, Reason and Amount, newest first.
- Success (total): Given the table, then the total of Amount is for all returns.
- Success (items): Given a row, when I press it, then all its products open below it, each with quantity × rate. Pressing it again closes them.
- Validation: None in code.
- Errors: Given the returns cannot be loaded, then no message is shown and the table stays as it was.
- Empty states: Given no returns, then "No returns yet" and "Process your first return from the New Return tab" are shown.
- Permissions: Same as US-PRET-001.

Business rules:
- This table has no search, no filters and no menu on a right-click.
- Items is the number of products on the return, not their quantity.
- Supplier and Amount cannot be hidden.
- The cards on phones and in narrower windows show at most 3 products of a return. The table shows all.

Source: `lib/features/purchase_return/presentation/widgets/purchase_return_table.dart` (`PurchaseReturnTable`, `_PurchaseReturnTableState._buildReturnedItems`), `lib/features/purchase_return/presentation/pages/purchase_return_screen.dart` (`_PurchaseReturnScreenState._buildHistoryTab`, `_loadReturnHistory`, `_buildHistoryCard`), `lib/features/purchase_return/domain/entities/purchase_return.dart` (`PurchaseReturn.totalItems`)

Inventory IDs: INV-PRET-004, INV-PRET-005, INV-PRET-006
