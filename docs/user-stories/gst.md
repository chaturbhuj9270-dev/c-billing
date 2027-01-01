# GST (GST)

Coverage: partial. Described here: the My GST home page, its wide page on web and desktop, bills without GST, the sales and purchase lists, the GST report (PDF and Excel) and its workings, filing dates, composition dealers and the profit figures. The content of the Tally and GSTR-1 JSON files, the other checks before filing, the HSN tab, and the GST settings in `lib/core/gst` are not written yet.

My GST is for the shop owner only. It cannot be given to an employee. It only reads data: it never changes bills, purchases or ledgers.

### US-GST-001: See the GST to pay for a period
Status: Implemented

As a shop owner, I want to see how much GST I must pay and how it was worked out, so that I can keep the money ready.

Acceptance criteria:
- Success: Given bills with GST in the period, when I open My GST, then I see "GST to pay in cash", split into CGST, SGST and IGST.
- Success (working): Given the amount is shown, when I look at "How we got this", then I see GST collected from customers, minus GST credit used, equals GST to pay in cash.
- Success (credit left): Given more credit than GST collected, when the page opens, then the amount to pay is 0 and "Saved for next month" shows the credit that is left.
- Success (period): Given the page is open, when I choose Month, Last month, 3 months, Full year or Custom, then all figures change to that period.
- Success (custom period): Given the page is open, when I tap Custom, then the popup calendar opens with the days of the shown period (US-CORE-013). When I close it without "Apply range", the period stays the same.
- Validation: None in code.
- Errors: Given the data cannot be loaded, when the page opens, then the message "Failed to load GST summary" is shown with the error.
- Empty states: Given no sales, purchases, expenses or salary slips in the period, when the page opens, then "No bills in this period yet" is shown instead of the figures. While loading, a progress circle is shown.
- Permissions: Given I am an employee, when I use the app, then My GST cannot be granted to me. It is for the owner only.

Business rules:
- The page opens on the current month. "3 months" is the current quarter: Apr-Jun, Jul-Sep, Oct-Dec or Jan-Mar. "Full year" runs from 1 April to 31 March.
- The split by CGST, SGST and IGST is shown only when there is something to pay.
- "Nothing to pay in cash" is shown only when nothing is to be paid and no bill in the period is without GST.
- If none of the sale bills has GST, the text says "No sale bill in this period has GST, so no GST is counted here."
- Credit comes from purchases and expenses marked Claim ITC.
- Credit is used in this order: IGST credit against IGST, then CGST, then SGST; CGST credit against CGST, then IGST; SGST credit against SGST, then IGST.
- For a period of several months this is done month by month, and credit that is left goes to the next month.
- Goods returned by a customer reduce the GST of the month of the original bill (see Q-039).
- Cess is not part of the amount to pay.

Source: `lib/features/gst/presentation/pages/gst_module_page.dart` (`GstModulePage`, `_heroCard`, `_howWeGotThis`, `_periodBar`, `_selectPreset`), `lib/features/gst/domain/gst_home_figures.dart` (`GstHomeFigures`), `lib/features/gst/domain/gst_tally_report_engine.dart` (`GstTallyReportEngine.build`), `lib/features/gst/domain/gst_models.dart` (`GstPeriod.fromPreset`), `lib/core/access/app_module.dart` (`AppModule.ownerOnly`)

Inventory IDs: INV-GST-001, INV-GST-002, INV-GST-003, INV-GST-004, INV-GST-005, INV-GST-006, INV-GST-007

### US-GST-002: Find the sale bills saved without GST
Status: Implemented

As a shop owner, I want to know which sale bills have no GST, so that I can check them with my CA before filing.

Acceptance criteria:
- Success: Given 2 bills worth 11,450 without GST, when I open My GST, then an amber note says "2 bills worth ₹11,450 have no GST" and explains that no tax is counted on them.
- Success (open the bills): Given the note is shown, when I tap "See these bills", then Tax details opens on the Sales tab with only the bills without GST.
- Success (check): Given such bills, when I open "Fix before filing", then "Should fix" has "2 sale bill(s) saved without GST" with a "See these bills" button that opens the same list.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given all bills have GST, when I open My GST, then there is no note and no check. Given the list has no bills, when it is open, then it shows "No bills here".
- Permissions: Owner only, as in US-GST-001.

