# Dashboard (DASH)

Coverage: partial. Only the "Upcoming orders" row, how returned goods change sales, returns and profit, and which payments count as collected are described here. The rest of the dashboard, navigation, the side menu and the profile are not written yet.

### US-DASH-001: See the upcoming orders
Status: Implemented

As a shop owner or employee with access to the dashboard, I want to see how many orders are coming up, so that I can prepare them.

Acceptance criteria:
- Success: Given orders with a delivery date of today or later, when I open the dashboard, then the "Upcoming orders" row shows how many there are.
- Success (list): Given that row, when I tap it, then the 5 nearest orders are shown with order name, customer and date.
- Validation: None in code.
- Errors: None in code for this row.
- Empty states: Given no upcoming orders, when I look at the row, then it shows 0.
- Permissions: Given an employee without the Dashboard module, when they use the app, then the dashboard is not offered.

Business rules:
- All orders count, whether they were saved as an order or as an event by an older version.
- Cancelled orders with a later date are counted and listed too (see Q-054).
- An order without a name is shown as "Order".

Source: `lib/features/dashboard/data/repositories/dashboard_offline_repository.dart` (`DashboardOfflineRepository.getUpcomingEvents`), `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` (`_OptimizedDashboardViewState`), `lib/features/event_order/offline/controllers/event_order_offline_controller.dart` (`EventOrderOfflineController.getUpcomingEvents`)

Inventory IDs: INV-DASH-001, INV-DASH-002

### US-DASH-002: See sales and profit after returned goods
Status: Implemented

As a shop owner or employee with access to the dashboard, I want returned goods taken off sales and profit, so that the numbers agree with the ledger of my customers.

Acceptance criteria:
- Success: Given a bill with returned goods in the period, when I open the dashboard, then the returns contain their value, and net sales are lower by the same amount.
- Success (service charge): Given a bill with an item of 200, a service charge of 25 and a discount of 25, when everything is returned, then returns go up by 200 and the net sales of this bill are 0.
- Success (profit): Given a bill with a service charge, when I look at the profit, then the service charge counts once, with its own amount.
- Success (chart): Given the sales chart, when it shows sales or profit, then it uses the same values.
- Validation: None in code.
- Errors: None in code for this calculation.
- Empty states: Given a bill without returns, then its whole total counts as net sales.
- Permissions: Same as US-DASH-001.

Business rules:
- The value of returned goods is the one the customer gets for them (US-BILL-034).
- Net sales of a bill = total - returned value, never below 0.
- Profit of a bill = for each line, quantity not returned x (selling price x charged share - purchase price). For a service charge the charged share is 1. Labour and other extra charges are not in the profit.
- The returns card on the dashboard also contains goods returned to suppliers.
- A return counts in the period of the bill, not of the day of the return.

Source: `lib/features/dashboard/data/datasources/dashboard_local_datasource.dart` (`DashboardLocalDataSource._getSalesDataForPeriod`), `lib/features/dashboard/presentation/widgets/sales_analysis_chart.dart` (`SalesChartAggregator._accumulateBill`), `lib/features/billing/offline/entities/bill_entity.dart` (`BillEntity.returnedValue`, `chargeRatioOf`), `lib/features/billing/domain/sale_return_math.dart` (`SaleReturnMath.netSales`)

Inventory IDs: INV-DASH-003, INV-DASH-004

### US-DASH-003: See the money collected without return credit
Status: Implemented

As a shop owner or employee with access to the dashboard, I want only new money in the collected total, so that a replacement of products does not count the same money twice.

Acceptance criteria:
- Success: Given payments from customers in the period, when I open the dashboard, then "Total Collected" is the sum of them, by the date of the payment.
- Success (replacement): Given a new bill was paid with the credit of returned products (US-BILL-036), then this part is not counted. The difference that was received is counted.
- Validation: None in code.
- Errors: None in code for this calculation.
- Empty states: Given no payments in the period, then the total is 0.
- Permissions: Same as US-DASH-001.

Business rules:
- Only payments in the customer ledger count. A paid bill without a customer has none.
- The credit is recognised by the start of its text, "Return credit from ".

Source: `lib/features/dashboard/data/datasources/dashboard_local_datasource.dart` (`DashboardLocalDataSource._getCollectedAmountForPeriod`), `lib/features/billing/domain/utils/bill_replacement.dart` (`BillReplacement.isCreditRow`)

Inventory IDs: INV-DASH-005
