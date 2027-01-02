# Purchase (PURC)

Coverage: partial. Only the purchase report download and nested units (creating them in Purchase Settings, buying in them, and what a purchase changes on the product), buying in one unit and selling in another, keeping the exact price when a purchase is edited, the drug schedule in Add Purchase, adding a supplier while buying, using a new custom field in the open purchase form, the purchase table on web and desktop, and the filters are described here. The purchase cards, the summary, the purchase details, deleting a purchase, the rest of adding and editing purchases, batches, stock ledger, invoice scanner and the other settings are not written yet.

### US-PURC-001: Download the purchase report
Status: Implemented

As a shop owner or employee with purchase access, I want to open the purchases I am looking at as a PDF report, so that I can check, keep or share them.

Acceptance criteria:
- Success: Given the Purchase tab on a phone or tablet, when I tap the three-dot menu and then Download, then "Generating PDF report..." appears and a preview of the PDF opens.
- Success (full screen): Given the expanded purchase view, when I tap the document icon in its header, then the same report opens.
- Success (web and desktop): Given the Purchase page, when I tap the Download icon in the page heading, then the same report opens.
- Validation: Given a report is already being created, when I ask for it again, then the second request is ignored.
- Errors: Given the report cannot be created, when I ask for it, then the error is shown; if it has no text, "Failed to generate report" is shown.
- Empty states: Given no purchase matches the current filters, when I ask for the report, then "No purchase data to generate report" appears and no file is created.
- Permissions: Given I am an employee without access to Purchase, when I try to open the Purchase tab, then "Access not allowed for this module" appears and the tab does not open.

Business rules:
- The report contains exactly the purchases that match the selected period and supplier (US-PURC-018) and, in the table of a wide window on a computer, the search (US-PURC-017). The search is then named in the report as "Search: <text>".
- Periods use the purchase date: All, Today, this month, this year, or a custom range. A custom range includes the whole first and last day; with only a start date it covers that one day.
- The expanded view has its own filters. They start at All and are not copied from the tab.
- The preview shows the number of entries and today's date. Outside the web app the file is saved in the temporary folder as `purchase_report_<yyyyMMdd_HHmmss>.pdf`.
- Page 1 shows the number of entries, the quantity, what is in stock now and, in a black box, the total purchase. The last row has the totals of the columns Qty, Stock and Total that are shown.
- Columns follow the Report Settings. The page layout follows US-REPT-002.
- The column "Batch" has the batch number of the purchase, or "-" without one. It is on at first, also for shops that saved their columns earlier, and can be switched off in the Report Settings.
- The width of a column follows its content, so that words such as "Tablet", "Bottle" or "Warranty" are not split over two lines.
- On web and desktop the preview fills the whole window (US-REPT-004).
- The report states the filters used, but the supplier name is missing from it (see Q-003).

Source: `lib/features/inventory_management/presentation/pages/enhanced_purchase_screen.dart` (`_EnhancedPurchaseScreenState._generatePurchaseReport`, `_filteredPurchases`, `_buildFilterDescription`, `_buildHeader`, `PurchaseScreenActions.download`), `lib/features/inventory_management/data/services/purchase_report_pdf_generator.dart` (`PurchaseReportPdfGenerator.generate`), `lib/core/services/purchase_report_settings_service.dart` (`PurchaseReportSettingsService`), `lib/features/inventory_management/domain/utils/purchase_totals_math.dart` (`PurchaseTotalsMath.matchesPeriod`), `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` (`_buildHeaderMenu`, `_webPageTools`), `lib/common_widgets/action_menu.dart` (`ActionMenu`)

Inventory IDs: INV-PURC-001, INV-PURC-002, INV-PURC-003, INV-PURC-004, INV-PURC-005, INV-PURC-043

### US-PURC-002: Download the purchase report from the filter bar
Status: Removed (2026-12-23)

As a shop owner or employee with purchase access, I wanted a download arrow next to the period filters, so that I could open the purchase report from there.

Acceptance criteria:
- Removed: Given the purchase screen, when I look at the filter bar, then there is no download arrow, and the filters use the full width. The report is still available as described in US-PURC-001.

Business rules:
- The arrow created the same report as US-PURC-001. No report function was removed with it.

Source: `lib/features/inventory_management/presentation/widgets/purchase_filter_widget.dart` (`PurchaseFilterWidget`; the button and its `onReportTap` option were removed)

Inventory IDs: INV-PURC-006

### US-PURC-003: Create a master unit with units inside it
Status: Implemented

As a shop owner, I want to describe what is inside a master unit, level by level, so that products packed that way can be bought and sold in any of those units.

Acceptance criteria:
- Success: Given Purchase Settings, when I tap "Add Custom Unit", then a drawer opens from the bottom. When I choose Master units there and enter "Bunch" and the unit inside it "Box", then "Add unit inside Box" appears.
- Success (add a level): Given the drawer, when I tap "Add unit inside Box", then a new level "What is inside 1 Box?" opens and the drawer scrolls to it. If the keyboard is open, the cursor moves to the new name field.
- Success (names): Given the names are filled in, when I look below them, then the levels are shown as "Bunch → Box → Bottle → ml", with "You will enter the quantities while purchasing, for each product."
- Success (saved): Given valid units, when I tap Add, then the master unit is saved and shown in the master units as "Bunch → Box → Bottle → ml". Units that did not exist are created, and every level is switched on for purchases.
- Success (existing name): Given the name of a unit that already exists, when I add it as a master unit, then its levels are replaced by the new ones.
- Success (remove a level): Given several levels, when I tap the cross of one level, then that level and everything inside it are removed from the form.
- Validation: Given the master name or an added level has no name, when I tap Add, then "Please enter a unit name" is shown.
- Validation: Given no unit inside the master, when I tap Add, then "Enter the subunit inside this master / pack unit" is shown.
- Validation: Given the first unit has the same name as the master, when I tap Add, then "Subunit must be different from the master unit" is shown. For any other repeated name, "Each level must be a different unit" is shown.
- Validation: Given any of these mistakes, when the message is shown, then it appears inside the drawer above the buttons, the drawer stays open, and the message goes away when I change something.
- Validation: Given the last unit is itself a master unit, when I tap Add, then "<unit> is a master unit. Tap + and add what is inside it." is shown.
- Errors: Given saving to the cloud fails, when I tap Add, then the unit is kept on this device and no message says that the cloud was not updated (see Q-019).
- Empty states: Given no unit is switched on in the shop, when I choose Master units, then there are no names to pick and I type the name.
- Permissions: Given an employee opens Purchase Settings, when they add a unit, then the app does not stop them, but the cloud accepts changes only from the shop owner (see Q-019).

