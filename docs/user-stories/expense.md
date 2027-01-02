# Expense (EXPN)

Coverage: partial. Only the expense table on web and desktop is described here, with its filters and the place of the report button. The expense cards, adding and changing an expense, the content of the report, and sync are not written yet.

### US-EXPN-001: See my expenses in a table on a computer
Status: Implemented

As a shop owner or employee with access to Expenses, I want my expenses in a table on a computer, so that I see where the money went.

The rules of every table (sorting, pages, ticking, Compact, Columns) are in US-CORE-017 to US-CORE-020.

Acceptance criteria:
- Success: Given the Expenses page in a wide window, when it opens, then the expenses of this month are rows with Date, Title, Category, Paid To, Paid via, Amount, Sync and Actions.
- Success (total): Given the table, then the total of Amount is the same amount as "Total Expenses" above it.
- Success (period): Given All, This Month, This Year, Last Year and Custom in the bar, when I choose one, then only expenses of that period are shown. Custom opens the calendar (US-CORE-013).
- Success (category): Given the button "All Categories", when I choose a category, then only its expenses are shown. Pressing a category card above the table does the same, and pressing it again shows all.
- Success (search): Given a text in the search, then expenses stay with it in the title, description or vendor.
- Success (buttons): Given a row, when I press its pen, then the expense opens for editing. The bin asks "Delete Expense?" first.
- Success (open): Given a row, when I press it, then the details open. A right-click or long press opens the expense for editing at once, without a menu.
- Success (report): Given the report button in the bar, when I choose PDF or Excel, then the report has the expenses that match the period, category and search.
- Validation: None in code.
- Errors: Given the expenses cannot be read, then no message is shown and the table stays as it was.
- Empty states: Given a search, a category, or the period This Year, Last Year or Custom is set and nothing matches, then "No results found" and "Try a different search" are shown. Given only All or This Month is chosen and it has no expenses, then "No Expenses Yet" is shown. Given no expense for the report, then "No expenses to report for this selection" is shown.
- Permissions: Same as the Expenses page.

Business rules:
- Title, Amount and Actions cannot be hidden.
- A new search or filter keeps the rows until the new ones are there.
- The report is always in the order of the date, newest first, whatever the table is sorted by.
- In a wide window the cards of the categories and the amounts by payment method are side by side.
- The page opens on This Month, which does not count as a filter for the empty message. A new shop therefore sees "No Expenses Yet" first. A shop with older expenses but none this month sees it too.
- The names of the periods and categories, and "No Expenses Yet", are always in English (see Q-138).

Source: `lib/features/expense/presentation/pages/expenses_page.dart` (`_ExpensesPageState._buildExpensesTable`, `_loadExpenses`, `_buildSummarySection`, `_buildCategoryBreakdown`, `_buildPaymentBreakdown`, `_buildReportButton`, `_generateReport`, `_deleteExpense`), `lib/features/expense/domain/expense_math.dart` (`ExpenseMath.summarize`, `isActive`), `lib/features/expense/domain/expense_report.dart` (`ExpenseReport.build`), `lib/common_widgets/app_data_table.dart` (`AppTablePicker`, `AppTableSegments`)

Inventory IDs: INV-EXPN-001, INV-EXPN-002, INV-EXPN-003, INV-EXPN-004, INV-EXPN-005, INV-EXPN-006, INV-EXPN-007
