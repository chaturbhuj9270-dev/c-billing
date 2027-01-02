# Orders (EVNT)

Coverage: partial. Creating and changing orders, order charges, the schedule of an order, older event bookings, the order list and its report, the order table on web and desktop, cancelling, custom fields, the bill type, the wording and adding products are described here. The GST choice for a whole order, creating a product from the order page, the payment QR of an order, sharing and printing, deleting an order and sync are not written yet.

The app shows only "orders". Bookings that were saved as an event by an older version are still stored as events, and so is every order with order charges or schedule items. The user sees them all as orders.

Phone reminders of orders are described in US-CORE-004.

### US-EVNT-001: Create an order
Status: Implemented

As a shop owner or employee with access to Orders, I want to book an order with products, charges and an advance, so that I know what to deliver and what is still due.

Acceptance criteria:
- Success: Given the order list, when I tap New Order, fill in the form and tap Save Order, then the order is saved on the device with status Pending, "Order saved" is shown and it is sent to the server in the background.
- Success (web and desktop): Given the Orders section on web, Windows or macOS, when I tap New Order in the page heading, then the order form opens.
- Success (no type): Given a new order, when the form opens, then there is no choice between event and sales order. The app chooses the stored kind itself.
- Success (order charges): Given the "Order Charges" card on the form, when I type an amount in "Additional Order Charges", then it is added to the total and the due.
- Success (charges): Given an extra service such as labour, when I add it under other service charges with a description and an amount, then it is added to the total.
- Success (schedule): See US-EVNT-014.
- Validation: Given no customer name, when I save, then "Customer name is required" is shown and the customer fields open. Given no order name, then "Name is required" is shown.
- Validation (advance): Given an advance higher than the total, when I type it, then it is lowered to the total and "Advance cannot be greater than total amount" is shown. While the total is 0, the field is emptied with the same message.
- Validation (total lowered later): Given the total becomes lower than the advance already typed, when I save, then "Advance cannot be greater than total amount" is shown and the order is not saved.
- Errors: Given the order cannot be saved on the device, when I save, then a message starting with "Error saving order" is shown and the form stays open with what I entered.
- Empty states: Given no products and no charges, when I save, then the order is saved with total 0. Given no amount for the advance or the order charges, then the field is empty and shows "Enter amount" instead of 0.
- Permissions: Given an employee without the Orders module, when they use the app, then Orders is not offered. There is no separate permission to add an order.

Business rules:
- Total = products (after discount, with GST as set) + order charges + charges of all schedule items + other service charges. Due = total - advance.
- An order with order charges above 0 or at least one schedule item is stored as an event. Any other new order is stored as a sales order. The user does not see this.
- The advance and the order charges accept at most 2 decimals.
- The delivery date starts at 7 days from today, at 10:00. A new order cannot get a past date; the last date is 2 years (730 days) from today.
- Saving an order writes nothing to the customer ledger. The due stays on the order and is added to what the customer owes for as long as the order is not cancelled or converted to a bill.

Source: `lib/features/event_order/presentation/pages/event_order_screen.dart` (`EventOrderScreen`, `_EventOrderScreenState._saveOrder`, `_onAdvanceChanged`, `_buildFormBody`, `_buildEventChargesSection`, `_buildTextField`, `_amountText`), `lib/features/event_order/presentation/cubit/event_order_cubit.dart` (`EventOrderCubit.createEventOrder`), `lib/features/event_order/offline/controllers/event_order_offline_controller.dart` (`EventOrderOfflineController.addEventOrder`), `lib/features/event_order/domain/utils/event_order_math.dart` (`EventOrderMath.computeTotalAmount`, `storedTypeFor`, `clampAdvanceAmount`, `isAdvanceWithinTotal`, `countsInBooks`), `lib/core/access/app_module.dart` (`AppModule.events`), `lib/features/event_order/presentation/pages/event_order_list_page.dart` (`EventOrderScreenActions.add`, `_navigateToCreate`), `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` (`_webHeaderAction`)