Business rules:
- The app does not decide whether such a bill should have had GST. It never works out tax from the product's GST rate.
- Bills without GST count in total sales, but never change the GST to pay.
- Fully returned bills are not counted. Partly returned bills count with what is left.
- Composition dealers do not get the note or the check.
- The note is in English, Hindi and Marathi. The title and explanation of the check are always in English (see Q-038).

Source: `lib/features/gst/presentation/pages/gst_module_page.dart` (`_withoutGstNote`), `lib/features/gst/presentation/pages/gst_tax_details_page.dart` (`GstTaxDetailsPage.showWithoutGst`), `lib/features/gst/presentation/pages/gst_fix_issues_page.dart` (`GstFixIssuesPage._openFixTarget`), `lib/features/gst/domain/gst_summary_engine.dart` (`GstSummaryEngine.build`), `lib/features/gst/domain/gst_sale_report_policy.dart` (`GstSaleReportPolicy`)

Inventory IDs: INV-GST-008, INV-GST-009, INV-GST-010, INV-GST-011

### US-GST-003: See all sales and purchases of a period
Status: Implemented

As a shop owner, I want to see every sale and purchase behind the GST figures, so that I can check that nothing is missing.

Acceptance criteria:
- Success (home): Given sales with and without GST, when I open My GST, then "Sales and purchases" shows both amounts with the number of bills, the total sales and the purchases.
- Success (sales list): Given I open Tax details, when I choose Sales, then "All bills" lists each bill with customer, number, date and total. Bills with GST also show the taxable value and the tax.
- Success (purchase list): Given purchases without GST or goods returned to a supplier, when I choose Purchases, then they are listed after the purchases with GST. Returns have a minus amount in red.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given a list has no entries, when I open it, then a short message is shown, for example "No bills here".
- Permissions: Owner only, as in US-GST-001.

Business rules:
- Each sale shows its GST rate, "Mixed rates" when its items have different rates, or "Without GST".
- Amounts are after goods returned by customers. A fully returned bill is not listed.
- The Sales tab opens on "All bills" when there are sales. The lists for customers with a GST number, other customers and returns hold only bills with GST, except for composition dealers.
- On web, Windows and macOS the lists are tables (US-GST-012).
- The lists by customer type are named "With GST number" and "Other customers" in simple words, B2B and B2CS in CA terms.
- The purchase amount on the home page is after returns. Returns are not counted as purchase bills.

Source: `lib/features/gst/presentation/pages/gst_module_page.dart` (`_salesPurchaseCard`), `lib/features/gst/presentation/pages/gst_tax_details_page.dart` (`_sales`, `_saleCard`, `_purchases`), `lib/features/gst/domain/gst_tally_models.dart` (`GstTallyReport.allSales`, `GstTallyReport.allPurchases`), `lib/features/gst/data/services/gst_tally_data_loader.dart` (`GstTallyDataLoader.saleLine`)

Inventory IDs: INV-GST-012, INV-GST-013, INV-GST-014, INV-GST-015

### US-GST-004: See the filing dates
Status: Implemented

As a shop owner, I want to see when my GST returns are due, so that I do not file late.

Acceptance criteria:
- Success: Given December is chosen, when I look at the dates, then I see GSTR-1 by 11 January and GSTR-3B by 20 January.
- Success (composition): Given my shop is a composition dealer and a month from October to December is chosen, when I look at the dates, then I see only CMP-08 by 18 January.
- Success (days): Given a date is shown, when I look beside it, then I see the days left, that it is due today, or how many days it is overdue.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given a period without records, when the page opens, then the dates are still shown.
- Permissions: Owner only, as in US-GST-001.

Business rules:
- GSTR-1: the 11th of the month after the period ends. GSTR-3B: the 20th of that month. CMP-08: the 18th of the month after the quarter in which the period ends.
- With fewer than 7 days left, or when overdue, the days are shown in red.
- The dates are for monthly filers. The app does not know whether a return was already filed.

