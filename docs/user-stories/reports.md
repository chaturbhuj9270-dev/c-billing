# Reports (REPT)

Coverage: partial. Only the content of the Orders report is described here. The other reports, choosing a period, preview and export are not written yet.

### US-REPT-001: See the orders of a period in a report
Status: Implemented

As a shop owner, I want a report of all orders in a period, so that I can check what was booked.

Acceptance criteria:
- Success: Given a period, when I make the "Orders" report, then it is titled "Orders Report" and lists every order with a delivery date in that period, latest date first.
- Validation: None in code for this report.
- Errors: None in code for this report.
- Empty states: Given no orders in the period, when the report is made, then it has no rows and the last line shows 0 orders.
- Permissions: The report belongs to the Orders module. Business reports is not one of the modules that can be given to an employee.

Business rules:
- Columns: Sr, Order, Date, Customer, Title, Items, Amount, Status.
- The last line shows the number of orders and the sum of their amounts. Cancelled orders are included in both.
- Bookings saved as an event by an older version are in the same report.

Source: `lib/features/reports/data/services/unified_report_data_service.dart` (`UnifiedReportDataService`), `lib/features/reports/domain/models/unified_report_kind.dart` (`UnifiedReportKind.events`), `lib/core/access/app_module.dart` (`AppModule.grantable`)

Inventory IDs: INV-REPT-001