Inventory IDs: INV-EVNT-001, INV-EVNT-002, INV-EVNT-003, INV-EVNT-004, INV-EVNT-009, INV-EVNT-033, INV-EVNT-034, INV-EVNT-037

### US-EVNT-002: Change a saved order
Status: Implemented

As a shop owner or employee with access to Orders, I want to change a saved order, so that it follows what the customer agreed.

Acceptance criteria:
- Success: Given an order in the list, when I tap it, change something and tap Update Order, then the change is saved, the total and due are calculated again and "Order updated" is shown.
- Success (already sent to the server): Given an order that was already sent to the server, when I change it, then the change is saved on the device and sent to the server again.
- Validation: Same checks as for a new order (US-EVNT-001).
- Errors: Given the order is no longer on the device when I tap Update Order, then "Error saving order" with "Order not found" is shown and the form stays open.
- Errors (other): Given the order is found but the change cannot be saved, when I tap Update Order, then a message starting with "Error saving order" is shown and the form stays open.
- Success (clearing): Given I clear the description, place, notes or customer address, when I save, then the field is saved empty and the old text is no longer printed.
- Empty states: None in code.
- Permissions: Same as US-EVNT-001.

Business rules:
- An order can be opened and changed whatever its status is, also when it is cancelled.
- An order stored as an event stays an event, also when its order charges and schedule items are removed. An order stored as a sales order becomes an event when order charges or schedule items are added.
- If an order stored as a sales order has order charges or schedule items that were never part of its total, they are not shown when it is opened, so its due does not go up. Saving the order removes them.
- An order with a past delivery date keeps that date; a new date cannot be before it.

Source: `lib/features/event_order/presentation/pages/event_order_screen.dart` (`_EventOrderScreenState._saveOrder`, `_loadExistingOrder`, `_buildDatePicker`), `lib/features/event_order/presentation/cubit/event_order_cubit.dart` (`EventOrderCubit.resolveLocalOrderId`, `updateEventOrder`), `lib/features/event_order/offline/controllers/event_order_offline_controller.dart` (`EventOrderOfflineController.updateEventOrder`), `lib/features/event_order/domain/utils/event_order_cancel_math.dart` (`EventOrderCancelMath.tryParseLocalId`), `lib/features/event_order/domain/utils/event_order_math.dart` (`EventOrderMath.storedTypeFor`)

Inventory IDs: INV-EVNT-005, INV-EVNT-006, INV-EVNT-035, INV-EVNT-036

### US-EVNT-003: Keep the amounts of an older event booking
Status: Implemented

As a shop owner, I want bookings that were saved as an event earlier to keep their schedule and amounts, so that the due of my customers stays right.

Acceptance criteria:
- Success: Given an older event booking with schedule items or order charges, when I open it, then the normal order form opens with its order charges filled in, and with the Schedule switch on when it has schedule items.
- Success (save): Given such a booking of 500 order charges and one schedule item of 300 with 400 advance, when I change only its name and save, then the total stays 800 and the due 400.
- Validation: Same as US-EVNT-001 and US-EVNT-014.
- Errors: Same as US-EVNT-002.
- Empty states: Given an older event booking without schedule items and without order charges, when I open it, then the Schedule switch is off and the order charges field is empty.
- Permissions: Same as US-EVNT-001.

Business rules:
- The total is calculated as for every order (US-EVNT-001).
- An older event booking stays stored as an event, whatever is changed on it.

Source: `lib/features/event_order/presentation/pages/event_order_screen.dart` (`_EventOrderScreenState._loadExistingOrder`, `_buildGrandTotalSection`), `lib/features/event_order/domain/utils/event_order_math.dart` (`EventOrderMath.computeTotalAmount`, `storedTypeFor`), `lib/features/event_order/domain/entities/event_order.dart` (`OrderType`)