Business rules:
- At most 3 units inside a master unit: unit, subunit and child unit.
- The drawer never asks for quantities. They are entered for each product, while purchasing (US-PURC-004) or in the product form (US-PROD-001).
- Adding an existing master unit again also removes any usual quantities that an earlier version saved with it.
- The drawer opens on Subunits. For a master unit, the first unit inside is filled in with the shop's first switched-on unit that is not a master unit.
- Capital letters and spaces around a name are ignored when names are compared. An existing unit keeps its spelling.
- The units are stored with the owner's account and loaded by the owner's devices and by employees when the app starts.
- The new texts are available in English, Hindi and Marathi.

Source: `lib/features/inventory_management/presentation/widgets/add_custom_unit_sheet.dart` (`showAddCustomUnitSheet`, `_AddCustomUnitSheetState._addLevel`, `_removeFrom`, `_validate`, `_save`, `_store`), `lib/features/inventory_management/presentation/pages/purchase_settings_page.dart` (`_PurchaseSettingsPageState._showAddCustomUnitSheet`, `_masterChipLabel`), `lib/features/inventory_management/presentation/widgets/unit_chain_fields.dart` (`UnitChainLevelEditor`, `UnitNameField`), `lib/core/services/unit_chain.dart` (`UnitChain.hasDuplicates`, `UnitChain.hint`), `lib/core/services/unit_catalog_service.dart` (`UnitCatalogService.addCustomUnit`, `setPackContainer`, `_ensureChildUnits`, `_saveToFirestore`, `init`), `firestore.rules`

Inventory IDs: INV-PURC-007, INV-PURC-008, INV-PURC-009, INV-PURC-010, INV-PURC-011, INV-PURC-012, INV-PURC-013, INV-PURC-021

### US-PURC-004: Buy a product in a nested master unit
Status: Implemented

As a shop owner or employee with purchase access, I want to buy in the master unit and say how many of each unit are inside, so that stock and cost are right in the smallest unit.

Acceptance criteria:
- Success: Given Add Purchase and a master unit with more than one unit inside, when I choose it, then there is one quantity field per level, for example "How many Box in 1 Bunch". For a product that was never bought this way the fields are empty.
- Success (stock): Given 1 Bunch = 10 Box = 120 Bottle = 12000 ml, when I buy 2 Bunch at 3600 each, then 24000 ml is added to stock at 0.30 per ml, for 7200 before any GST on top.
- Success (next purchase): Given the product was bought this way before, when I buy it again, then the quantities saved on the product are filled in.
- Success (same master again): Given I typed quantities for a nested master unit, when I choose the same master unit again, then they stay.
- Success (older bottle product): Given a product saved earlier as a box with bottles inside, when I buy it in its own master unit, then its bottle fields are shown with the saved values. When I choose another master unit they disappear, and when I choose its own master unit again they come back.
- Validation: Given a level is empty, 0 or 1, when I save, then "Enter every quantity (2 or more)" is shown and nothing is saved.
- Validation: Given the product has stock counted in another unit, when I choose the master unit, then "This product still has stock counted in <unit>. It can use a unit ending in <unit> only after that stock is finished." is shown and the unit does not change.
- Errors: Given the purchase is saved but the units cannot be saved on the product, when I save, then no message is shown.
- Empty states: Given the product has no saved quantity for a level, when the fields open, then that field is empty, unless an earlier version saved a usual quantity with the master unit.
- Permissions: Same as adding a purchase. There is no separate permission for units.

Business rules:
- Stock, batches and cost are always kept in the last unit. Pack size = all quantities multiplied.
- Cost per smallest unit = price of the master unit / pack size.
- Quantities are whole numbers of up to 6 digits. The ones saved on the product are used first, then any usual quantity an earlier version saved with the master unit. New usual quantities can no longer be entered.
- The "Box has bottles inside" switch no longer exists, so the bottle form cannot be started for other products.
- Choosing the same nested master unit again changes nothing: typed quantities and prices stay. For an older bottle product, choosing its master unit again fills the bottle fields from the saved values and clears the sale prices.
- For a master unit with levels set in Purchase Settings, the smallest unit becomes the product's default sales unit, unless the product already has a default that still fits.
- A master unit with only one unit inside keeps the single quantity field.
- The purchase cart follows the same rules. The levels are saved on the product when the cart is saved.

Source: `lib/features/inventory_management/presentation/pages/purchase_page.dart` (`_PurchasePageState._selectPurchasePackUnit`, `_applyProductPackDefaults`, `_chainFitsStock`, `_savedChain`, `_applyNestedFromProduct`, `_chainSalesUnit`, `_processPurchase`), `lib/features/inventory_management/presentation/pages/purchase_cart_session_page.dart` (`PurchaseCartSessionPage`), `lib/features/inventory_management/domain/utils/purchase_cart_line.dart` (`PurchaseCartLine`), `lib/features/inventory_management/presentation/widgets/unit_chain_fields.dart` (`UnitChainForm`, `UnitChainFieldsView`), `lib/core/services/unit_chain.dart` (`UnitChain.resolve`, `UnitChain.fromProduct`)

Inventory IDs: INV-PURC-014, INV-PURC-015, INV-PURC-016, INV-PURC-017, INV-PURC-022, INV-PURC-023

