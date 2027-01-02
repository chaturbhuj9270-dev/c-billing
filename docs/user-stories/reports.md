# Reports (REPT)

Coverage: partial. Only the content of the Orders report, the common page layout of the report PDFs, the total of the Customers report, the report preview on web and desktop, and the batch number in the reports with goods are described here. The content of the other reports, choosing a period and export are not written yet.

### US-REPT-001: See the orders of a period in a report
Status: Implemented

As a shop owner, I want a report of all orders in a period, so that I can check what was booked.

Acceptance criteria:
- Success: Given a period, when I make the "Orders" report, then it is titled "Orders Report" and lists every order with a delivery date in that period, latest date first.
- Validation: None in code for this report.
- Errors: None in code for this report.
- Empty states: Given no orders in the period, when the report is made, then the PDF shows 0 orders and "No records for this selection."
- Permissions: The report belongs to the Orders module. Business reports is not one of the modules that can be given to an employee.

Business rules:
- Columns: Sr, Order, Date, Customer, Title, Items, Amount, Status.
- The number of orders and the sum of their amounts are at the top of page 1 of the PDF and on the last line of the Excel file. In the PDF the sum is in the black box (US-REPT-002) and in the Total row. Cancelled orders are included in both.
- Bookings saved as an event by an older version are in the same report.

Source: `lib/features/reports/data/services/unified_report_data_service.dart` (`UnifiedReportDataService`), `lib/features/reports/domain/models/unified_report_kind.dart` (`UnifiedReportKind.events`), `lib/core/access/app_module.dart` (`AppModule.grantable`)

Inventory IDs: INV-REPT-001

### US-REPT-002: Read every report in the same page layout
Status: Implemented

As a shop owner or employee, I want all report PDFs to look alike, so that I find the shop, the period and the totals at once.

These reports use it: sales (bills), purchases, orders, stock, expenses, all Business Reports, and the pending statement of a customer. The reports of My GST have the same look, but their own headings and tables (US-GST-005). Bills, quotations, order invoices and receipts have their own layout.

Acceptance criteria:
- Success (heading): Given a report, when I open page 1, then I see the logo of the shop and its name in small letters above a large title, and below it the address, phone and GSTIN. The period or filter and the date and time it was made are at the right. A thick line closes the heading. Later pages have a small line with the title, shop name and filter.
- Success (main figures): Given a report with totals, when I open page 1, then its main figures stand below the heading, in more than one line when they need the space. The most important one is the last, in a black box.
- Success (table): Given a report of several pages, when I turn a page, then the column names are there again.
- Success (totals): Given a report with column totals, when I look at the end, then the last row is "Total", closed with a double line.
- Validation: None in code.
- Errors: Same as the page that makes the report. Given the letters of the report cannot be loaded, then it is printed in a standard font with "Rs." instead of ₹.
- Empty states: Given no records, then the PDF shows "No records for this selection." Given the shop details are not on this device yet, then the report waits at most 700 milliseconds and is made without them, with "C-Billing" as the name. It is not made again when they arrive, except the pending statement (US-CUST-011).
- Permissions: Same as the page that makes the report.

Business rules:
- The layout changes only how a figure is written, not its value: Indian grouping such as 12,34,567.50, and no needless decimals in quantities. Amounts stand on the right.
- The report is black, white and grey. Pictures of the shop, such as its logo, payment QR and signature, are printed as they are.
- The main figures have ₹. Amounts in the columns have no sign, and no line says that they are in rupees.
- "Rs" before a number becomes ₹ everywhere in the report, also in a typed name such as "Biscuit Rs 10".
- The black box has Total Sales, Total Purchase, Stock Value, Total Pending or the Total of the orders. In the other reports it has the last amount, or the last figure when none is an amount, for example the number of customers (see Q-129).
- In the tables the name and the main amount are bold, and thin lines separate the rows.
- Status words that need attention are bold, for example Pending, Partially Paid, Low Stock, Unpaid, Cancelled and Out of Stock. Others, such as Paid and Delivered, are not.
- Column widths and the size of the letters, from 5.5 to 10, follow the content, so that words and figures stay in one piece. In a table that is too wide even for the smallest letters, they can still be split.
- The Total row is missing in the Business Reports for products, suppliers, stock and GST Summary (CA), because they have no column totals. The expenses report made on the Expenses page has its total, categories and payment methods as rows of the table.
- The pending statement has its own tables and a box with the total instead of a Total row.
- In the reports for sales, purchases and orders, long English names continue on the next line and are cut after 60 characters. Hindi and Marathi names are cut earlier, after 12 to 20 characters.
- The Excel (CSV) files are not changed by this layout and have no Total row.
- At the bottom of every page are the grey app logo with "Visit www.cbillings.com" at the left and "Page x of y" at the right.

