# Reports (REPT)

Coverage: partial. Only the content of the Orders report, the common page layout of the report PDFs, and the total of the Customers report are described here. The content of the other reports, choosing a period, preview and export are not written yet.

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
- The number of orders and the sum of their amounts are at the top of page 1 of the PDF and on the last line of the Excel file. The PDF also has the sum in its TOTAL row. Cancelled orders are included in both.
- Bookings saved as an event by an older version are in the same report.

Source: `lib/features/reports/data/services/unified_report_data_service.dart` (`UnifiedReportDataService`), `lib/features/reports/domain/models/unified_report_kind.dart` (`UnifiedReportKind.events`), `lib/core/access/app_module.dart` (`AppModule.grantable`)

Inventory IDs: INV-REPT-001

### US-REPT-002: Read every report in the same page layout
Status: Implemented

As a shop owner or employee, I want all report PDFs to look alike, so that I find the shop, the period and the totals at once.

These reports use it: sales (bills), purchases, orders, stock, expenses, all Business Reports, and the pending statement of a customer. The GST report PDFs, bills and receipts have their own layout.

Acceptance criteria:
- Success (heading): Given a report, when I open page 1, then I see the logo, name, address, phone and GSTIN of the shop, the title, the period or filter, and the date and time it was made. Later pages have a small line with the shop name, title and filter.
- Success (main figures): Given a report with totals, when I open page 1, then its main figures stand in a strip below the heading.
- Success (table): Given a report of several pages, when I turn a page, then the column names are there again.
- Success (totals): Given a report with column totals, when I look at the end, then the last row is TOTAL.
- Validation: None in code.
- Errors: Same as the page that makes the report.
- Empty states: Given no records, then the PDF shows "No records for this selection." Given the shop details are not on this device yet, then the report waits at most 700 milliseconds and is made without them. It is not made again when they arrive, except the pending statement (US-CUST-011).
- Permissions: Same as the page that makes the report.

Business rules:
- The layout changes only how a figure is written, not its value: Indian grouping such as 12,34,567.50, and no needless decimals in quantities. Amounts stand on the right.
- Table cells have no "Rs."; each page says "All amounts are in Rs." and "Page x of y" at the bottom.
- Status words have a colour: green for example for Paid and Delivered, orange for Pending and Low Stock, red for Cancelled and Out of Stock.
- The TOTAL row is missing in the Business Reports for products, suppliers, stock and GST Summary (CA), because they have no column totals. The expenses report made on the Expenses page has its total, categories and payment methods as rows of the table.
- The pending statement has its own tables and a box with the total instead of a TOTAL row.
- In the reports for sales, purchases and orders, long English names continue on the next line and are cut after 60 characters. Hindi and Marathi names are cut earlier, after 12 to 20 characters.
- The Excel (CSV) files are not changed by this layout and have no TOTAL row.
- The small mark "Visit www.cbillings.com" is at the top and bottom of every page.

Source: `lib/core/printing/report_layout.dart` (`ReportLayout.prepare`, `tableReport`, `save`, `figure`, `clip`, `toneOfStatus`), `lib/core/printing/report_branding_footer.dart` (`ReportBrandingFooter`), `lib/features/reports/data/services/unified_report_export_service.dart` (`UnifiedReportExportService.export`), `lib/features/expense/domain/expense_report.dart` (`ExpenseReport.build`), `lib/features/shop/data/repositories/shop_repository.dart` (`ShopRepository.getShopDetailsForPreview`)

Inventory IDs: INV-REPT-002, INV-REPT-003, INV-REPT-004, INV-REPT-005

### US-REPT-003: See what all customers owe together in the Customers report
Status: Implemented

As a shop owner, I want the total pending amount in the Customers report, so that I know what is still to come in.

Acceptance criteria:
- Success: Given the Customers report in Business Reports, when I make it as PDF, then the TOTAL row shows the sum of the column Pending.
- Success (Excel): Given the same report as Excel, then it has no total of Pending.
- Validation: None in code.
- Errors: None in code for this report.
- Empty states: Given no customers, then "No records for this selection." is shown.
- Permissions: The report belongs to the Customers module.

Business rules:
- The sum is made of the pending amounts saved on the customers. An amount below 0 lowers it.

Source: `lib/features/reports/data/services/unified_report_data_service.dart` (`UnifiedReportDataService._customers`), `lib/features/reports/domain/models/unified_report_kind.dart` (`UnifiedReportTable.totals`, `UnifiedReportKind.customers`)

Inventory IDs: INV-REPT-006
