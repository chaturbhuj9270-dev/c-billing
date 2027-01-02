# Company (COMP)

Coverage: partial. Only the company table on web and desktop is described here. The company cards, adding, changing and deleting a company, and sync are not written yet.

### US-COMP-001: See my companies in a table on a computer
Status: Implemented

As a shop owner or employee with access to Companies, I want my companies in a table on a computer, so that I find their details quickly.

The rules of every table (sorting, pages, Compact, Columns) are in US-CORE-017, US-CORE-018 and US-CORE-020.

Acceptance criteria:
- Success: Given the Companies page in a wide window, when it opens, then each company is a row with Code, Company, Contact Person, Phone, Email, Address and Sync.
- Success (search): Given a text in the search, then companies stay with it in the name, phone, code, address, email or contact person.
- Success (open): Given a row, when I press it, then the company opens for editing. A right-click or long press opens a menu with Edit Company, Call when there is a phone number, and Delete.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given no companies, then "No companies yet" and "Create your first company to get started" are shown. Given none matches, then "No results found" and "Try a different search" are shown.
- Permissions: Same as the Companies page.

Business rules:
- A company that is not active has "Inactive" by its name.
- Added On is hidden at first. Company cannot be hidden.
- There is no total row, and there are no buttons on the row.
- The figures above the list use the same search as the list, on phones and computers.

Source: `lib/features/company/presentation/widgets/company_list_widget.dart` (`CompanyListWidget._buildTable`, `_filteredAndSortedCompanies`), `lib/features/company/presentation/pages/enhanced_company_page.dart` (`_EnhancedCompanyPageState.build`, `_showContextMenu`), `lib/features/company/presentation/widgets/company_summary_widget.dart` (`CompanySummaryWidget._filteredCompanies`)

Inventory IDs: INV-COMP-001, INV-COMP-002, INV-COMP-003
