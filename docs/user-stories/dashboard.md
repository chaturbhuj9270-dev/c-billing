# Dashboard (DASH)

Coverage: partial. Only the "Upcoming orders" row, how returned goods change sales, returns and profit, which payments count as collected, the menu bar and page heading on web and desktop, the name at the top of the side menu, and when the figures are calculated again are described here. The rest of the dashboard, the bottom bar, the pages of the side menu and the profile are not written yet.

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

### US-DASH-004: Move through the app with the menu bar on web and desktop
Status: Implemented

As a shop owner or employee on web, Windows or macOS, I want one menu bar with all sections, so that I reach every part of the app from any page.

Acceptance criteria:
- Success: Given I am signed in, when the app opens, then a menu bar on the left shows Dashboard and below it the groups Sales (Billing, Invoices, Quotations, Orders, Customers), Inventory (Products, Stock, Barcode), Purchasing (Purchase, Purchase Return, Suppliers, Companies) and Business (Expenses, Business reports, My GST, Employees). When I tap a row, that section opens and its row is highlighted.
- Success (collapse): Given a window at least 1100 wide, when I tap the menu button next to the app name, then only the icons stay, lines separate the groups, and the name of a section appears when I point at its icon. When I tap the button again, the names come back.
- Success (account): Given the tile with my name and "Account & Settings" at the bottom, when I tap it, then the side menu with profile, shop details, language, theme and logout slides in from the left.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given no name was ever saved for me, then the tile shows "Profile" in the app language. It never shows my email.
- Permissions: Given I am an employee, when I look at the menu bar, then only the sections I may use are shown, and a group without any of them is left out. Employees is shown only to the shop owner.

Business rules:
- In a window narrower than 1100 the menu bar always shows only icons, and the menu button is not shown.
- The menu bar looks like a thick sheet of glass with round corners and a small margin around it. Each row has an icon in a small raised tile, the menu button is a raised square with a double arrow, and the area of the account tile looks pressed in. Two balls show from behind its right edge. They cannot be tapped.
- The double arrow points left while the names are shown, and right while only the icons are shown. Then the button stands below the logo.
- In light mode it runs from lighter to darker shades of the colour chosen in the Theme drawer (US-CORE-003). A colour that is too light for white text is made darker first. The open section has a raised, pale row with dark text. In dark mode the menu bar is dark.
- A soft glow in shades of the same colour lies behind the menu bar and the sections. Pages that open on top of a section, and phones, have the normal plain background.
- The name on the tile is chosen as in US-DASH-006, and takes up to 3 lines. While only icons are shown, the tile has no name.
- When the rows do not fit in the height of the window, they scroll and fade out just above the account tile. The highlighted row is never seen behind the tile.
- The collapsed state is not saved. It is expanded again after the app is restarted.
- The names of the groups and rows follow the app language, and so do the tooltips of the menu button, "Collapse Menu" and "Expand Menu".
- Tablets, and Linux, keep the earlier side bar in a window at least 800 wide: the five main sections, "Collapse" (from 900) and "Menu". Phones keep the bar at the bottom.

Source: `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` (`_buildWebSideMenu`, `_buildDesktopSideNav`, `_openFlyoutMenu`), `lib/features/dashboard/presentation/widgets/web_side_menu.dart` (`WebSideMenu`), `lib/core/ui/shell_backdrop.dart` (`ShellColors`, `ShellBackdrop`, `ShellPageArea`), `lib/features/dashboard/presentation/pages/flyout_menu.dart` (`FlyoutMenu`), `lib/core/access/access_control_service.dart` (`AccessControlService.canAccessShellIndex`, `accountName`), `lib/core/ui/desktop_canvas.dart` (`DesktopCanvas.isDesktopPlatform`)

Inventory IDs: INV-DASH-006, INV-DASH-007, INV-DASH-008

### US-DASH-005: Use the tools of a section from the page heading on web and desktop
Status: Implemented

As a shop owner or employee on web, Windows or macOS, I want the download, reports and settings of the open section in its heading, so that I find them next to the page they belong to.

Acceptance criteria:
- Success (download): Given Billing, Stock or Purchase is open, when I tap the Download icon, then Billing opens the Invoices section, Stock creates the stock report, and Purchase creates the purchase report (US-PURC-001).
- Success (settings): Given Billing or Purchase is open, when I tap the Settings icon, then the bill or purchase settings open in a side drawer (US-CORE-012).
- Success (report settings): Given Billing, Stock or Purchase is open, when I tap the Report Settings icon, then the settings for the columns of that report open in a side drawer.
- Success (invoices): Given Invoices is open, when I tap Bill report or Report Settings in the heading, then the Bill Report of the list is created, or the settings for its columns open in a side drawer.
- Success (products): Given Products is open, when I tap Barcode or Settings in the heading, then the barcode labels or the product settings open in a side drawer.
- Validation: None in code.
- Errors: Same as the page or report that opens.
- Success (help): Given any section with a tour, when I tap "?" in the heading, then its tour starts (US-TOUR-003).
- Empty states: Given a section other than these five, then only the "?" is shown, and the main button if the section has one.
- Permissions: Same as the section.

Business rules:
- The icons have their name as a tooltip, in the app language.
- The main button of the section, such as "Add Purchase", "New Order" (US-EVNT-001) or "Start return" (US-PRET-001), stands to the right of the icons.
- Every section has a heading with its title, and most have a short text below it. The heading is hidden while another page is open on top of the section.
- In a window at least 980 wide, Billing draws its own heading, "New bill", with the same icons (US-BILL-039).
- A medical shop also has the button "Schedule H1 register" above the list of invoices.

