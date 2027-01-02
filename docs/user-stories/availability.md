# Stock (STOCK)

Coverage: partial. Only the figures and layout of the stock report PDF, and the stock table on web and desktop are described here. The stock cards, correcting stock, choosing products and order quantities for the report, and the Excel file are not written yet.

### US-STOCK-001: See how much stock is low or finished in the stock report
Status: Implemented

As a shop owner or employee with access to Stock, I want the stock report to count low and finished products, so that I see at once what to order.

Acceptance criteria:
- Success: Given the selected products, when I make the stock report as PDF, then page 1 shows Products, Total Units, Low Stock, Out Of Stock and, in a black box, Stock Value.
- Success (totals): Given the columns Stock, Stock Value or Order Qty are shown, then the last row has their totals. Order Qty has a total only when it is above 0.
- Success (shop): Given the shop details are on this device, then the report has the name of the shop.
- Validation: Given no product is selected, then the report is not made and a message asks to select at least one.
- Errors: Given the report cannot be made, then a message starting with "Error" is shown.
- Empty states: None in code.
- Permissions: Same as the Stock page.

Business rules:
- Low Stock means above 0 and at most 10. The low stock limit of a single product is not used here (Q-114). Out Of Stock means 0 or less.
- The settings decide which columns are shown. Their order is fixed. If all are off, the PDF has #, Product Name, Stock and Status.
- The column "Batch" follows the product name, in the PDF and in the Excel (CSV) file. It has the batches that still have stock, separated by commas, or "-" without one. It is on at first, also for shops that saved their columns earlier, and can be switched off in the settings.
- With more than 7 columns the page is landscape, otherwise portrait. With the columns that are on at first there are 8, so the page is landscape.
- The page layout follows US-REPT-002. On web and desktop the preview fills the whole window (US-REPT-004).

Source: `lib/core/services/inventory_report_service.dart` (`InventoryReportService._buildPdf`, `getStockStatus`), `lib/features/availability/presentation/pages/report_preview_screen.dart` (`_ReportPreviewScreenState._generateReport`), `lib/core/printing/report_layout.dart` (`ReportLayout.tableReport`), `lib/core/services/stock_report_settings_service.dart` (`StockReportSettingsService`), `lib/features/inventory_management/domain/utils/report_batch_numbers.dart` (`ReportBatchNumbers.inStock`, `ofProduct`)

Inventory IDs: INV-STOCK-001, INV-STOCK-002, INV-STOCK-003, INV-STOCK-004

### US-STOCK-002: See my stock in a table on a computer
Status: Implemented

As a shop owner or employee with access to Stock, I want the stock in a table on a computer, so that I see first what needs attention.

The rules of every table (sorting, pages, Compact, Columns) are in US-CORE-017, US-CORE-018 and US-CORE-020.

Acceptance criteria:
- Success: Given the Stock page in a wide window, when it opens, then each product is a row with Product, Batch, Company, Code, Rack, Status, Pack, Stock and Stock Value.
- Success (first): Given the page opens, then products with expired stock are first, then those out of stock, then low stock, then the others, each group from A to Z.
- Success (filters): Given All, In Stock, Low Stock, Out of Stock and EXPIRED in the bar, each with its number of products, when I press one, then only these products are shown.
- Success (search): Given a text in the search, then products stay with it in the name or a company.
- Success (batch): Given a product with more than one batch, then Batch shows the oldest one with its expiry, and "+1", "+2" and so on for the others. The tooltip lists every batch with its number, expiry and quantity.
- Success (total): Given the table, then the total of Stock Value is for the products shown.
- Validation: None in code.
- Errors: None in code for the table.
- Empty states: Given no product is shown without a search, then "No products found" and "Add products to see inventory" are shown. Given none matches a search, then "No products match your search" and "Try a different search term" are shown.
- Permissions: Same as the Stock page.

Business rules:
- Low stock is above 0 and up to the low stock limit of the product, or 10 when it has none.
- Status shows that the stock expired when at least one batch of the product has passed its expiry date and still has stock. Otherwise it is Out of Stock, Low Stock or In Stock. A product with expired stock is still counted and shown in the filter of its quantity too, for example In Stock.
- The numbers on the filters and the figures above the table are for all products, not only for the search.
- The oldest batch is the one bought first, not the one that expires first. A batch without a number is called "Batch 1", "Batch 2" and so on, as in the opened row. The expiry has the form "Exp 06/27". In small rows it is only in the tooltip.
- A product without a batch shows "—". Used up batches are not shown.
- Batch is sorted by the name of the oldest batch. Products without a batch come first, then short numbers before long ones.
- The search does not look in the batch number.
- Product and Stock cannot be hidden.
- The stock report has the products that match the filter and the search, and does not follow the order of the table.

Source: `lib/features/availability/presentation/pages/availability_page.dart` (`_AvailabilityPageState._buildStockTable`, `_applyGroupedFilters`, `_groupIsLowStock`, `_buildPageHeader`, `_openPreviewScreen`), `lib/features/inventory_management/domain/entities/grouped_product.dart` (`GroupedProduct.lowStockThreshold`, `hasExpiredStock`, `buildFromBatches`, `ProductSubEntry.batchNumber`), `lib/common_widgets/app_data_table.dart` (`TableCells.batch`, `batchLine`)

Inventory IDs: INV-STOCK-005, INV-STOCK-006, INV-STOCK-007, INV-STOCK-008, INV-STOCK-011

### US-STOCK-003: See the batches of a product in the stock table
Status: Implemented

As a shop owner or employee with access to Stock, I want to open a product in the stock table, so that I see how much is in each batch.

Acceptance criteria:
- Success: Given the stock table (US-STOCK-002), when I press a row, then its batches open below it. Each has "Batch 1", "Batch 2" and so on with the company, the quantity, and a small line with the batch number, expiry, rack and code. Pressing the row again closes them.
- Success (several): Given one row is open, when I press another, then both are open.
- Success (buttons): Given an open row, when I press "+ Add stock" or "Adjust", then the page to add a purchase opens.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given a batch without one of these details, then that detail is left out. Given it has none, then there is no small line.
- Permissions: Same as the Stock page.

Business rules:
- Both buttons open the same page (see Q-141).
- The batches, their small line and the buttons are the same as on the cards of a phone.

Source: `lib/features/availability/presentation/pages/availability_page.dart` (`_AvailabilityPageState._toggleBatches`, `_buildBatches`)

Inventory IDs: INV-STOCK-009, INV-STOCK-010
