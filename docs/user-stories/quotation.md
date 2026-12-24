# Quotation (QUOT)

Coverage: partial. Only choosing the unit of a product with nested units is described here. Creating, editing, listing, printing and converting quotations, and the quotation settings, are not written yet.

### US-QUOT-001: Quote a product in any of its units
Status: Implemented

As a shop owner or employee with quotations access, I want to quote a product in its master unit, a middle unit or its smallest unit, so that the customer sees the quantity they asked for.

Acceptance criteria:
- Success: Given a product with nested units and stock in batches, when I enter its product code, then the batch sheet has a chip for every unit, from the smallest to the master.
- Success (first choice): Given the batch sheet opens, when I have not tapped a chip, then the product's own default sales unit is selected. If it has none, the smallest unit is selected, or the master unit if only that has a price, as in billing (US-BILL-010).
- Success (search): Given I open Add Items and choose the product from the list, when I choose a unit, then the same units are offered as in billing (US-BILL-010).
- Success (scan): Given I scan the product's barcode, when it is added, then the quotation gets 1 of the smallest unit, whatever the product's default sales unit is (see Q-020).
- Validation: Same quantity checks against stock as in the billing batch sheet.
- Errors: None in code for the unit chips.
- Empty states: Given a product with stock but no batches, when I enter its product code, then no sheet opens and 1 of the smallest unit is added (see Q-020).
- Permissions: Same as the quotation page. There is no separate permission for units.

Business rules:
- A middle unit uses its own sale price (US-PURC-007). Without one, it is the sales price of the smallest unit x number of smallest units inside it.
- The master unit uses the product's own pack sale price. Without one, it is the sales price of the smallest unit x the pack size.
- The quantity is kept in the smallest unit, whichever unit is chosen.
- In quotations the Add Items list and its search results are in A-Z order. Best sellers are not put first and have no "Top" label, unlike in billing (US-BILL-016, US-BILL-017).

Source: `lib/features/quotation/presentation/widgets/quotation_products_panel.dart` (`_QuotationProductsPanelState._addProductByIndexNo`, `_showAddItemsPopup`, `_showBarcodeScanner`), `lib/features/billing/presentation/widgets/billing_add_items_widgets.dart` (`BatchSelectionSheet`, `AddItemsBottomSheet`), `lib/features/inventory_management/domain/entities/product.dart` (`Product.midUnitLevels`, `Product.salePackFor`)

Inventory IDs: INV-QUOT-001, INV-QUOT-002