### US-PURC-007: Set a sale price for every unit of a nested product
Status: Implemented

As a shop owner or employee with purchase access, I want to set the sale price of the master unit, each middle unit and the smallest unit while buying, so that each unit is sold at its own price.

Acceptance criteria:
- Success: Given Box > Pack > Ampoule, when I buy in Box, then there are the fields "Sale price / Box", "Sale price / Pack" and "Sale price / Ampoule", in that order.
- Success (used in a sale): Given sale prices of 350, 40 and 10, when I save, then a Pack is sold at 40 (US-BILL-010).
- Success (next purchase): Given the product has a saved Pack price, when I buy it again in Box, then the Pack price is filled in. The Box and Ampoule prices start empty.
- Success (edit a purchase): Given a purchase made in Box, when I edit it, then the same fields are shown and the Pack price can be changed.
- Validation: Given a Pack of 5 Ampoule that cost 5 each, when I enter a Pack price of 25 or less, then "Sale price must be greater than purchase price" is shown and nothing is saved.
- Errors: None in code for these fields.
- Empty states: Given the Pack price is left empty, when I save, then a Pack is sold at the Ampoule price x 5. In Add Purchase that amount is shown as a hint in the empty field; without an Ampoule price the hint is 0.00.
- Permissions: Same as adding or editing a purchase.

Business rules:
- The price of a middle unit is optional. Clearing it removes the saved price. 0 counts as empty.
- Cost of a middle unit = cost of the smallest unit x number of smallest units inside it. Its sale price must be higher than that.
- The master and smallest unit prices are still required in Add Purchase.
- The fields appear only when buying in the master unit. Buying by a middle unit (US-PURC-005) or the smallest unit neither shows nor checks the prices of the middle units, and keeps the saved ones (see Q-026).
- Older products saved as a box with bottles inside do not get the extra field.
- Sale prices do not change the stock, cost or amount of the purchase.

Source: `lib/features/inventory_management/presentation/pages/purchase_page.dart` (`_PurchasePageState._processPurchase`), `lib/features/inventory_management/presentation/pages/enhanced_purchase_screen.dart` (`EnhancedPurchaseScreen`), `lib/features/inventory_management/presentation/widgets/unit_chain_fields.dart` (`UnitChainForm.middlePrices`, `UnitChainForm.autoPrice`, `PriceFieldGrid`), `lib/features/inventory_management/domain/utils/sale_price_policy.dart` (`SalePricePolicy.areLevelSalesAboveCost`), `lib/core/services/unit_chain.dart` (`UnitChain.resolve`, `UnitChain.mergeAfterPurchase`), `lib/features/product/offline/controllers/product_offline_controller.dart` (`ProductOfflineController.updateProduct`)

Inventory IDs: INV-PURC-024, INV-PURC-025, INV-PURC-026

### US-PURC-005: Buy a product by one of its middle units
Status: Implemented

As a shop owner or employee with purchase access, I want to buy a few boxes of a product that normally comes in bunches, so that I do not have to change how the product is packed.

Acceptance criteria:
- Success: Given a product saved as 1 Bunch = 10 Box = 120 Bottle = 12000 ml, when I choose Box and buy 3, then 3600 ml is added to stock and the levels of the product stay the same.
- Success (price): Given the product has a purchase price, when I choose Box, then the price field is filled with the price for one Box, and I can change it.
- Success (hint): Given Box is chosen, when I look below the prices, then a line starts with "Buying in Box. 1 Box = 1200 ml."
- Validation: Given the sales price of the smallest unit is not above its cost, when I save, then "Sale price must be greater than purchase price" is shown and nothing is saved.
- Errors: Same as other purchases. None in code for the middle unit itself.
- Empty states: Given the product has no purchase price, when I choose Box, then the price field is empty.
- Permissions: Same as adding a purchase.

Business rules:
- Filled-in price = purchase price of the smallest unit x number of smallest units inside the chosen unit.
- Cost per smallest unit = price typed / number of smallest units inside the chosen unit.
- Only units switched on in Purchase Settings can be chosen.

Source: `lib/features/inventory_management/presentation/pages/purchase_page.dart` (`_PurchasePageState._onPurchaseUnitSelected`, `_purchaseUnitChipOptions`, `_processPurchase`), `lib/core/services/unit_chain.dart` (`UnitChain.levelFor`, `UnitChain.midLevels`), `lib/features/inventory_management/domain/entities/product.dart` (`Product.midUnitLevels`)

Inventory IDs: INV-PURC-018

### US-PURC-006: Keep the other product details when a pack purchase is saved
Status: Implemented

As a shop owner, I want a purchase in packs to change only the pack details of the product, so that what I entered on the product is not lost.

Acceptance criteria:
- Success (new purchase): Given a product with size, colour, MRP, composition and drug schedule, when I buy it in a pack, then these stay as they were. The drug schedule changes only when I choose another one on the form (US-PURC-012).
- Success (edited purchase): Given the same product, when I edit a purchase made in packs, then these stay as they were too.
- Success (nested units): Given a product with nested units, when I edit its purchase and the new pack size is still a whole number of the first unit inside, then the levels stay. For example, 24000 ml instead of 12000 ml becomes 20 Box of 1200 ml.
- Validation: Given the new pack size does not fit, for example 12500 ml with a Box of 1200 ml, when I save the edited purchase, then the levels are removed from the product and it becomes a simple pack.
- Errors: None in code.
- Empty states: None in code.
- Permissions: Same as adding or editing a purchase.

Business rules:
- A pack purchase updates the prices, stock unit, master unit, pack size, pack sale price, levels and the sale prices of the middle units (US-PURC-007).
- A new purchase also updates the storage location, and the custom fields when the shop uses them. An edited purchase updates the custom fields only.
- Other unit conversions are kept while the stock unit stays the same.
- The default purchase and sales units are kept while they are still a unit of the product.