Source: `lib/features/gst/domain/gst_models.dart` (`GstPeriod.gstr1DueDate`, `gstr3bDueDate`, `cmp08DueDate`), `lib/features/gst/presentation/pages/gst_module_page.dart` (`_deadlineCard`, `_deadlineRow`)

Inventory IDs: INV-GST-016, INV-GST-017

### US-GST-005: Send the GST report to the CA
Status: Implemented

As a shop owner, I want one GST report with every bill of the period, so that my CA can file without asking me for more.

Acceptance criteria:
- Success (PDF): Given a period with records, when I tap "Send report to my CA", then the PDF report opens in a preview.
- Success (Excel): Given I tap "Excel / Tally / JSON formats" (the download icon in the top bar of US-GST-011), when I choose "CA Workbook (Excel CSV)", then a file with the same sections opens in a preview.
- Success (first page): Given the report is open, when I read the first page, then I see the GST to pay in cash, its CGST + SGST + IGST, the GSTR-3B and GSTR-1 dates, total sales, GST collected, credit used and credit carried forward.
- Success (sales register): Given bills with and without GST, when I read the sales register, then every bill is listed. Those without GST show "No GST" and no tax, and there are totals With GST, Without GST and Total.
- Success (purchase register): Given purchases without GST and goods returned to suppliers, when I read the purchase register, then they are listed too, as "No GST" and as "Returned" with minus amounts.
- Validation: Given the figures of the chosen period are still loading, when I look at the send buttons on My GST, then they cannot be used.
- Errors: Given the report cannot be made, when it fails, then the message "Export failed" is shown with the error.
- Empty states: Given a period without records, when I tap send on My GST, then the app asks "Export a NIL report?" first. A register without entries says so, for example "No sales in this period."
- Permissions: Owner only, as in US-GST-001.

Business rules:
- Order: first page, 1 output tax, 2 input tax credit, 3 net GST payable, 4 profit, 5 salary, 6 set-off working, 7 to 12 workings (US-GST-006), then the registers of sales, purchases, expenses and salary, and notes.
- Tax details sends the same report as the home page.
- The PDF has the black and white look of the other reports (US-REPT-002). On page 1 the shop name is above the large title, with the GSTIN below it and the period and kind of return at the right. The address, phone, logo and time of making are not printed. "GST TO PAY IN CASH" is in a black box. Amounts have ₹.
- At the bottom of every page are the website, a short note with the period, and "Page x of y".
- On web, Windows and macOS the formats open in a side drawer (US-CORE-012). On other devices they open in a sheet from the bottom.
- On web, Windows and macOS the preview of the PDF and of the CSV files fills the whole window (US-REPT-004). On other devices it is a full page.
- A bill whose items have different rates shows "Mixed" as its rate.
- Labour, delivery, other charges and round off are in the column "Other". In the PDF this column appears only when a bill has such amounts.
- A fully returned bill is not in the sales register. Its amount is in the sales check (US-GST-006).
- The report is always in English. Names of shops, customers, suppliers and goods are printed as typed, also in Marathi or Hindi.
- The files for Tally and for the GSTR-1 portal (JSON) hold only bills with GST, except for composition dealers. The sending window does not say this.

Source: `lib/features/gst/presentation/gst_export_actions.dart` (`GstExportActions`), `lib/features/gst/data/services/gst_tally_pdf_builder.dart` (`GstTallyPdfBuilder`), `lib/core/printing/report_style.dart` (`ReportStyle`), `lib/features/gst/data/services/gst_tally_csv_builder.dart` (`GstTallyCsvBuilder`), `lib/features/gst/data/services/gst_tally_data_loader.dart` (`GstTallyDataLoader.loadReport`), `lib/features/gst/data/services/gst_export_service.dart` (`GstExportService`), `lib/features/gst/presentation/pages/gst_module_page.dart` (`_exportWithNilGuard`, `_canExport`)

Inventory IDs: INV-GST-018, INV-GST-019, INV-GST-020, INV-GST-021, INV-GST-022, INV-GST-023, INV-GST-024

### US-GST-006: Give the CA ready workings for the returns
Status: Implemented