Inventory IDs: INV-EVNT-007

### US-EVNT-004: Find an order in the list
Status: Implemented

As a shop owner or employee with access to Orders, I want to filter and search the orders, so that I find the right one quickly.

Acceptance criteria:
- Success: Given the order list, when it opens, then all orders of all dates are shown, newest entry first, older event bookings included.
- Success (status): Given the chips All, Pending, Confirmed and Cancelled with their numbers, when I tap one, then only orders with that status are shown. Tapping it again, All or "Clear status" shows every status.
- Success (date): Given the date chips, when I tap one, then only orders with a delivery date in that period are shown.
- Success (search): Given a search text, when I type it, then orders are shown with that text in the order name, customer name or phone number. The chosen status and date stay active.
- Validation: None in code.
- Errors: Given the orders cannot be read, when the list opens, then "Error loading orders", "Please try again" and a retry button are shown. Retry loads all orders without the search text.
- Empty states: Given nothing matches, when the list is shown, then it says "No orders found" and "Tap + to create your first order". While loading, a progress circle is shown, or grey lines in the table on a computer.
- Permissions: Same as US-EVNT-001.

Business rules:
- There is no filter for event or sales order.
- The numbers on the status chips count all orders that match the search text, whatever date or status is chosen. The number next to the search field counts the orders that are shown.
- Date chips: All, This Week, Next Week, Today, This Month, Next Month, This Year, Passed, Custom. A week starts on Monday. Passed means a delivery date before today.
- In Progress, Delivered and Converted to Bill have no chip. No screen changes an order to Confirmed (see Q-056).
- In a wide window on a computer the search and the dates are in the bar of the table (US-EVNT-015). There is no "Clear status" and no number next to the search field; "Showing X of Y" is below the table. The search keeps the cursor while the orders load.

Source: `lib/features/event_order/presentation/pages/event_order_list_page.dart` (`EventOrderListPage`, `_EventOrderListPageState._buildStatsSection`, `_buildSearchAndFilters`, `_buildOrdersTable`, `_visibleOrders`, `_onStatusFilterChanged`, `_getDateRange`, `_buildEmptyState`, `_buildErrorState`), `lib/features/event_order/presentation/cubit/event_order_cubit.dart` (`EventOrderCubit.loadEventOrders`), `lib/features/event_order/offline/controllers/event_order_offline_controller.dart` (`EventOrderOfflineController.searchEventOrders`, `getAllEventOrders`)

Inventory IDs: INV-EVNT-010, INV-EVNT-011, INV-EVNT-012, INV-EVNT-013, INV-EVNT-014

### US-EVNT-005: Make a report of the listed orders
Status: Implemented

As a shop owner or employee with access to Orders, I want a PDF of the orders I see in the list, so that I can print or share it.

Acceptance criteria:
- Success: Given orders in the list, when I tap the report button and then "Preview & Generate PDF", then a PDF titled "Orders Report" opens in the preview.
- Success (end of the report): Given the shop has bank details, a payment QR or a signature, when the report is made, then they are printed once, after the last order, with lines for "Customer Signature" and "Authorized Signatory".
- Validation: Given no order matches the filters, when the "Generate Order Report" sheet is open, then the button does not work.
- Errors: Given the report cannot be made, when that happens, then an error message is shown. Making the PDF may take 45 seconds and saving it 15 seconds.
- Empty states: Given the list has no orders at all, when I look at the report button, then it does nothing.
- Permissions: Same as US-EVNT-001.

Business rules:
- The report has the orders that match the search text, status and date chosen in the list.
- Columns: Sr, Date, Name, Customer, Contact, Status, Total, Advance, Due.
- Cancelled orders in the list are also counted in the totals.
- Page 1 shows the number of orders, how many are Confirmed, Pending, Delivered and Cancelled, and the Advance, Due and Total. The Total is the last figure, in a black box. The last row has the same three totals.
- Amounts have 2 decimals. The page layout follows US-REPT-002.
- On web and desktop the preview fills the whole window (US-REPT-004).
- Unlike the other reports, it asks the server for the shop details first and then uses the copy on the device (US-PRNT-006).

