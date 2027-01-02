# Product (PROD)

Coverage: partial. Only setting nested units on a product, the unit price on a barcode label, managing custom fields, and the product table on web and desktop are described here. The product cards, the grouped view, other product fields, stock, the rest of barcodes and deleting are not written yet.

### US-PROD-001: Set the units inside a master unit on a product
Status: Implemented

As a shop owner or employee with products access, I want to say how many of each smaller unit are inside the master unit of a product, so that its stock is counted in the smallest unit.

Acceptance criteria:
- Success (add): Given a master unit with more than one unit inside it (US-PURC-003), when I choose it as the pack of a new product, then there is one quantity field per level, for example "How many Box in 1 Bunch", for me to fill in.
- Success (total): Given every quantity is filled in, when I look below the fields, then the total is shown, for example "1 Bunch = 10 Box = 120 Bottle = 12000 ml", with "Stock and sale are counted in ml".
- Success (edit): Given a product already saved with nested units, when I open Edit Product, then the fields show the quantities of this product.
- Success (same master again): Given I typed quantities, when I tap the same master unit again, then they stay.
- Success (back to its own master): Given Edit Product and another master unit chosen, when I tap the product's own master unit again, then its saved quantities come back.
- Success (older bottle product): Given a product saved earlier as a box with bottles inside, when I open Edit Product, then its bottle fields are shown. Another master unit hides them, and the product's own master unit brings them back.
- Success (sale prices): Given Edit Product and every quantity filled in, when I look at the prices, then there is a sale price field for each middle unit, filled with its saved price. An empty one means the price is worked out from the smallest unit.
- Success (default sales unit): Given every quantity is filled in, when I choose the default sales unit, then every level is offered. If I choose none, the smallest unit is saved as the default.
- Validation: Given a quantity is empty, 0 or 1, when I save, then "Enter every quantity (2 or more)" is shown and nothing is saved.
- Validation: Given a product with stock counted in another unit, when I choose a nested master unit in Edit Product, then the message "This product still has stock counted in <unit>. It can use a unit ending in <unit> only after that stock is finished." is shown and the pack does not change.
- Errors: None in code for the unit fields.
- Empty states: Given a new product, when the fields open, then they are empty, unless an earlier version saved a usual quantity with the master unit.
- Permissions: Same as the product form. There is no separate permission for units.

Business rules:
- Only whole numbers of up to 6 digits can be typed. The total may not be more than 999,999,999 of the smallest unit; above that the quantities count as not complete.
- The stock unit is always the last unit inside the master. It cannot be chosen separately while the level fields are shown.
- A master unit with only one unit inside keeps the single quantity field.
- The "Box has bottles inside" switch no longer exists. Products already saved that way keep their bottle fields, unless their units match the levels of the master unit in Purchase Settings; other products cannot start that form.
- Add Product has no price fields at all, so the prices of the units are set while purchasing (US-PURC-007) or in Edit Product. Edit Product does not compare sale prices with the cost.
- When no default sales unit was chosen, the form shows the smallest unit as selected. For a product with a simple pack nothing is saved for it. A sale then starts on the smallest unit, or on the master unit if only that has a price (US-BILL-010).
- A default sales unit chosen earlier stays saved when another master unit is chosen (see Q-021).

Source: `lib/features/inventory_management/presentation/pages/enhanced_product_page.dart` (`_EnhancedProductPageState._buildProductPackPricingSection`, `_showEditProductSheet`, `_productAllowedUnits`), `lib/features/inventory_management/presentation/widgets/unit_chain_fields.dart` (`UnitChainForm`, `UnitChainFieldsView`, `UnitQtyField`), `lib/core/services/unit_chain.dart` (`UnitChain.resolve`, `UnitChain.hint`, `UnitChain.fromProduct`), `lib/core/services/unit_catalog_service.dart` (`ProductUomConversion`, `UnitCatalogService.childrenOf`)

Inventory IDs: INV-PROD-001, INV-PROD-002, INV-PROD-003, INV-PROD-004, INV-PROD-005, INV-PROD-006, INV-PROD-007, INV-PROD-008

### US-PROD-002: Print the price of the chosen unit on a barcode label
Status: Implemented

As a shop owner or employee with products access, I want the label to show the price of the unit it is stuck on, so that the customer sees the right price.

Acceptance criteria:
- Success: Given Box > Pack > Ampoule with a Pack price of 40, when I choose Pack for the label, then the label price is 40.
- Success (first choice): Given a product sold in packs, when the label opens, then the smallest unit is chosen.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given the Pack has no price of its own, when I choose Pack, then the label price is the Ampoule price x the number of Ampoule in a Pack.
- Permissions: None in code beyond access to the barcode page.

Business rules:
- The choices are the smallest unit, the first unit inside the master and the master unit. With two middle units the second one is not offered (see Q-025).
- A product without a pack has no unit choice.