Source: `lib/features/product/offline/controllers/product_offline_controller.dart` (`ProductOfflineController.updateProduct`), `lib/core/services/unit_chain.dart` (`UnitChain.mergeAfterPurchase`), `lib/features/inventory_management/presentation/pages/purchase_page.dart` (`_PurchasePageState._processPurchase`), `lib/features/inventory_management/presentation/pages/purchase_cart_session_page.dart` (`PurchaseCartSessionPage`), `lib/features/inventory_management/presentation/pages/enhanced_purchase_screen.dart` (`EnhancedPurchaseScreen`)

Inventory IDs: INV-PURC-019, INV-PURC-020

### US-PURC-008: Buy in one unit and sell in another
Status: Implemented

As a shop owner or employee with purchase access, I want to enter what I bought and what I can sell from it, so that cable bought in Kg can be sold in Meter and I still owe the supplier the right amount.

Acceptance criteria:
- Success (setting): Given Purchase Settings, when I switch on "Buy In One Unit, Sell In Another", then Add Purchase shows "Purchase Unit" and "Sold Unit".
- Success: Given Purchase Unit Kg and Sold Unit Meter, when I enter 1.5 Kg bought, 100 Meter to sell and 700 per Kg, then "Purchase price / Meter (auto)" is 10.50 and the total is 1050.00.
- Success (saved): Given this purchase and a sale price of 15 per Meter, when I save it, then 100 Meter are added to stock at a cost of 10.50, and the supplier is owed 1050, plus GST if it comes on top.
- Success (next purchase): Given I bought the product this way before, when I choose it again, then both units, the last price and the size are known. When I enter 3 Kg, then 200 Meter is filled in, and I can change it.
- Success (box): Given Sold Unit Box and 10 Pcs in one Box, when I buy 2 Kg that make 4 Box, then 40 Pcs are added to stock. Box and Pcs each have their own sale price.
- Success (cart): Given the purchase cart, when I add such a line, then it shows the quantity and unit I bought and the exact total. Stock changes only when the cart is saved.
- Validation: Given a quantity bought or to sell that is empty or 0, or no purchase price, when I save, then a message asks for a valid quantity or purchase price.
- Validation: Given a sale price that is not above the exact cost, when I save, then "Sale price must be greater than purchase price" is shown and nothing is saved. With a cost of 3.3333, a price of 3.33 is refused.
- Validation (old stock): Given the product still has stock in another unit, when I choose a new stock unit, then a warning says how much is left, and to sell it first or add a new product. The purchase cannot be saved.
- Validation (cart): Given the cart has the product in one stock unit, when I add it in another one, then the same warning is shown and the line is not added.
- Errors: None in code for the units.
- Empty states: Given Purchase Unit and Sold Unit are the same, then there is one quantity and one purchase price, as before. Given the size between the units is not known, then the quantity to sell is empty.
- Permissions: Same as adding a purchase. None in code for the setting.

Business rules:
- The setting is off at first and is saved on the device only. When it is off, Add Purchase is as before.
- Cost of one sold unit = quantity bought x purchase price / quantity to sell. The exact value is saved; the screen shows 2 decimals.
- The supplier total is always quantity bought x purchase price, with GST worked out on that amount. With "Including GST" the cost of the stock is without GST.
- Stock, batches and cost are in the sold unit, or in the pieces inside it when a box or other pack is sold.
- The size is taken from the last purchase of the product. Otherwise fixed sizes are used for length (Meter, Feet, Inches, Cm, Mm, Yard), weight (Kg, Grams, Mg) and volume (Ltr, Ml), for example 1 Feet = 0.3048 Meter.
- A quantity to sell that I typed is not changed when I change the quantity bought.
- The note of the purchase says what was bought, for example "Bought 1.5 Kg @ ₹700.00/Kg = 100 Meter (cost ₹10.50/Meter)". This note is always in English.
- When the stock unit of a product without stock changes, its old pack settings and sizes are removed and its sale price becomes the new one.

Source: `lib/features/inventory_management/presentation/pages/purchase_page.dart` (`_PurchasePageState._buildSplitUnitFields`, `_setBoughtUnit`, `_onSoldUnitSelected`, `_syncSplitUnits`, `_splitCost`, `_splitTax`, `_loadSavedSplitUnits`, `_soldUnitMismatch`, `_processPurchase`), `lib/features/inventory_management/presentation/pages/purchase_settings_page.dart`, `lib/core/services/purchase_settings_service.dart` (`PurchaseSettingsService.setDifferentSaleUnit`), `lib/core/services/purchase_unit_link.dart` (`PurchaseUnitLink.applyTo`, `knownFactor`), `lib/features/inventory_management/presentation/pages/purchase_cart_session_page.dart` (`PurchaseCartSessionPage`), `lib/features/product/offline/controllers/product_offline_controller.dart` (`ProductOfflineController.updateProduct`)

Inventory IDs: INV-PURC-027, INV-PURC-028, INV-PURC-029, INV-PURC-030, INV-PURC-031, INV-PURC-032

### US-PURC-009: Set a second unit a product is sold in
Status: Implemented

As a shop owner or employee with purchase access, I want to say that cable kept in Meter is also sold in Feet, so that billing can offer both.

Acceptance criteria:
- Success: Given the setting of US-PURC-008 is on and the sold unit is Meter, when I choose Feet under "Also Sell In", then "Feet In 1 Meter" is filled in with 3.28084 and I can change it.
- Success (price): Given a sale price for Feet, when I save, then Feet is sold at that price (US-BILL-044).
- Success (next purchase): Given the product has a second unit, when I buy it again, then the unit, its size and its own price are filled in.
- Success (remove): Given a second unit, when I choose "None" and save, then billing no longer offers it.
- Validation: Given the size is empty or 0, when I save, then "Enter How Many Feet Are In 1 Meter" is shown.
- Validation: Given a price for Feet that is not above the cost of one Feet, when I save, then "Sale price must be greater than purchase price" is shown and nothing is saved.
- Errors: None in code.
- Empty states: Given the price is left empty, when I save, then Feet is sold at the Meter price for its size. That price is shown as a hint. Given units without a fixed size between them, then the size is empty.
- Permissions: Same as adding a purchase.

