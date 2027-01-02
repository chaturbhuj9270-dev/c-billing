# Quotation (QUOT)

Coverage: partial. Only choosing the unit of a product with nested units, what kind of content a new or older quotation can have, and the quotation table on web and desktop are described here. The rest of creating and editing, the cards of the list, printing and converting quotations, and the quotation settings, are not written yet.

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

### US-QUOT-002: Quote products with extra service charges
Status: Implemented

As a shop owner or employee with quotations access, I want to quote products and extra services in one form, so that I do not have to choose a kind of quotation first.

Acceptance criteria:
- Success: Given a new quotation, when the form opens, then there is no choice of quotation type. It has products and other service charges.
- Success (service): Given other service charges, when I add a description and an amount, then the amount is added to the total after the discount.
- Validation: Given a service without a description, when I add it, then "Enter service description" is shown. Given an amount of 0 or less, then "Enter valid amount" is shown.
- Validation (form): Given no customer name, when I save, then "Enter the customer name for this quotation" is shown. Given no order name, then "Please enter a title" is shown.
- Errors: Given the quotation cannot be saved, when I save, then an error message is shown and the form stays open.
- Empty states: Given no service charges, when I save, then the quotation has products only. Given no discount, then the discount field is empty and shows its name instead of 0.
- Permissions: Same as the quotation page.

Business rules:
- Every new quotation is saved with the type Products.
- Total = products after discount, with GST, + other service charges.
- The date on the form and on the print is called "Delivery Date".

Source: `lib/features/quotation/presentation/pages/quotation_screen.dart` (`_QuotationScreenState._addServiceCharge`, `_save`), `lib/features/quotation/domain/quotation_math.dart` (`QuotationMath.total`)

Inventory IDs: INV-QUOT-003, INV-QUOT-004

### US-QUOT-003: Change an older quotation with scheduled services
Status: Implemented

As a shop owner or employee with quotations access, I want older quotations with services to keep their content, so that their total stays right.

Acceptance criteria:
- Success: Given an older quotation with services, when I open it, then I can choose between "Products", "Services" and "Products + Services", and its schedule and service charges are shown.
- Success (amounts): Given a saved quotation with service charges or a discount such as 99.50, when I open it, then the amount is shown with its 2 decimals and is not rounded to whole rupees.
- Success (print): Given such a quotation, when it is printed, then its own charge is listed as "Service Charges" and each schedule item with a charge by its name.
- Validation: Same as US-QUOT-002.
- Errors: Same as US-QUOT-002.
- Empty states: Given an older quotation with products only, when I open it, then there is no choice of type. Given no service charges, then the field is empty and shows its name instead of 0. The charges of a new schedule item also start empty.
- Permissions: Same as the quotation page.

Business rules:
- Services: total = service charges + schedule items - discount, not below 0, + other service charges.
- Products + Services: total = service charges + schedule items + products after discount + other service charges.
- If such a quotation is saved as Products, the choice is not offered the next time it is opened (see Q-057).

Source: `lib/features/quotation/presentation/pages/quotation_screen.dart` (`_QuotationScreenState._loadExisting`, `_amountText`, `_addSubEvent`, `build`), `lib/features/quotation/domain/entities/quotation.dart` (`QuotationType`), `lib/features/quotation/domain/quotation_math.dart` (`QuotationMath.total`), `lib/features/quotation/data/services/quotation_print_service.dart` (`QuotationPrintService.createPrintData`)

Inventory IDs: INV-QUOT-005, INV-QUOT-006

### US-QUOT-004: Clear a text of a saved quotation
Status: Implemented

As a shop owner or employee with quotations access, I want to empty a text of a saved quotation, so that it no longer has notes that do not apply.

Acceptance criteria:
- Success: Given a saved quotation with a description, place, notes or customer address, when I clear one of them and save, then it is saved empty.
- Validation: Given I clear the customer name or the title, when I save, then it is refused as in US-QUOT-002.
- Errors: Same as US-QUOT-002.
- Empty states: None in code.
- Permissions: Same as the quotation page.

Business rules:
- The amounts of the quotation do not depend on these texts.

Source: `lib/features/quotation/presentation/pages/quotation_screen.dart` (`_QuotationScreenState._save`), `lib/features/quotation/offline/controllers/quotation_offline_controller.dart` (`updateQuotation`)

Inventory IDs: INV-QUOT-007

### US-QUOT-005: See my quotations in a table on a computer
Status: Implemented

As a shop owner or employee with quotations access, I want my quotations in a table on a computer, so that I find an offer and its amount quickly.

The rules of every table (sorting, pages, ticking, Compact, Columns) are in US-CORE-017 to US-CORE-020.

Acceptance criteria:
- Success: Given the Quotations page in a wide window, when it opens, then each quotation is a row with Delivery Date, Number, Title, Customer with the phone number below, Type, Amount and Actions. The one made last is first.
- Success (total): Given the table, then the total of Amount is for all quotations that match the search.
- Success (search): Given a text in the search, then quotations stay with it in the title, customer name, number or phone number.
- Success (print): Given a row, when I press its print button, then the preview of the quotation opens. The button shows a progress circle until then.
- Success (open): Given a row, when I press it, then the quotation opens.
- Validation: Given a preview is being made, when I press print on another row, then nothing happens.
- Errors: None in code for the table.
- Empty states: Given no quotations, then "No quotations found" is shown. Given none matches, then "No results found" and "Try a different search" are shown.
- Permissions: Same as the quotation page.

Business rules:
- Type is Products, Services or Products + Services (US-QUOT-003).
- There are no filters, no column Sync and no menu on a right-click. Above the table it says that quotations stay offline and do not change stock or ledger.
- Title, Amount and Actions cannot be hidden.

Source: `lib/features/quotation/presentation/pages/quotation_list_page.dart` (`_QuotationListPageState._buildTable`, `_visibleQuotations`, `_printQuotation`, `_typeLabel`), `lib/features/quotation/offline/controllers/quotation_offline_controller.dart` (`watchAllQuotations`)

Inventory IDs: INV-QUOT-008, INV-QUOT-009, INV-QUOT-010