Source: `lib/features/event_order/presentation/pages/event_order_list_page.dart` (`_EventOrderListPageState._showReportBottomSheet`), `lib/features/event_order/data/services/event_order_report_pdf_generator.dart` (`EventOrderReportPdfGenerator.generate`, `_closing`), `lib/core/printing/report_layout.dart` (`ReportLayout.tableReport`)

Inventory IDs: INV-EVNT-015

### US-EVNT-006: Cancel an order
Status: Implemented

As a shop owner or employee with access to Orders, I want to cancel an order and give the advance back, so that the customer no longer owes the due.

Acceptance criteria:
- Success (advance returned): Given an order of a saved customer with an advance, when I cancel it with a reason and "Return advance to customer" ticked, then the order becomes Cancelled, the advance is credited once in the customer ledger as "Order cancel advance refund: <order name> — <reason>" and "Order cancelled. Advance credited to customer." is shown.
- Success (advance kept): Given I remove the tick, when I cancel, then nothing is written to the ledger and "Order cancelled" is shown.
- Validation: Given no reason, when I confirm, then "Please enter a reason" is shown.
- Errors: Given the credit cannot be written or the order is not found, when I confirm, then the order stays open and "Could not cancel order" is shown.
- Empty states: Given an order without an advance, when the window opens, then there is no tick box for the advance.
- Permissions: Same as US-EVNT-001. There is no separate permission to cancel.

Business rules:
- The tick box is on by default when the advance is more than 0.009.
- A cancelled order or an order converted to a bill cannot be cancelled.
- Cancelling removes the due from what the customer owes without a ledger entry.
- For an order without a linked customer nothing is credited, but the message still says it was (see Q-055).

Source: `lib/features/event_order/presentation/pages/event_order_list_page.dart` (`_EventOrderListPageState._confirmCancel`), `lib/features/event_order/presentation/cubit/event_order_cubit.dart` (`EventOrderCubit.cancelEventOrder`), `lib/features/event_order/domain/utils/event_order_cancel_math.dart` (`EventOrderCancelMath.canCancel`, `refundableAdvance`), `lib/features/customer/offline/controllers/customer_transaction_offline_controller.dart` (`CustomerTransactionOfflineController.addEventAdvanceRefundTransaction`)

Inventory IDs: INV-EVNT-016, INV-EVNT-017

### US-EVNT-007: Use own fields on orders
Status: Implemented

As a shop owner or employee with access to Orders, I want my own extra fields on the order form, so that I can note what matters in my shop.

Acceptance criteria:
- Success (set up): Given order settings, when I open Custom Fields and add a column with a name and a data type, then it is saved for the shop.
- Success (fill in): Given at least one active field, when I open a new or saved order, then a "Custom Fields" section is shown on every order.
- Success (schedule fields): Given Custom Fields, when I open it, then there are always two tabs, Order and Schedule, and for a new column I choose which of the two it is for. Schedule fields are shown in the window of a schedule item.
- Validation: Given a required text, number, decimal or dropdown field is empty, when I save the order, then "Required" is shown and the order is not saved.
- Validation (gap): Given a required date field is empty, or a required field of a schedule item, when I save, then it is saved without a warning (see Q-053).
- Validation (column): Given no name, when I save the column, then "Please enter a column name" is shown. For a dropdown without options it is "Please enter dropdown options".
- Errors: Given the server cannot be reached, when I add a column, then it is kept on the device. No message about the server is shown.
- Empty states: Given no order fields, when I open Custom Fields, then "No Order Columns" and "Add First Column" are shown. The order form then has no such section.
- Permissions: Same as US-EVNT-001.