Business rules:
- A product has one second unit here. It is offered only when the product is bought and sold loose, not as a pack.
- Pack units, such as Box, cannot be chosen as the second unit.
- The second unit is saved on the product, so billing also offers it on a device where the setting is off.

Source: `lib/features/inventory_management/presentation/pages/purchase_page.dart` (`_PurchasePageState._buildExtraSaleUnitFields`, `_setExtraSaleUnit`, `_extraFactorToStock`, `_purchaseUnitLink`), `lib/core/services/purchase_unit_link.dart` (`PurchaseUnitLink`), `lib/core/services/unit_catalog_service.dart` (`ProductUomConversion.salePriceFrom`, `isSaleUnit`)

Inventory IDs: INV-PURC-033, INV-PURC-034

### US-PURC-010: Keep the exact price when a purchase is edited
Status: Implemented

As a shop owner or employee with purchase access, I want a price I do not touch to stay as it is, so that editing something else does not change the cost.

Acceptance criteria:
- Success: Given a purchase with a cost of 3.3333 per unit, when I change something else and save, then the cost stays 3.3333, although the field shows 3.33.
- Success (pack): Given a purchase made in a pack, when I do not touch the pack price, then it keeps its exact value too.
- Validation: None in code for this rule.
- Errors: None in code.
- Empty states: None in code.
- Permissions: Same as editing a purchase.

Business rules:
- A price counts as changed only when the text in the field is different from the text that was first shown.

Source: `lib/features/inventory_management/presentation/pages/enhanced_purchase_screen.dart` (`_EnhancedPurchaseScreenState`)

Inventory IDs: INV-PURC-035

### US-PURC-011: Set the drug schedule of a new medicine in Add Purchase
Status: Implemented

As a shop owner or employee of a medical shop with purchase access, I want to choose the drug schedule when I add a new medicine from the purchase form, so that I do not have to open the full product form for it.

Acceptance criteria:
- Success: Given a medical shop, when I tap "+" at the product in Add Purchase, then the drawer "Add New Product" has "Drug Schedule" with None, H, H1 and X. None is chosen.
- Success (saving): Given I chose a schedule, when I tap "Add Product", then the product is saved with it, is selected on the purchase form, and the form shows the same schedule.
- Success (other shops): Given another shop type, when I open this drawer, then there is no "Drug Schedule".
- Validation: None in code. The schedule may stay on None.
- Errors: Given the product cannot be saved, for example because it already exists, when I tap "Add Product", then the error is shown and the drawer stays open.
- Empty states: Given None is chosen, when I save, then the product has no schedule.
- Permissions: None in code beyond access to the purchase form.

Business rules:
- Below the choices stands: "H1 and X need the patient name and prescription number on the bill." The texts are in the app language.
- The choice is there only after the shop details are loaded and say that the shop is a medical shop (US-SHOP-001).
- The full product form still has a free text field "Drug schedule (H / H1 / X)", for all shop types.

Source: `lib/features/inventory_management/presentation/pages/purchase_page.dart` (`_PurchasePageState._addNewProduct`, `_saveNewProduct`, `_loadPharmacyFlag`), `lib/features/inventory_management/presentation/widgets/drug_schedule_field.dart` (`DrugScheduleField`), `lib/features/product/offline/controllers/product_offline_controller.dart` (`ProductOfflineController.addProduct`), `lib/features/inventory_management/presentation/pages/enhanced_product_page.dart`

Inventory IDs: INV-PURC-036

### US-PURC-012: Change the drug schedule of a medicine while buying it
Status: Implemented

As a shop owner or employee of a medical shop with purchase access, I want to set the drug schedule of an existing medicine on the purchase form, so that its next sales follow the prescription rules.

Acceptance criteria:
- Success: Given a medical shop, when I select a product on the purchase form, then "Drug Schedule" shows None, H, H1 and X with the saved schedule of the product chosen.
- Success (saving): Given I chose another schedule, when the purchase is recorded, then the schedule is saved on the product. Before that the product is not changed.
- Success (purchase cart): Given I add products to a purchase cart, when I add the line to the cart, then the new schedule is saved on the product at that moment.
- Success (clear): Given a product with a schedule, when I choose None and save, then the product has no schedule any more.
- Success (other text): Given a schedule such as G was typed in the full product form, when I select the product, then G is shown as an extra choice and is chosen. It disappears when I choose another one.
- Success (other shops): Given another shop type, when I select a product, then there is no "Drug Schedule" on the form.
- Validation: None in code.
- Errors: Given the purchase cannot be recorded, then the schedule is not saved either.
- Errors (schedule only): Given the purchase was recorded but saving the schedule fails, then the purchase stays and no message is shown.
- Empty states: Given no product is selected, then the choice is not on the form.
- Permissions: None in code beyond access to the purchase form.

Business rules:
- The schedule belongs to the product, not to the purchase. It is saved only when it was changed here for this product and differs from the saved one.
- Upper and lower case, spaces, dots, dashes and the words "Schedule" or "Sch." make no difference: "Sch. H-1" is shown as H1.
- The form remembers a changed schedule for one product only, the last one that was changed.
- In a purchase cart, the schedule stays saved also when the line is not accepted, is removed, or the cart is never saved.
- Prices, stock and the ledger do not depend on it.
- A bill of a medical shop with an H1 or X medicine cannot be saved without a patient name and a prescription number. For H nothing is checked or shown (see Q-118).
- A bill keeps the schedule that a product had at the sale. Bills made earlier do not change.