Source: `lib/features/inventory_management/presentation/pages/barcode_generator_page.dart` (`_currentUnitChoices`, `_resolvedLabelUnit`), `lib/features/inventory_management/domain/utils/barcode_label_unit_price.dart` (`barcodeLabelUnitChoices`, `barcodeLabelDefaultUnit`)

Inventory IDs: INV-PROD-009

### US-PROD-003: Manage my own fields for products
Status: Implemented

As a shop owner, I want to make my own fields for products, so that I can keep details such as Material or Rack.

Acceptance criteria:
- Success (two places): Given Product Settings, or the card "Product Custom Fields" in Purchase Settings, when I look at it, then both show the same list of fields.
- Success (add): Given one of these places, when I tap "Add Column", enter a name, choose a data type and tap "Add", then the field is in the list at once and "Column added" is shown.
- Success (change): Given a field, when I choose Edit, Disable or Enable in its menu, then the change is shown at once, also without internet.
- Success (delete): Given a field, when I choose Delete, then the app asks "Delete Column?" first. After Delete the field is gone and "<name> deleted" is shown.
- Success (order): Given Product Settings, when I drag a field by its handle, then the order changes. In Purchase Settings the order cannot be changed.
- Validation: Given no name, then "Please enter a column name" is shown. Given a dropdown without options, then "Please enter dropdown options" is shown.
- Errors: Given the field cannot be saved in the cloud, then it stays on this device and no message is shown.
- Empty states: Given no fields, then Product Settings shows "No Custom Columns" with "Add First Column". The card in Purchase Settings has only "Add Column".
- Permissions: Given an employee opens one of these pages, then the app does not stop a change, but the cloud accepts it only from the shop owner (see Q-131).

Business rules:
- Data types: Text, Number (Integer), Decimal Number, Date, Dropdown and Yes/No.
- A field can have a hint text and a default value. Yes/No has no default value to fill in. The options of a dropdown are separated by commas.
- "Required Field" puts a star behind the name in the forms. It is not checked when saving (see Q-130).
- A disabled field is paler in the list and is not in the forms.
- The fields are saved on the device and in the owner's account.
- The title and hint of the card are in English, Hindi and Marathi. The window, the menu and the messages are always in English.

Source: `lib/features/inventory_management/presentation/widgets/custom_column_editor.dart` (`CustomColumnCard`, `showCustomColumnEditor`, `confirmDeleteCustomColumn`), `lib/features/inventory_management/presentation/pages/product_settings_page.dart` (`ProductSettingsPage`), `lib/features/inventory_management/presentation/pages/purchase_settings_page.dart` (`_PurchaseSettingsPageState._buildCustomFields`), `lib/core/services/product_settings_service.dart` (`ProductSettingsService.addColumn`, `updateColumn`, `deleteColumn`, `toggleColumnActive`, `reorderColumns`), `firestore.rules`

Inventory IDs: INV-PROD-010, INV-PROD-011, INV-PROD-012, INV-PROD-013, INV-PROD-014

### US-PROD-004: See my products in a table on a computer
Status: Implemented

As a shop owner or employee with products access, I want my products in a table on a computer, so that I can compare stock and prices.

The rules of every table (sorting, pages, Compact, Columns) are in US-CORE-017, US-CORE-018 and US-CORE-020.

Acceptance criteria:
- Success: Given the Products page in a wide window, when it opens, then each active product is a row with Code, Product, Company, Category, Stock with its unit, Status, Purchase Price, Sales Price and Sync.
- Success (category): Given the button "All Categories", when I press it and choose a category, then only its products are shown, and the button has its name.
- Success (search): Given a text in the search, then products stay with it in the name, company, category, barcode or code.
- Success (grouped): Given the switch in the bar, when I press "Grouped View", then the earlier grouped list is shown with its own search, category and sort buttons. "Flat View" brings the table back. The search and the category stay.
- Success (open): Given a row, when I press it, then the details of the product open. A right-click or long press opens a menu with View Details, Edit and Delete.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given no products at all, then "No products found" and "Add your first product to get started" are shown. Given none matches, then "No results found" and "Try a different search term" are shown.
- Permissions: Same as the Products page.

Business rules:
- The table starts with the product added last.
- Status is "Out of Stock" at 0 or less, "Low Stock" up to the low stock limit of the product, or up to 5 when it has none, and "In Stock" above that. The Stock page uses 10 instead of 5 (see Q-114).
- Barcode and Added On are hidden at first. Product cannot be hidden.
- There is no total row. The figures above the table are for all products, whatever is searched or chosen.

Source: `lib/features/inventory_management/presentation/widgets/product_list_widget.dart` (`ProductListWidget._buildTable`, `_filteredAndSortedProducts`), `lib/features/inventory_management/presentation/pages/enhanced_product_page.dart` (`_EnhancedProductPageState.build`, `_buildTableFilters`, `_showProductContextMenu`)

Inventory IDs: INV-PROD-015, INV-PROD-016, INV-PROD-017, INV-PROD-018