Source: `lib/core/printing/report_layout.dart` (`ReportLayout.prepare`, `tableReport`, `save`, `statStrip`, `figure`, `clip`, `toneOfStatus`), `lib/core/printing/report_style.dart` (`ReportStyle.load`, `withRupee`, `firstHeader`, `footer`), `lib/core/printing/report_branding_footer.dart` (`ReportBrandingFooter.visitLine`), `lib/features/reports/data/services/unified_report_export_service.dart` (`UnifiedReportExportService.export`), `lib/features/expense/domain/expense_report.dart` (`ExpenseReport.build`), `lib/features/shop/data/repositories/shop_repository.dart` (`ShopRepository.getShopDetailsForPreview`)

Inventory IDs: INV-REPT-002, INV-REPT-003, INV-REPT-004, INV-REPT-005, INV-REPT-011

### US-REPT-003: See what all customers owe together in the Customers report
Status: Implemented

As a shop owner, I want the total pending amount in the Customers report, so that I know what is still to come in.

Acceptance criteria:
- Success: Given the Customers report in Business Reports, when I make it as PDF, then the Total row shows the sum of the column Pending. The black box at the top has the number of customers, not this sum (see Q-129).
- Success (Excel): Given the same report as Excel, then it has no total of Pending.
- Validation: None in code.
- Errors: None in code for this report.
- Empty states: Given no customers, then "No records for this selection." is shown.
- Permissions: The report belongs to the Customers module.

Business rules:
- The sum is made of the pending amounts saved on the customers. An amount below 0 lowers it.

Source: `lib/features/reports/data/services/unified_report_data_service.dart` (`UnifiedReportDataService._customers`), `lib/features/reports/domain/models/unified_report_kind.dart` (`UnifiedReportTable.totals`, `UnifiedReportKind.customers`)

Inventory IDs: INV-REPT-006

### US-REPT-004: Read a report in the whole window on web and desktop
Status: Implemented

As a shop owner or employee, I want a report to fill the window on a computer, so that I can read wide tables.

These reports use it on web, Windows and macOS, as PDF and, where offered, as Excel (CSV): purchases, orders, stock, bills, expenses, Business Reports, My GST (US-GST-005), and the pending statement of a customer.

Acceptance criteria:
- Success: Given a report on a computer, when its preview opens, then it fills the whole window.
- Success (Windows and macOS): Given a PDF report, when it is shown, then its pages are as wide as the window, one below the other, and the mouse wheel scrolls through them.
- Success (web): Given a PDF report in a browser, when it is shown, then the browser shows it in the window with its own PDF viewer.
- Success (buttons): Given the preview, when I look at the top right, then "Print", "Download PDF" or "Download CSV", and the close button are there. Given a phone number, then "WhatsApp" is before the close button.
- Success (narrow window): Given a window narrower than 720, or than 850 when WhatsApp is there, then these buttons are icons. Their names appear when I point at them.
- Success (details): Given the preview, when I press the information icon, then the details appear at the right. When I press it again, they are hidden. They are hidden at first.
- Success (zoom): Given a PDF report on Windows or macOS, when I use the plus and minus buttons or pinch on the touchpad, then the pages become wider or narrower. When a page is wider than the window, I can also scroll sideways.
- Validation: Given the smallest or largest size is reached, then the minus or plus button cannot be used.
- Errors: Given the report cannot be shown, then the preview says "Unable to load preview" with a reason.
- Empty states: None in code for the preview. For a report without records see US-REPT-002.
- Permissions: Same as the page that makes the report.