Business rules:
- Data types: Text, Number (Integer), Decimal Number, Date, Dropdown, Yes/No.
- A field can be edited, disabled, enabled, deleted and moved. A disabled field is not shown on the form.
- A default value is filled in. A dropdown without a default starts with its first option, a Yes/No field with No.
- A required field also stops the saving of an order that was made before the field existed, until it is filled in.

Source: `lib/features/event_order/presentation/pages/event_order_custom_columns_page.dart` (`EventOrderCustomColumnsPage`), `lib/features/event_order/presentation/pages/event_order_screen.dart` (`_EventOrderScreenState._buildFormBody`, `_buildCustomFieldWidget`, `_initializeCustomFieldControllers`, `_collectCustomData`, `_buildDialogCustomField`), `lib/core/services/event_order_settings_service.dart` (`EventOrderSettingsService`)

Inventory IDs: INV-EVNT-018, INV-EVNT-019, INV-EVNT-020

### US-EVNT-008: Choose the bill type for orders
Status: Implemented

As a shop owner or employee with access to Orders, I want to choose how an order is printed, so that it suits my printer.

Acceptance criteria:
- Success: Given order settings, when I tap POS Printer or Normal Bill, then it is saved at once and "Settings saved successfully" is shown.
- Validation: None in code.
- Errors: Given the choice cannot be saved, when I tap it, then no message is shown.
- Empty states: Given nothing was chosen before, when settings open, then Normal Bill is selected.
- Permissions: Same as US-EVNT-001.

Business rules:
- The settings page has only the bill type and Custom Fields. The former choice between showing event bookings and sales orders (Display Mode) is gone.
- The choice is kept on this device only.

Source: `lib/features/event_order/presentation/pages/event_order_settings_page.dart` (`EventOrderSettingsPage`), `lib/features/event_order/data/services/event_order_format_settings.dart` (`EventOrderFormatSettings`)

Inventory IDs: INV-EVNT-021

### US-EVNT-009: See every booking named as an order
Status: Implemented

As a shop owner, I want the app, the printed papers and the payment QR to say "order" everywhere, so that I and my customers see one clear word.

Acceptance criteria:
- Success (invoice): Given any order, also an older event booking, when its invoice is printed, then the title is "ORDER INVOICE".
- Success (receipt lines): Given any order with order charges or schedule items, when it is printed as a POS receipt, then the charges are listed as "Order Charges" and each schedule item by its name and date.
- Success (A4): Given any order with a schedule, when it is printed on A4, then the table is titled "ORDER SCHEDULE" and ends with "SCHEDULE TOTAL".
- Success (QR): Given the payment QR of an order, when it is shown, then the sheet and the payment note say "Order" with the order name.
- Success (languages): Given English, Hindi or Marathi, when I use the app, then the menu and pages use the word for order, delivery date and schedule.
- Validation: None in code.
- Errors: None in code.
- Empty states: None in code.
- Permissions: None in code.

Business rules:
- Only the wording is changed. The stored kind, amounts and texts of older bookings are not.

Source: `lib/features/event_order/data/services/event_order_pdf_service.dart` (`EventOrderPdfService.createPrintData`, `generateA4EventOrderPdf`, `shareOrderAsPdf`, `printOrder`), `lib/features/event_order/presentation/widgets/event_order_payment_qr_sheet.dart` (`showEventOrderPaymentQrSheet`), `lib/core/localization/english.dart` (`EnglishLocalization`), `lib/core/localization/hindi.dart` (`HindiLocalization`), `lib/core/localization/marathi.dart` (`MarathiLocalization`)

Inventory IDs: INV-EVNT-022

### US-EVNT-010: Add a product to an order by code or barcode
Status: Implemented

As a shop owner or employee with access to Orders, I want to type or scan a code, so that a product is on the order at once.