Source: `lib/features/inventory_management/presentation/pages/purchase_page.dart` (`_PurchasePageState._buildStockEntryCard`, `_drugScheduleOf`, `_saveDrugSchedule`, `_processPurchase`), `lib/features/inventory_management/presentation/widgets/drug_schedule_field.dart` (`DrugScheduleField`), `lib/features/product/offline/controllers/product_offline_controller.dart` (`ProductOfflineController.updateProduct`), `lib/features/inventory_management/presentation/pages/purchase_cart_session_page.dart` (`PurchaseCartSessionPage`), `lib/features/billing/domain/utils/pharmacy_stock_policy.dart` (`PharmacyStockPolicy.normalizeSchedule`, `rxRequirementFor`, `checkPrescription`), `lib/features/billing/domain/utils/bill_processable_item.dart` (`BillProcessableItem.fromCartLine`)

Inventory IDs: INV-PURC-037, INV-PURC-038, INV-PURC-039

### US-PURC-013: Add a supplier while buying
Status: Implemented

As a shop owner or employee with purchase access, I want to add a supplier without leaving the purchase or the product form, so that I can go on at once.

Acceptance criteria:
- Success: Given I choose a supplier, when I tap to add one, fill in "Agency Name" and save, then "Supplier added successfully" is shown and the new supplier is chosen.
- Success (existing supplier): Given a supplier with the same name exists, when I save, then no second one is made. The existing one is chosen and "Already exists - selected the existing record" is shown.
- Validation: Given the agency name is empty, then the save button does not work. Given a contact number that does not have 10 digits, then "Enter a valid 10-digit phone number" is shown.
- Errors: Given the supplier cannot be saved, then "Error adding supplier" with the reason is shown and the form stays open.
- Empty states: None in code.
- Permissions: None in code beyond access to the form from which it is opened.

Business rules:
- Only "Agency Name" is required. "Supplier Person", the contact number and the GST number are optional. A last name is no longer asked for.
- Capital letters and extra spaces make no difference when looking for the same name.
- An older supplier with a middle name is found by its first and last name, and also by its whole name. In both cases it is chosen under its first and last name, without the middle name.
- When an existing supplier is chosen, the typed person, contact number and GST number are not saved (see Q-126).
- The GST number is not checked here. The form on the Suppliers page checks it.
- The supplier is saved without a supplier code.

Source: `lib/features/inventory_management/presentation/widgets/quick_add_party_sheet.dart` (`QuickAddPartySheet.supplier`, `_QuickAddPartyBodyState._canSave`, `_save`, `_saveSupplier`), `lib/features/inventory_management/domain/utils/quick_add_party_logic.dart` (`findPartyByName`, `partyNameKey`, `isValidOptionalMobile`), `lib/features/inventory_management/presentation/widgets/purchase_supplier_pick_sheet.dart` (`_PurchaseSupplierPickBodyState._quickAdd`), `lib/features/inventory_management/presentation/pages/purchase_page.dart`, `lib/features/inventory_management/presentation/pages/enhanced_product_page.dart`

Inventory IDs: INV-PURC-040, INV-PURC-041

### US-PURC-014: Use a new custom field in the open purchase form
Status: Implemented

As a shop owner or employee with purchase access, I want a field that I add in the settings to appear in the purchase I am entering, so that I need not start again.

Acceptance criteria:
- Success: Given the Add Purchase form with a product chosen, when I open the settings from it, add a custom field (US-PROD-003) and go back, then the field is under "More details".
- Success (enabled again): Given a field that was disabled, when I enable it there and go back, then it is in the form with the value saved on the product.
- Success (typed values): Given I had typed values in other fields, when I go back, then they are still there.
- Validation: None in code. A field marked as required may stay empty (see Q-130).
- Errors: None in code.
- Empty states: Given no product is chosen, then the form shows no custom fields. They come when a product is chosen.
- Permissions: Same as the purchase form.

Business rules:
- A new field starts with its default value. A dropdown without a default value starts with its first option.
- The values are saved on the product, not on the purchase.
- When the form was opened for a purchase cart, it has no settings button.
- When the kind of a field is changed from a choice, date or yes/no to a text or number while the form is open, its typed text is not saved (see Q-132).

Source: `lib/features/inventory_management/presentation/pages/purchase_page.dart` (`_PurchasePageState._openPurchaseSettings`, `_seedCustomFields`, `_buildCustomFieldWidgetForPurchase`), `lib/features/inventory_management/domain/utils/purchase_product_custom_fields.dart` (`PurchaseProductCustomFields`)

Inventory IDs: INV-PURC-042

### US-PURC-015: See my purchases in a table on a computer
Status: Implemented

As a shop owner or employee with purchase access, I want to see my purchases in a table on a computer, so that I can compare many of them at once.

Acceptance criteria:
- Success: Given the Purchase page on web, macOS or Windows in a window at least 980 wide, when it opens, then the purchases are rows of a table with the columns tick box, Date, Product, Batch, Company, Supplier, Quantity, Rate, Amount and Sync.
- Success (total): Given the table has purchases, then its last row "Total" shows the quantity and the amount of all purchases that match the filters and the search, not only of the open page.
- Success (pages): Given more than 50 purchases match, when I press the arrows at the bottom right, then the next or previous 50 are shown. "Showing X of Y purchases" and "Page X of Y" say where I am.
- Success (narrower window): Given a window narrower than 980, or a phone, then the purchases are cards under day headings with the number and total of each day. The table has no day headings.
- Validation: None in code.
- Errors: Given the purchases cannot be loaded, then no message appears. The list stays as it was, or empty when nothing was loaded before.
- Empty states: Given the purchases are loading, then grey lines are shown. Given there is no purchase, then "No Purchases Found" is shown. Given none matches the filters or the search, then "No Matching Purchases" and "Try adjusting your filters to see more results" are shown. The search and the filters stay above.
- Permissions: Same as the Purchase page (US-PURC-001).