As a shop owner, I want the GST report to contain the figures for each return, so that my CA does not have to add them up from the registers.

Acceptance criteria:
- Success (sales check): Given any period, when the CA reads section 7, then the total of all sale bills, less customer returns, equals GST bills plus GST, cess, bills without GST and other charges.
- Success (rates): Given a bill with 5% and 18% items, when the CA reads section 8, then its amounts are divided between 5% and 18%.
- Success (GSTR-3B): Given section 9, when the CA reads it, then it has rows 3.1(a), 3.1(c), 3.2, 4(A)(5) and 6.1. Bills without GST are a separate row marked "CA to decide".
- Success (GSTR-1): Given section 10, when the CA reads it, then sales are grouped in tables 4A, 5, 7 and 8, and the number of bills with the first and last bill number is given for table 13.
- Success (HSN): Given section 11, when the CA reads it, then goods sold with GST are added up by HSN code, unit and rate. Goods without a code show "Missing".
- Success (months): Given a period with records in several months, when the CA reads section 12, then each month shows GST collected, old credit, new credit, cash to pay and credit left.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given no goods were sold with GST, when the report is made, then section 11 is left out. Given only one month, then section 12 is left out.
- Permissions: Owner only, as in US-GST-001.

Business rules:
- The tax of a bill is always the tax saved on the bill. It is divided over the items by their rates; the largest item takes the last paisa.
- GSTR-1 table 5 has other-state bills above Rs. 1 lakh (100000) without a customer GSTIN. Any customer with something typed as GSTIN counts as 4A.
- All amounts are after goods returned by customers. There is no separate credit note table. This differs from the JSON file (see Q-035).
- For several months, section 9 says to choose a single month to fill the return.
- The bill count for table 13 includes bills without GST but not fully returned bills (see Q-039).
- PDF and Excel use the same rows.

Source: `lib/features/gst/domain/gst_ca_workings.dart` (`GstCaWorkings.tables`), `lib/features/gst/domain/gst_tally_report_engine.dart` (`GstTallyReportEngine.splitBill`)

Inventory IDs: INV-GST-025, INV-GST-026, INV-GST-027, INV-GST-028, INV-GST-029, INV-GST-030

### US-GST-007: Warn in the report about points to check before filing
Status: Implemented

As a shop owner, I want the report to name what still needs attention, so that my CA and I solve it before filing.

Acceptance criteria:
- Success: Given at least one point needs attention, when I open the report, then the first page has a box "CHECK BEFORE FILING" with a numbered list. The Excel file has the same list.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given nothing needs attention, when I open the report, then the box is not there.
- Permissions: Owner only, as in US-GST-001.

Business rules:
- Points: shop GSTIN missing or not valid; sale bills without GST, with number and value; products sold with GST without an HSN code; purchases with credit but no valid supplier GSTIN, with the credit; purchases entered without GST; goods returned that belong to purchases outside the period.
- Composition dealers do not get the box.
- This list is made separately from "Fix before filing" on the screen, so the two do not have exactly the same points.

Source: `lib/features/gst/domain/gst_ca_workings.dart` (`GstCaWorkings.points`), `lib/features/gst/data/services/gst_tally_pdf_builder.dart` (`_pointsBox`)

Inventory IDs: INV-GST-031

### US-GST-008: Give up the credit on goods returned to a supplier
Status: Implemented

As a shop owner, I want the credit on goods I sent back to be taken off, so that I do not claim too much.

Acceptance criteria:
- Success: Given I bought goods with GST in the period and returned part of them, when I open My GST, then the credit is lower by the same part, and the return is in the purchase register with minus amounts.
- Success (purchase without credit): Given the purchase had no GST or no claimed credit, when goods are returned, then the return is listed but the credit does not change.
- Validation: None in code.
- Errors: Given the purchase returns cannot be read, when the page opens, then the credit is not reduced and no message is shown (see Q-036).
- Empty states: Given the goods were bought outside the period, when I open the report, then the credit is not reduced. "CHECK BEFORE FILING" gives the number of such returns.
- Permissions: Owner only, as in US-GST-001.