Acceptance criteria:
- Success (code): Given the Add Items card, when I type a product code and wait 0.3 seconds or confirm, then 1 of the product is added, "Added: <product name>" is shown and the field is empty again.
- Success (barcode in the field): Given the field, when I type a barcode or a USB scanner types it, then the product with that barcode is added in the same way.
- Success (scan button): Given a product with stock, when I tap the scan button and scan its barcode, then 1 of the product is added.
- Validation (scan button): Given a product without stock, when I scan it with the scan button, then "Out of stock! <product name>" is shown and it is not added. The code field and the drawer do add it (see Q-059).
- Success (again): Given the product is already on the order, when I add it again, then its quantity goes up by 1 and there is no second line. This also holds for a product that was not yet sent to the server.
- Errors: Given an unknown code, when I confirm it, then "Product #<code> not found" is shown.
- Empty states: Given an empty field, when I confirm, then nothing happens.
- Permissions: Same as US-EVNT-001.

Business rules:
- A number is first looked up as a product code, then as a barcode.
- One stock unit is added at its sale price, without a discount. A product without a sale price is added at 0. With the scan button, the barcode of a purchase batch gives the sale price of that batch.
- The "+" of the card creates a new product and adds it to the order.

Source: `lib/features/event_order/presentation/pages/event_order_screen.dart` (`_EventOrderScreenState._buildAddItemsCard`, `_productByCode`, `_onProductCodeChanged`, `_lookupProductByCode`, `_addProductEntityToOrder`, `_addScannedProductToOrder`, `_isProduct`, `_showQuickAddProduct`), `lib/features/billing/presentation/widgets/barcode_scanner_sheet.dart` (`BarcodeScannerSheet`)

Inventory IDs: INV-EVNT-023, INV-EVNT-024

### US-EVNT-011: Add several products from the Add Items drawer
Status: Implemented

As a shop owner or employee with access to Orders, I want a product list that stays open, so that I can add several products in one go.

Acceptance criteria:
- Success: Given the Add Items card, when I tap the search button, then a drawer lists the products with code, name, company, price and stock.
- Success (several): Given the drawer, when I add a product, then the drawer stays open, the product shows a tick with its quantity on the order, and the number of items at the bottom goes up. Done closes the drawer.
- Success (change): Given a product that is already on the order, when I tap it, then I can change or delete its line.
- Success (search): Given a search text, when I type it, then products are shown with it in the name, company, category, composition, storage place or barcode, or with exactly that product code.
- Validation: See US-EVNT-012.
- Errors: Given the sales cannot be counted, when the drawer opens, then it is in A-Z order and no message is shown.
- Empty states: Given nothing matches, when I search, then "No products found" is shown.
- Permissions: Same as US-EVNT-001.

Business rules:
- Best sellers come first and the 10 best have the "Top" label, as in billing (US-BILL-016, US-BILL-017). The bills are counted when the order form opens.
- Products without stock are listed and can be ordered. An order does not take anything from stock.
- For a product with several units, the price of the stock unit and of the largest unit are shown.
- A product is on the order as soon as it is confirmed. Cancel in the drawer only closes it and does not take products off.
- The "+" in the drawer closes it and opens the form for a new product.

Source: `lib/features/event_order/presentation/widgets/order_add_items_sheet.dart` (`OrderAddItemsSheet`), `lib/features/event_order/presentation/pages/event_order_screen.dart` (`_EventOrderScreenState._showProductSelectionSheet`, `_loadProductBillCounts`), `lib/features/billing/domain/utils/billing_product_ranking.dart` (`BillingProductRanking`)

Inventory IDs: INV-EVNT-025, INV-EVNT-026

### US-EVNT-012: Choose unit, quantity, price and discount of an ordered product
Status: Implemented

As a shop owner or employee with access to Orders, I want to order in the unit and at the price I agreed, so that the total is right.

