# Purchase (PURC)

Coverage: partial. Only the filter bar's report button and the purchase report download are described here. The purchase list, filters, adding and editing purchases, batches, stock ledger, invoice scanner and settings are not written yet.

### US-PURC-001: Download the purchase report
Status: Implemented

As a shop owner or employee with purchase access, I want to open the purchases I am looking at as a PDF report, so that I can check, keep or share them.

Acceptance criteria:
- Success: Given the Purchase tab on a phone or tablet, when I tap the three-dot menu and then Download, then "Generating PDF report..." appears and a preview of the PDF opens.
- Success (full screen): Given the expanded purchase view, when I tap the document icon in its header, then the same report opens.
- Success (web and desktop): Given the Purchase page, when I tap Download in the side menu, then the same report opens.
- Validation: Given a report is already being created, when I ask for it again, then the second request is ignored.
- Errors: Given the report cannot be created, when I ask for it, then the error is shown; if it has no text, "Failed to generate report" is shown.
- Empty states: Given no purchase matches the current filters, when I ask for the report, then "No purchase data to generate report" appears and no file is created.
- Permissions: Given I am an employee without access to Purchase, when I try to open the Purchase tab, then "Access not allowed for this module" appears and the tab does not open.

Business rules:
- The report contains exactly the purchases that match the selected period and supplier.
- Periods use the purchase date: All, Today, this month, this year, or a custom range. A custom range includes the whole first and last day; with only a start date it covers that one day.
- The expanded view has its own filters. They start at All and are not copied from the tab.
- The preview shows the number of entries and today's date. Outside the web app the file is saved in the temporary folder as `purchase_report_<yyyyMMdd_HHmmss>.pdf`.
- The report states the filters used, but the supplier name is missing from it (see Q-003).

Source: `lib/features/inventory_management/presentation/pages/enhanced_purchase_screen.dart` (`_EnhancedPurchaseScreenState._generatePurchaseReport`, `_filteredPurchases`, `_buildFilterDescription`, `_buildHeader`, `PurchaseScreenActions.download`), `lib/features/inventory_management/domain/utils/purchase_totals_math.dart` (`PurchaseTotalsMath.matchesPeriod`), `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` (`_buildHeaderMenu`, `_webPageTools`), `lib/common_widgets/action_menu.dart` (`ActionMenu`)

Inventory IDs: INV-PURC-001, INV-PURC-002, INV-PURC-003, INV-PURC-004, INV-PURC-005

### US-PURC-002: Download the purchase report from the filter bar
Status: Removed (2026-12-23)

As a shop owner or employee with purchase access, I wanted a download arrow next to the period filters, so that I could open the purchase report from there.

Acceptance criteria:
- Removed: Given the purchase screen, when I look at the filter bar, then there is no download arrow, and the filters use the full width. The report is still available as described in US-PURC-001.

Business rules:
- The arrow created the same report as US-PURC-001. No report function was removed with it.

Source: `lib/features/inventory_management/presentation/widgets/purchase_filter_widget.dart` (`PurchaseFilterWidget`; the button and its `onReportTap` option were removed)

Inventory IDs: INV-PURC-006