Business rules:
- The amount is the total of the linked purchase invoice with GST. Without one it is quantity × purchase price. The rate is this amount divided by the quantity. The cards, the summary above and the report use the same amounts.
- Amounts have ₹, two decimals and a comma after every three digits, for example ₹100,000.00. Quantities have up to three decimals.
- The quantity is the one that was bought. Returned goods do not lower it, nor the amount.
- The total quantity is "—" when there is more than one unit and at least one is a weight or volume, such as kg, gram, litre or ml. Other units are added together, also tablets and boxes. The tooltip shows the quantity for each unit.
- A product with returned goods has "Partial Return" or "Fully Returned" by its name. The tooltip shows how much was returned and, for a partial return, how much is available.
- Batch shows the batch number with the expiry below it, for example "Exp 06/27" for June 2027. Without a batch number it is "—", with the expiry below when there is one. The tooltip has both in one line. The column is there even when entering batch numbers is switched off in Purchase Settings.
- Sync shows "Synced" or "Unsynced".
- A missing company or supplier is "—". A long name is cut, and the tooltip shows it in full.
- The date has the form 30 Dec 2026, with the time below it.
- X in "Showing X of Y purchases" is the number of rows on the open page.
- When the table does not fit, the columns become narrower and Sync has only its icon, with the word in the tooltip. When it still does not fit, the table scrolls sideways.
- The table only shows. It changes no purchase, stock or ledger entry.
- The expanded purchase view has the same table in a wide window.

Source: `lib/features/inventory_management/presentation/pages/enhanced_purchase_screen.dart` (`_EnhancedPurchaseScreenState.build`, `_buildDesktopTable`, `_buildList`, `_loadPurchasesFromLocal`), `lib/features/inventory_management/presentation/widgets/purchase_desktop_table.dart` (`PurchaseDesktopTable.build`, `_totalQuantity`, `_returnChip`), `lib/common_widgets/app_data_table.dart` (`AppDataTable`, the same table as in the other lists, US-CORE-017), `lib/features/inventory_management/presentation/widgets/purchase_list_widget.dart` (`PurchaseListWidget`, `_PurchaseListWidgetState._buildEmptyState`, `_dateHeader`, `PurchaseSummaryWidget.isWeightUnit`), `lib/features/inventory_management/domain/utils/purchase_totals_math.dart` (`PurchaseTotalsMath.displayLineTotal`, `displayUnitPrice`, `sumDisplayLineTotals`), `lib/features/inventory_management/domain/utils/purchase_batch_return_math.dart` (`PurchaseBatchReturnMath.badge`), `lib/core/ui/desktop_canvas.dart` (`DesktopCanvas.wide`), `lib/common_widgets/app_data_table.dart` (`TableCells.batch`, `batchLine`), `lib/core/printing/pharmacy_print_columns.dart` (`PharmacyPrintColumns.formatExpiry`)

Inventory IDs: INV-PURC-044, INV-PURC-045, INV-PURC-046, INV-PURC-047, INV-PURC-048, INV-PURC-049, INV-PURC-060

### US-PURC-016: Sort the purchase table
Status: Implemented

As a shop owner or employee with purchase access, I want to sort the purchase table by a column, so that I quickly find the largest, newest or a certain purchase.

Acceptance criteria:
- Success: Given the purchase table (US-PURC-015), when I press a heading, then all matching purchases are sorted by it and page 1 is shown. An arrow in the heading shows the direction.
- Success (reverse): Given the table is sorted by a column, when I press its heading again, then the order turns around.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given no purchase matches, then there are no headings.
- Permissions: Same as the Purchase page.

Business rules:
- The table starts with the newest purchase first.
- Product, Company, Supplier and Sync start from A, and Sync with the unsynced purchases. Date, Quantity, Rate and Amount start with the newest or largest.
- Batch starts with the purchases without a batch number, then short numbers before long ones, so 9 comes before 10. The expiry is not used.
- Capital and small letters count as the same.
- Purchases with an equal value keep the newest first. When the order by date is turned around, the oldest is first.
- The order is not saved. It does not change the report.

Source: `lib/features/inventory_management/presentation/widgets/purchase_desktop_table.dart` (`PurchaseDesktopTable.build`), `lib/common_widgets/app_data_table.dart` (`_AppDataTableState._sortBy`, `_sorted`, `_headCell`)

Inventory IDs: INV-PURC-050

### US-PURC-017: Search the purchase table
Status: Implemented

As a shop owner or employee with purchase access, I want to search my purchases by product or company, so that I see only the ones I need.

Acceptance criteria:
- Success: Given the purchase table (US-PURC-015), when I type in "Search product or company", then only purchases with this text in the product or company name stay, and page 1 is shown.
- Success (figures): Given a search, then the summary above, the total row and the purchase report cover only the purchases found.
- Success (clear): Given a search, when I press the cross in the field, then all purchases that match the filters are shown again.
- Validation: None in code. Spaces before and after the text, and capital or small letters, make no difference.
- Errors: None in code.
- Empty states: Given nothing is found, then "No Matching Purchases" is shown.
- Permissions: Same as the Purchase page.

Business rules:
- The search works together with the period and the supplier (US-PURC-018).
- It does not look in the supplier name, the batch number or the amount.
- The report adds "Search: <text>" to its filters.
- Only the table has this field. When the window becomes narrower than 980, the search is not applied to the cards, the summary or the report. It is applied again when the window becomes wide.

Source: `lib/features/inventory_management/presentation/widgets/purchase_desktop_table.dart` (`searchPurchases`), `lib/common_widgets/app_data_table.dart` (`_AppDataTableState._searchField`), `lib/features/inventory_management/presentation/pages/enhanced_purchase_screen.dart` (`_EnhancedPurchaseScreenState._activeSearch`, `_searchedPurchases`, `_filteredPurchases`, `_buildFilterDescription`)

Inventory IDs: INV-PURC-051, INV-PURC-052

### US-PURC-018: Filter the purchases
Status: Implemented

As a shop owner or employee with purchase access, I want to see only the purchases of a period or a supplier, so that I can check what I bought then or there.