Acceptance criteria:
- Success: Given a product in the drawer, when I tap it, then a window asks for quantity, rate and discount % and shows the total. "Add to Order" puts it on the order.
- Success (unit): Given a product sold per Tablet and per Strip of 10, when I order 2 Strip at 50, then the order has 20 Tablet and the total is 100.
- Success (other unit): Given 20 Tablet, when I tap Strip, then the quantity becomes 2 and the rate is that of a Strip.
- Success (saved line): Given a product on the order, when I open the window, then its own quantity, rate and discount are filled in, and Update and Delete are offered.
- Validation: Given a quantity of 0, a rate of 0 or a discount above 100, when I look at the window, then it cannot be confirmed. For the quantity "Please enter a valid number" is shown.
- Errors: None in code.
- Empty states: Given a product with one unit, when the window opens, then there is no choice of unit. Given no price or no discount, then that field is empty and shows a light 0 as a placeholder, which does not have to be deleted first.
- Permissions: Same as US-EVNT-001.

Business rules:
- Units offered: the stock unit, the middle units and the pack, from small to large. The window starts with the stock unit.
- The order always keeps whole stock units, with the rate per stock unit = rate / number of stock units in the chosen unit. There are no fractional quantities (at most 6 digits) and no choice of batch.
- When another unit is chosen and the quantity does not fit in whole units, it starts at 1. A rate that was typed is replaced by the price of the new unit.
- A larger unit uses its own sale price. Without one, it is the price of the stock unit x the number inside.
- Total in the window = quantity x rate, less the discount. GST that is added on top is not in it.

Source: `lib/features/event_order/presentation/widgets/order_add_items_sheet.dart` (`showOrderQuantityDialog`, `orderUnitsOf`), `lib/core/services/pack_unit_conversion.dart` (`PackUnitConversion.sellPricePerBaseUnit`), `lib/core/services/unit_chain.dart` (`UnitChain.midLevels`)

Inventory IDs: INV-EVNT-027, INV-EVNT-028

### US-EVNT-013: Change the products on an order
Status: Implemented

As a shop owner or employee with access to Orders, I want to correct the products on the form, so that the order is right before I save it.

Acceptance criteria:
- Success (quantity): Given a line in the Order Items card, when I type a quantity or tap - or +, then the line and the totals change at once.
- Success (price): Given a line, when I tap its price, then the window of US-EVNT-012 opens.
- Success (GST): Given a product with GST, when I switch GST off on its line, then no GST is counted for that line.
- Success (remove): Given a line, when I swipe it to the left, or tap - at quantity 1, then it is removed without a question.
- Success (remove all): Given lines on the order, when I tap the bin of the card, then I am asked first, and Delete removes all lines.
- Validation: Given I leave the quantity empty or 0, when I leave the field, then the last quantity comes back.
- Errors: None in code.
- Empty states: Given no products, when I look at the form, then the Order Items card is not shown.
- Permissions: Same as US-EVNT-001.

Business rules:
- Lines are numbered. Below them are the number of lines and the total of the products, with GST as set.
- The changes are saved only with Save Order or Update Order.
- The card says "Stock deducted when converted to bill", but no screen converts an order to a bill (see Q-058).

Source: `lib/features/event_order/presentation/pages/event_order_screen.dart` (`_EventOrderScreenState._buildOrderItemsCard`, `_buildInlineOrderItemRow`, `_showEditProductDialog`, `_applyLine`, `_clearOrderItems`), `lib/features/event_order/presentation/widgets/order_add_items_sheet.dart` (`OrderQuantityField`), `lib/features/event_order/domain/entities/order_item.dart` (`OrderItem.copyWith`)

Inventory IDs: INV-EVNT-029, INV-EVNT-030, INV-EVNT-031

### US-EVNT-014: Add a schedule to an order
Status: Implemented

As a shop owner or employee with access to Orders, I want to switch on a schedule for an order, so that I can plan parts such as setup or delivery with their own date and charges.