Business rules:
- At 100% a page is as wide as the window less 16 on each side, at most 1000 for an upright first page and 2000 for a sideways one.
- The size goes from 50% to 300%, in steps of 25% with the buttons. The reset button goes back to 100%.
- In a browser the plus and minus buttons change only the percentage shown, not the PDF (see Q-124).
- The names of these buttons are always in English.
- Bills, quotations and order invoices fill the window in the same way, with their own page width and with the details shown (US-PRNT-015).
- On phones, tablets and Linux the preview is a full page as before.

Source: `lib/common_widgets/file_preview_page.dart` (`FilePreviewPage.open`, `_showInWindow`, `_FilePreviewPageState._inWindow`, `_buildWindowPages`, `_buildPdfPreview`, `_buildSplitHeader`, `_buildPreviewToolbar`, `_buildHeaderButton`, `_headerHasLabels`), `lib/common_widgets/web_pdf_view_web.dart` (`buildWebPdfView`), `lib/core/ui/desktop_canvas.dart` (`DesktopCanvas.isDesktopPlatform`)

Inventory IDs: INV-REPT-007, INV-REPT-008, INV-REPT-009, INV-REPT-010

### US-REPT-005: See the batch number in the Business Reports with goods
Status: Implemented

As a shop owner, I want the batch number in every report that lists goods, so that I can trace which lot was bought, sold or returned.

Acceptance criteria:
- Success (sales): Given the Sales / Bills report, when I make it, then "Batch" has the batch numbers of all items of the bill. In the Sales Returns report it has the batch of the returned item.
- Success (purchases): Given the Purchases report, then each purchase shows its own batch number. In the Purchase Returns report the batches of all returned goods are shown.
- Success (products and stock): Given the Products or Stock report, then "Batch" has the batches of the product that still have stock.
- Success (several): Given several batches, then each number is shown once, separated by commas, for example "B-101, B-102".
- Success (files): Given one of these reports, then the column is in the PDF and in the Excel (CSV) file, and "Batch" is in the list of contents of the report on the page.
- Validation: None in code.
- Errors: Given the batches cannot be read, then the Products, Stock, Purchases and Purchase Returns reports are made with "-" in this column.
- Empty states: Given goods without a batch number, then "-" is shown.
- Permissions: Same as US-REPT-001.

Business rules:
- The column is always there. It cannot be switched off in the Business Reports.
- The reports for orders, quotations, expenses, customers and suppliers, both GST reports in Business Reports, the reports of My GST and the pending statement have no batch.
- A batch number can be entered on a purchase only when "Enable Batch / Lot Number" is on in Purchase Settings. It is off at first.
- A purchase and its batch are saved without a link. They are matched by product, quantity and supplier, and then by the closest time of entry. A purchase without a match shows "-".
- The batch numbers are only read. Totals, stock and the ledger do not depend on them.

Source: `lib/features/inventory_management/domain/utils/report_batch_numbers.dart` (`ReportBatchNumbers.text`, `inStock`, `all`, `byPurchaseId`, `ofProduct`, `ofReturn`), `lib/features/inventory_management/domain/utils/purchase_batch_gst_link.dart` (`linkPurchasesToBatches`), `lib/features/reports/data/services/unified_report_data_service.dart` (`UnifiedReportDataService`), `lib/features/reports/domain/models/unified_report_kind.dart` (`UnifiedReportKindX.includeLabels`), `lib/core/services/purchase_settings_service.dart` (`PurchaseSettingsService.showBatchNumber`)

Inventory IDs: INV-REPT-012, INV-REPT-013