Acceptance criteria:
- Success (period): Given the Purchase page, when I choose All, Today, Month or Year, then only purchases of that period are shown.
- Success (own dates): Given the Purchase page, when I choose Custom and pick dates in the calendar, then only purchases of these days are shown, and the button shows the dates, for example "01 Dec - 15 Dec".
- Success (supplier): Given the Purchase page, when I press the supplier button and choose a supplier, then only purchases from this supplier are shown, and the button shows the name. The window "Select Supplier" can be searched by name.
- Success (all suppliers): Given a chosen supplier, when I press its cross on the page, or "Clear" in the window, then all suppliers are shown again.
- Validation: Given the calendar, then dates before 1 January 2020 and after today cannot be chosen. Given I close it without choosing, then the filter stays as it was.
- Errors: None in code.
- Empty states: Given nothing matches, then "No Matching Purchases" is shown. Given no supplier matches the search in the window, then "No suppliers found" is shown.
- Permissions: Same as the Purchase page.

Business rules:
- The page starts with All and every supplier.
- The summary and the report follow the filters. The rules of the periods are in US-PURC-001.
- In a wide window on a computer the periods and the supplier are in one row above the table. The supplier button says "All Suppliers" until one is chosen. Every change shows page 1.
- On phones and in narrower windows they are chips above the cards, and the supplier button says "Supplier". The chosen filters are in a row "Active" below, each with a cross.
- The words Month, Year and Custom stay English in Hindi and Marathi (see Q-134).

Source: `lib/features/inventory_management/presentation/widgets/purchase_filter_widget.dart` (`PurchaseFilterWidget`, `_PurchaseFilterWidgetState._buildToolbar`, `_buildSupplierDropdown`, `_buildActiveFiltersRow`, `_showCustomDatePicker`, `_showSupplierPicker`), `lib/features/inventory_management/presentation/pages/enhanced_purchase_screen.dart` (`_EnhancedPurchaseScreenState._buildFilters`, `_filteredPurchases`), `lib/features/inventory_management/domain/utils/purchase_totals_math.dart` (`PurchaseTotalsMath.filterByPeriod`)

Inventory IDs: INV-PURC-053, INV-PURC-054

### US-PURC-019: Add up chosen purchases
Status: Implemented

As a shop owner or employee with purchase access, I want to tick some purchases in the table, so that I see what they cost together.

Acceptance criteria:
- Success: Given the purchase table (US-PURC-015), when I tick rows, then "N selected" and the sum of their amounts are shown at the bottom left, in place of "Showing X of Y purchases".
- Success (whole page): Given the table, when I tick the box in the heading, then all rows of the open page are ticked. When all of them are ticked, it unticks them.
- Success (clear): Given ticked rows, when I press "Clear", then no row is ticked.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given no purchase matches, then there are no tick boxes.
- Permissions: Same as the Purchase page.

Business rules:
- Ticking only adds up. Nothing else can be done with the ticked rows, and the report does not follow them.
- Rows stay ticked on the other pages and count in the sum.
- Ticked rows that the filters or the search hide are not counted. They are ticked again when they come back.
- Ticks are not saved.

Source: `lib/features/inventory_management/presentation/widgets/purchase_desktop_table.dart` (`PurchaseDesktopTable._amount`), `lib/common_widgets/app_data_table.dart` (`_AppDataTableState._head`, `_row`, `_checkbox`, `_footer`)

Inventory IDs: INV-PURC-055, INV-PURC-056

### US-PURC-020: Choose how the purchase table looks
Status: Implemented

As a shop owner or employee with purchase access, I want to choose the height of the rows and the columns of the purchase table, so that I see what matters to me.

Acceptance criteria:
- Success (rows): Given the purchase table (US-PURC-015), when I press "Compact", then the rows become smaller. Pressing it again makes them normal.
- Success (columns): Given the table, when I press "Columns" and remove the tick of a column, then it is hidden. Ticking it shows it again. The menu stays open.
- Success (remembered): Given I changed the look, when I open the page again on this device, then it is the same.
- Validation: Given the menu "Columns", then Product and Amount cannot be hidden.
- Errors: None in code.
- Empty states: None in code.
- Permissions: Same as the Purchase page.

Business rules:
- At first the rows are normal and all columns are shown.
- In small rows the time is only in the tooltip of the date, the expiry only in the tooltip of the batch, and the word for returned goods is beside the product name instead of below it.
- The choice is saved on the device only, for everyone who uses it.
- It does not change the columns of the report. These are in the Report Settings (US-PURC-001).

Source: `lib/features/inventory_management/presentation/widgets/purchase_desktop_table.dart` (`PurchaseDesktopTable.build`), `lib/common_widgets/app_data_table.dart` (`AppTableColumn.canHide`, `_AppDataTableState._toolbar`, `_columnsMenu`, `_loadLayout`, `_saveLayout`)

Inventory IDs: INV-PURC-057, INV-PURC-058

### US-PURC-021: Open a purchase from the table
Status: Implemented

As a shop owner or employee with purchase access, I want to open a purchase from its row, so that I can see its details or correct it.

Acceptance criteria:
- Success: Given the purchase table (US-PURC-015), when I press a row, then the details of the purchase open, with Edit and Delete at the bottom.
- Success (menu): Given the table, when I right-click a row or press it long, then a menu with View Details, Edit and Delete opens.
- Validation: Given I press the tick box of a row, then the row is ticked and the details do not open.
- Errors: None in code for opening.
- Empty states: None in code.
- Permissions: Same as the Purchase page.

Business rules:
- The details, Edit and Delete are the same as from the cards. They are not described yet, except in US-PURC-007 and US-PURC-010.

Source: `lib/common_widgets/app_data_table.dart` (`_AppDataTableState._row`), `lib/features/inventory_management/presentation/pages/enhanced_purchase_screen.dart` (`_EnhancedPurchaseScreenState._showPurchaseDetails`, `_showPurchaseContextMenu`)

Inventory IDs: INV-PURC-059
