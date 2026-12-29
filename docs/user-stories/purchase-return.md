# Purchase return (PRET)

Coverage: partial. Only starting a return is described here. The return cart, its calculations, its effect on stock and on the supplier ledger, the list of returns and sync are not written yet.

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