Business rules:
- A return is matched to the latest purchase of the same product (or product name) in the period, with purchases that carry credit first.
- The part is the returned quantity divided by the bought quantity, at most all of it. Without quantities, amounts are used.
- The credit is given up in the month of the return. If it is more than the other credit of that month, the GST to pay goes up.

Source: `lib/features/gst/data/services/gst_tally_data_loader.dart` (`GstTallyDataLoader.purchaseReturnLines`), `lib/features/gst/data/services/gst_data_loader.dart` (`GstDataLoader.loadPurchaseReturns`), `lib/features/gst/domain/gst_summary_engine.dart` (`matchPurchaseForReturn`, `purchaseReturnFraction`)

Inventory IDs: INV-GST-032

### US-GST-009: Estimate the tax of a composition dealer
Status: Implemented

As a shop owner registered as a composition dealer, I want to see my turnover and the tax on it, so that I can prepare CMP-08.

Acceptance criteria:
- Success (screen): Given my shop is a composition dealer, when I open My GST, then I see total sales and the tax at 1%, half CGST and half SGST.
- Success (report): Given I send the report, when I open it, then it has "CMP-08 WORKING": all sale bills, less customer returns, turnover, CGST at 0.5%, SGST at 0.5% and tax at 1%.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given no records in the period, when the page opens, then "No bills in this period yet" is shown.
- Permissions: Owner only, as in US-GST-001.

Business rules:
- The 1% is for traders and manufacturers and is only a guide. The screen and the report say that restaurants and service providers pay another rate and to ask the CA.
- Exempt goods are not taken out of the turnover. The report says so for traders.
- Sections 1 to 12 and the profit are left out. The registers are included.
- The screen and the report still say that composition dealers do not use this report (see Q-037).

Source: `lib/features/gst/domain/gst_ca_workings.dart` (`GstCaWorkings.tables`), `lib/features/gst/presentation/pages/gst_module_page.dart` (`_compositionHero`, `_compositionBanner`), `lib/features/gst/domain/gst_tally_report_engine.dart` (`GstTallyReportEngine.build`)

Inventory IDs: INV-GST-033, INV-GST-034

### US-GST-010: See the profit of the period
Status: Implemented

As a shop owner, I want the profit to count all my sales and purchases, so that it matches my business and not only my GST bills.

Acceptance criteria:
- Success: Given records in the period, when I open My GST, then "Cost and profit" shows the cost of purchases, expenses and salary, and the net profit.
- Success (report): Given sales without GST or other charges, when I read section 4 of the report, then they are separate lines added to the sales.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given a period without records, when the page opens, then the card is not shown.
- Permissions: Owner only, as in US-GST-001.

Business rules:
- Net profit = sales with GST (value before GST) + sales without GST + other charges and round off - purchases - expenses - gross salary - employer PF and ESI.
- Purchases include those without GST, and are after returns. GST on purchases and expenses is a cost only when no credit is claimed.
- Purchases of the period count in full, also when the goods are not sold yet.
- Profit % of sales = net profit / all of the income above, shown with 1 decimal.
- Not shown for composition dealers.

Source: `lib/features/gst/domain/gst_tally_report_engine.dart` (`GstTallyReportEngine.build`), `lib/features/gst/domain/gst_tally_models.dart` (`GstTallyIncome`, `profitPercentOfSales`), `lib/features/gst/presentation/pages/gst_module_page.dart` (`_tallyProfitCard`), `lib/features/gst/data/services/gst_tally_pdf_builder.dart` (`incomeRows`)

Inventory IDs: INV-GST-035, INV-GST-036

### US-GST-011: See My GST on one wide page on web and desktop
Status: Implemented

As a shop owner on web, Windows or macOS, I want the GST of the period on the whole width of the window, so that I see tax, sales, profit and dates together.

