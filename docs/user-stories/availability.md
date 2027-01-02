# Stock (STOCK)

Coverage: partial. Only the figures and layout of the stock report PDF are described here. The stock list, its filters, correcting stock, choosing products and order quantities for the report, and the Excel file are not written yet.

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