Source: `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` (`_buildWebScreenTitle`, `_webPageTools`, `_webHeaderAction`), `lib/common_widgets/web_page_heading.dart` (`WebPageHeading`), `lib/features/billing/presentation/pages/bills_list_page.dart` (`BillsScreenActions.report`)

Inventory IDs: INV-DASH-009, INV-DASH-010

### US-DASH-006: See who is signed in at the top of the side menu
Status: Implemented

As a shop owner or employee, I want to see my name in the side menu, so that I know which account is in use.

Acceptance criteria:
- Success: Given I am signed in, when I open the side menu on a phone or a computer, then its top shows my name with its first letter in a circle, my email below it, and "Owner" or "Staff".
- Success (name from My Profile): Given I saved a name in My Profile that is different from or longer than my name from sign-up, when I open the side menu, then the name from My Profile is shown.
- Success (only a part of the name): Given the name in My Profile is only a part of my name from sign-up, such as "Asha" of "Asha Patil", when I open the side menu, then the full name from sign-up is shown.
- Success (My Profile): Given I open My Profile, then the name field is filled with the same name. It is stored there only when I save the page.
- Success (no name in My Profile): Given I never saved a name there, when I open the side menu, then the first, middle and last name from sign-up are shown, or for an employee the name that the owner typed in Employees.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given no name was ever saved, then the part of my email before the @ is shown, or "User" if there is no email. Without an email the line below the name is left out.
- Permissions: None in code. Every signed-in user sees it.

Business rules:
- A middle or last name that was left empty at sign-up is left out, without an extra space.
- A long name takes up to 3 lines. What does not fit is cut off with "…".
- The name from sign-up is read from the server when the app checks the account. Without an answer, the name from the last check on this device is used.
- For an employee, the name typed by the owner in Employees takes the place of the name from sign-up. Otherwise the name that was saved last on the server counts: by the owner in Employees or by the employee in My Profile.
- A name counts as a part when all its words are in the other name and the other name has more different words. Capital letters and the order of the words make no difference. "Ash" is not a part of "Asha Patil".
- So a name shortened in My Profile to a part of the sign-up name is saved, but the full name is still shown.
- The welcome message after sign-in uses the same name (US-AUTH-001).
- The account tile of the menu bar on web and desktop uses the same name, but shows "Profile" when there is none (US-DASH-004).

Source: `lib/features/dashboard/presentation/pages/flyout_menu.dart` (`_FlyoutMenuState._resolveUserName`, `_buildHeader`), `lib/core/access/access_control_service.dart` (`AccessControlService.accountName`, `pickAccountName`, `fullName`, `loadForCurrentUser`), `lib/features/dashboard/presentation/pages/profile_page.dart` (`_ProfilePageState.initState`, `_saveProfile`), `functions/index.js` (`createEmployee`, `updateEmployee`)

Inventory IDs: INV-DASH-011, INV-DASH-016

### US-DASH-007: See up-to-date figures on the dashboard
Status: Implemented

As a shop owner or employee with access to the dashboard, I want the figures to be there at once and to follow new bills by themselves, so that I can trust them without waiting.

Acceptance criteria:
- Success (open): Given the figures of the chosen period were shown before on this device, when I open the app, then these saved figures are shown first and replaced by newly calculated ones.
- Success (come back): Given I was in another section, when I open the dashboard again, then the figures are calculated again at once.
- Success (pull down): Given the dashboard, when I pull it down, then changes from the server are downloaded first and the figures are calculated again.
- Success (period): Given I choose another period, then its figures are calculated at once.
- Success (by itself): Given the dashboard is open, when a record is saved or downloaded and the last refresh was at least 45 seconds ago, then the figures change without a tap.
- Validation: None in code.
- Errors: Given the figures cannot be calculated, then the last saved figures of the period are shown. If there are none, a red line says "Unable to refresh data. Showing cached data." with the button "Retry".
- Empty states: Given no figures were ever saved on this device, when the dashboard opens, then grey placeholders are shown until the figures are ready.
- Permissions: Same as US-DASH-001.

Business rules:
- When the app opens, the figures are calculated once.
- A change less than 45 seconds after the last refresh does not change the figures, and they are not calculated for it. No refresh is planned for later (see Q-120).
- The 45 seconds do not count for opening the dashboard, pulling down, choosing a period and "Retry".
- These records can change the figures: bills, purchases, purchase batches, customers, customer transactions, products, suppliers, companies, orders, expenses and the stock ledger. Changes that come together are taken together, after 0.15 seconds without another change.

Source: `lib/features/dashboard/presentation/cubit/optimized_dashboard_cubit.dart` (`OptimizedDashboardCubit.initialize`, `refresh`, `changeFilter`, `setCustomDateRange`, `_mayAutoRefresh`, `_subscribeToRealtimeUpdates`), `lib/core/services/dashboard_ui_refresh_policy.dart` (`DashboardUiRefreshPolicy.shouldApplyAutoUiRefresh`), `lib/features/dashboard/data/repositories/dashboard_repository_impl.dart` (`DashboardRepositoryImpl.getDashboardSummary`, `watchDashboardSummary`), `lib/features/dashboard/data/datasources/dashboard_local_datasource.dart` (`DashboardLocalDataSource.fetchDashboardSummary`, `watchDashboardSummary`), `lib/features/dashboard/data/datasources/dashboard_cache_datasource.dart` (`DashboardCacheDataSource`), `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` (`_refreshTabData`, `_dashboardPane`, `_buildContent`, `_buildErrorBanner`)

Inventory IDs: INV-DASH-012, INV-DASH-013, INV-DASH-014, INV-DASH-015