Acceptance criteria:
- Success (switch on): Given a new or saved order, when I turn on the switch of the Schedule card, then I can add schedule items with the "+" button.
- Success (add): Given the window "Add Schedule Item", when I enter a name, charges, date and time and confirm, then the item is on the order and its charges are added to the total and the due.
- Success (change): Given a schedule item, when I edit or delete it from its menu, then the total follows. Before deleting, "Delete Schedule Item?" is asked.
- Success (switch off): Given schedule items, when I turn the switch off, then "Delete <number> items?" is asked. Delete removes all items and their charges from the total. Cancel keeps the switch on and the items.
- Success (row): Given a small phone, when I look at a schedule item, then its full date and time are shown on one line.
- Validation: Given an item without a name, when I confirm it, then "Please enter a name" is shown.
- Errors: Same as US-EVNT-001.
- Empty states: Given the switch is off, when I look at the card, then it says "Turn on to add schedule items with their own date and charges". Given it is on without items, then it says "Nothing scheduled".
- Permissions: Same as US-EVNT-001.

Business rules:
- The switch is off on a new order. On a saved order it is on when the order has schedule items that count in its total.
- Turning the switch off without items asks nothing.
- The date and time start as the delivery date and time of the order. The last date is 730 days from today. A new item cannot get a past date.
- "Charges *" is marked as required, but an item without charges is accepted and counts as 0 (see Q-060).
- The changes are saved only with Save Order or Update Order.

Source: `lib/features/event_order/presentation/pages/event_order_screen.dart` (`_EventOrderScreenState._setSchedule`, `_confirmRemoval`, `_buildSubEventsSection`, `_showSubEventDialog`), `lib/features/event_order/domain/utils/event_order_math.dart` (`EventOrderMath.computeTotalAmount`, `storedTypeFor`), `lib/core/localization/english.dart` (`EnglishLocalization`)

Inventory IDs: INV-EVNT-008, INV-EVNT-032

### US-EVNT-015: See my orders in a table on a computer
Status: Implemented

As a shop owner or employee with access to Orders, I want my orders in a table on a computer, so that I see total, advance and due of all of them.

The rules of every table (sorting, pages, ticking, Compact, Columns) are in US-CORE-017 to US-CORE-020. The search and the filters are in US-EVNT-004.

Acceptance criteria:
- Success: Given the Orders page in a wide window, when it opens, then each order is a row with Delivery Date, Order, Customer with the phone number below, Status, Total, Advance, Due, Sync and Actions. The newest entry is first.
- Success (totals): Given the table, then Total, Advance and Due have the sums of the orders shown.
- Success (buttons): Given a row, when I press its invoice or print button, then the invoice opens or the order is printed, as from the card.
- Success (more): Given the three dots at the end of a row, when I press them, then a menu has Scan QR, Share, Cancel order (US-EVNT-006) and Delete.
- Success (open): Given a row, when I press it, then the order opens for editing.
- Validation: Given an order that is cancelled or converted to a bill, then the menu has no "Cancel order".
- Errors: Given the orders cannot be read, then the error of US-EVNT-004 is in place of the table.
- Empty states: Same words as in US-EVNT-004.
- Permissions: Same as US-EVNT-001.

Business rules:
- Cancelled orders are counted in the sums, as in the order report (US-EVNT-005). Their due is grey instead of red.
- Below the order name is the number of schedule items and products. The tooltip of the status Cancelled shows the reason.
- While a document of an order is being made, its buttons show a progress circle.
- Order, Total, Due and Actions cannot be hidden. There is no menu on a right-click.

Source: `lib/features/event_order/presentation/pages/event_order_list_page.dart` (`_EventOrderListPageState._buildOrdersTable`, `_orderButtons`, `_visibleOrders`), `lib/features/event_order/domain/utils/event_order_cancel_math.dart` (`EventOrderCancelMath.canCancel`)

Inventory IDs: INV-EVNT-038, INV-EVNT-039, INV-EVNT-040, INV-EVNT-041
