# Dashboard (DASH)

Coverage: partial. Only the "Upcoming orders" row is described here. The rest of the dashboard, navigation, the side menu and the profile are not written yet.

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