Acceptance criteria:
- Success: Given a window at least 980 wide, when I open My GST, then a bar at the top has the periods Month, Last month, 3 months, Full year and Custom, the name of the period, "Tax details", a download icon and "Send report to my CA". It stays in place while I scroll.
- Success (cards): Given records in the period, when the page is loaded, then "GST to pay in cash" is next to "How we got this", and "Sales and purchases" is next to "Cost and profit".
- Success (side column): Given at least 1000 of width for the cards, when I look to the right, then I see "Filing Dates" and the points to fix, one row for each point, with "Fix these now" below. With less width both are below the other cards.
- Success (bills without GST): Given such bills, when the page is loaded, then the note with "See these bills" is above the cards (US-GST-002).
- Validation: Given the period is loading, or a report is being made, when I look at the bar, then the report and the download icon cannot be used. They can be used only when the loaded figures belong to the chosen period.
- Errors: Same as US-GST-001. After the message is gone, the page says "No bills in this period yet" (Q-106).
- Empty states: Given no records in the period, then "No bills in this period yet" and the filing dates are shown, without the points to fix. Given nothing needs to be fixed, then a card says "Everything looks ready for this period".
- Permissions: Owner only, as in US-GST-001.

Business rules:
- All figures are the same as on the phone layout (US-GST-001, US-GST-003, US-GST-004, US-GST-010).
- When credit is left, it is shown in the first card, also when there is something to pay.
- In light mode the card "GST to pay in cash" has the colour chosen in the Theme drawer (US-CORE-003), with white text. In dark mode it is dark.
- Composition dealers see their turnover and tax in place of the first two cards, and no "Cost and profit" (US-GST-009).
- In a narrower window, and on phones, tablets and Linux, the page keeps the phone layout.

Source: `lib/features/gst/presentation/pages/gst_module_page.dart` (`_GstModulePageState._desktopBody`, `_canExport`, `_exportWithNilGuard`, `_explain`), `lib/features/gst/presentation/widgets/gst_desktop_home.dart` (`GstDesktopToolbar`, `GstDesktopHome`), `lib/core/ui/desktop_canvas.dart` (`DesktopCanvas.wide`)

Inventory IDs: INV-GST-037, INV-GST-038, INV-GST-039, INV-GST-040

### US-GST-012: Read the tax details as tables on web and desktop
Status: Implemented

As a shop owner on web, Windows or macOS, I want bills and purchases in rows and columns, so that I can compare them quickly.

Acceptance criteria:
- Success: Given Tax details is open, when I choose a list of sales, customer returns, purchases or product codes, then it is a table with a heading that stays in place while I scroll.
- Success (columns): Given the list of all bills, when I read it, then it has date, customer with bill number, GST rate, taxable value, tax and total.
- Success (long texts): Given a cell with two lines, when I point at it, then its full text appears.
- Success (wording): Given Tax details, when I look below the title, then the tabs and the choice between simple words and CA terms are in one row.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given a list has no entries, then a short message is shown, as in US-GST-003.
- Permissions: Owner only, as in US-GST-001.

Business rules:
- The rows and amounts are the same as in the cards on a phone. Bills without GST show "—" for taxable value and tax.
- Returns are shown in red. The columns cannot be sorted.
- This does not depend on the width of the window.

Source: `lib/features/gst/presentation/pages/gst_tax_details_page.dart` (`_GstTaxDetailsPageState._billsTable`, `_b2bTable`, `_b2csTable`, `_creditNoteTable`, `_purchaseTable`, `_hsnTable`), `lib/features/gst/presentation/widgets/gst_register_table.dart` (`GstRegisterTable`)

Inventory IDs: INV-GST-041, INV-GST-042

### US-GST-013: Open the right page for each point to fix
Status: Implemented

As a shop owner, I want a button at each point under "Fix before filing", so that I can correct it at once.

Acceptance criteria:
- Success: Given points to fix, when I tap "Fix these now" on My GST, then "Fix before filing" lists them with their explanation and a button, for example "Open Shop Details".
- Success (web and desktop): Given web, Windows or macOS, when I read the list, then the button is at the right of its point. On other devices it is below it.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given nothing to fix, then the page says "Everything looks ready for this period".
- Permissions: Owner only, as in US-GST-001.

Business rules:
- The points are grouped by how important they are. Which points there are is described only for bills without GST (US-GST-002).

Source: `lib/features/gst/presentation/pages/gst_fix_issues_page.dart` (`GstFixIssuesPage._issueCard`, `_desktopIssueCard`, `_openFixTarget`)

Inventory IDs: INV-GST-043
