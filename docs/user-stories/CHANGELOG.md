# Changelog

## 2027-01-02 (UPDATE, preview of bills in the whole window on web and desktop)

- Reason: the user wanted a real print preview on the computer with the buttons at the top right. Bills, quotations and order invoices now fill the window like reports. Print, Download, Scan QR and WhatsApp are at the top right only, and the details stay at the right until they are hidden. The app tour says where the buttons are. Phones, and what is printed, saved or sent, are unchanged.
- Added: US-PRNT-015
- Updated: US-REPT-004, US-CUST-011, US-CORE-014, US-TOUR-007
- Removed: none
- Questions: Q-124 extended

## 2027-01-02 (UPDATE, title of the normal A4 bill between two lines)

- Reason: the user wanted the title of the full-page bill between two lines. It is now black text on white between two thin black lines, no longer white text on a black bar. The POS receipt keeps its black bar. The titles, the amounts and the order of the parts are unchanged.
- Added: none
- Updated: US-PRNT-013
- Removed: none
- Questions: none

## 2027-01-02 (UPDATE, payment type of a bill)

- Reason: the user wanted to correct the payment type of received money and to filter the invoices by it, without changing the ledger calculations. The bill details have a pencil beside the payment type. It changes only the type, on the bill and on its payments in the ledger, and is synced. The invoices show the type and can be filtered by it. A payment taken on the customer page now gives the bills its type, and online payments no longer look like cash in the customer details. The app tour explains it. Amounts, balances and stock are unchanged.
- Added: US-BILL-053, US-BILL-054, US-BILL-055, US-CUST-015, US-CUST-016, US-SYNC-013
- Updated: US-BILL-007, US-BILL-046, US-BILL-048, US-BILL-051, US-CORE-017, US-TOUR-002, US-TOUR-008
- Removed: none
- Questions: Q-144 added; Q-014 and Q-016 extended

## 2027-01-02 (UPDATE, new layout of the normal A4 bill)

- Reason: the shop owner wanted the totals of the full-page bill like those of the receipt, and a better design. The normal A4 bill now has a white header, the same titles and order of totals as the POS receipt, the customer's GSTIN, a table with the GST of each rate, and readable terms that can continue on the next page. The tax of an item is the one really charged; with GST inside the price it was printed too high before. The phone number follows the setting to show customer details. Marathi and Hindi letters are no longer cut at the top, also on the receipt. Only the print changed: no saved amount, stock or ledger. The normal A4 order invoice is unchanged.
- Added: US-PRNT-013, US-PRNT-014
- Updated: US-PRNT-001, US-PRNT-002, US-PRNT-003, US-PRNT-005, US-PRNT-008, US-PRNT-009
- Removed: none
- Questions: none

## 2027-01-02 (UPDATE, barcode of a bill, bill details on web and desktop)

- Reason: the user wanted a barcode at the end of each bill, to open the bill when the customer comes back, and new bill details on the computer. Every saved bill now ends with a barcode. It opens the bill from Invoices, Billing and the return page. The bill details on web, macOS and Windows have a new layout and keys. The app tour explains the scan. Scanning changes no data. Stock, payments and the ledger are calculated as before.
- Added: US-BILL-049, US-BILL-050, US-BILL-051, US-BILL-052, US-PRNT-012
- Updated: US-BILL-040, US-BILL-048, US-PRNT-002, US-PRNT-004, US-TOUR-002, US-TOUR-008
- Removed: none
- Questions: Q-143 added and resolved on the same day (the camera tries a code that was not found again after 3 seconds, US-BILL-049)

## 2027-01-02 (UPDATE, batch in the purchase and stock tables)

- Reason: the user wanted to see the batch in both tables. The purchase table has a column with the batch number and expiry. The stock table has one with the oldest batch and the number of others. The opened batches in Stock show number and expiry too, also on phones. The app tour explains it. Amounts, stock, the ledger and the search are unchanged.
- Added: none
- Updated: US-PURC-015, US-PURC-016, US-PURC-020, US-STOCK-002, US-STOCK-003, US-TOUR-002, US-TOUR-008
- Removed: none
- Questions: none

## 2027-01-02 (UPDATE, corrections after the tables)

- Reason: mistakes found while writing the stories of the tables were corrected in the app. The menu "Columns" has no line without a name. The bill list and its report sort by the final amount, on phones too. The figures above the company list use the same search as the list, on all devices. The expense table says "No results found" when a search, a category, or a period other than All and This Month finds nothing. The stock table shows that stock expired. In the invoice table, Custom shows dates only while they are applied.
- Added: none
- Updated: US-CORE-020, US-BILL-007, US-BILL-048, US-COMP-001, US-EXPN-001, US-STOCK-002
- Removed: none
- Questions: Q-135, Q-136, Q-137, Q-139, Q-140 resolved; Q-142 partly resolved (phones still show the dates)

## 2027-01-02 (UPDATE, tables for all lists on web and desktop)

- Reason: the user wanted the table of the purchases on all product, supplier and sales pages of the web and desktop app. Products, stock, suppliers, companies, customers, invoices, quotations, orders, expenses and the return history are now tables in wide windows. They share one table, described once in Shared parts of the app. Phones and narrower windows keep the cards. The figures above the supplier list now follow the same search as the list, on all devices. The app tour has a step "The Table" in ten tours. Saved data and the ledger are unchanged.
- Added: US-CORE-017, US-CORE-018, US-CORE-019, US-CORE-020, US-PROD-004, US-STOCK-002, US-STOCK-003, US-SUPP-005, US-COMP-001, US-CUST-013, US-CUST-014, US-BILL-048, US-QUOT-005, US-EVNT-015, US-EXPN-001, US-PRET-002
- Updated: US-SUPP-004, US-EVNT-004, US-BILL-007, US-BILL-046, US-TOUR-002, US-TOUR-008; only the source paths of US-PURC-015, US-PURC-016, US-PURC-017, US-PURC-019, US-PURC-020, US-PURC-021
- Removed: none
- Questions: Q-135, Q-136, Q-137, Q-138, Q-139, Q-140, Q-141, Q-142 added; Q-114 extended

## 2027-01-02 (UPDATE, purchase table on web and desktop)

- Reason: the user wanted a better purchase list on the computer, as a table. In wide windows on web, macOS and Windows the purchases are now a table with sorting, search, pages, a total row, tick boxes, and a choice of columns and row height. The report follows the search. Phones and narrower windows keep the cards. The filters, which had no story yet, are now described. The app tour has three new steps. Saved data, amounts and the ledger are unchanged.
- Added: US-PURC-015, US-PURC-016, US-PURC-017, US-PURC-018, US-PURC-019, US-PURC-020, US-PURC-021
- Updated: US-PURC-001, US-TOUR-002, US-TOUR-008
- Removed: none
- Questions: Q-134 added

## 2027-01-01 (UPDATE, custom fields in Purchase Settings, batch number in reports)

- Reason: the user wanted to add custom fields for products from Purchase Settings too, and to see the batch number in every report that lists goods. Both settings pages now show the same list, and a new field appears in the open purchase form. The purchase, stock and sales reports and the Business Reports with goods have a "Batch" column. The stock report with its first columns is now landscape. The app tour explains both. Totals, stock, the ledger and the printed bill are unchanged.
- Added: US-PROD-003, US-PURC-014, US-REPT-005
- Updated: US-PURC-001, US-STOCK-001, US-BILL-007, US-TOUR-002
- Removed: none
- Questions: Q-130, Q-131, Q-132, Q-133 added

## 2027-01-01 (UPDATE, black and white look of the report PDFs)

- Reason: the user wanted every report to look like a design they sent. All report PDFs, also those of My GST, are now black and white with a large title, the most important figure in a black box, ₹ in the main figures, bold instead of coloured status words, and letters and columns that follow the content. Figures, totals, filters, Excel files, bills, quotations, order invoices and receipts are unchanged.
- Added: none
- Updated: US-REPT-001, US-REPT-002, US-REPT-003, US-BILL-007, US-PURC-001, US-EVNT-005, US-STOCK-001, US-CUST-011, US-GST-005
- Removed: none
- Questions: Q-129 added

## 2027-01-01 (UPDATE, GST preview in the whole window, no second supplier while buying)

- Reason: two gaps found while writing the stories below were closed. The preview of the GST report now fills the window on web and desktop like the other reports. Adding a supplier while buying also finds an older supplier by its whole name with the middle name.
- Added: none
- Updated: US-GST-005, US-REPT-004, US-PURC-013
- Removed: none
- Questions: Q-123 resolved; Q-125 now only about the supplier card and the search of the list

## 2027-01-01 (UPDATE, reports in the whole window, suppliers as agencies)

- Reason: wide reports could not be read on a computer, and suppliers are agencies with a person to talk to. On web and desktop a report preview now fills the window and has its buttons at the top. The columns of the purchase report follow their content. A supplier has one agency name and an optional supplier person. The app tour explains both. Figures, purchases already saved and the ledger are unchanged.
- Added: US-REPT-004, US-SUPP-003, US-SUPP-004, US-PURC-013
- Updated: US-PURC-001, US-CUST-011, US-BILL-007, US-EVNT-005, US-STOCK-001, US-GST-005, US-TOUR-002, US-TOUR-007
- Removed: none
- Questions: Q-123, Q-124, Q-125, Q-126, Q-127, Q-128 added

## 2027-01-01 (UPDATE, full name also when My Profile has only a part of it)

- Reason: the user wanted the full name of the user. When the name in My Profile is only a part of the sign-up name, the full one is shown. My Profile and the welcome message after sign-in now use the same name as the menus.
- Added: none
- Updated: US-DASH-006, US-AUTH-001
- Removed: none
- Questions: none

## 2027-01-01 (UPDATE, refresh always asks the server, failed signals are kept)

- Reason: two gaps found while writing the stories on fewer reads were closed. Pulling down the two ledgers and My GST, and the refresh button of the ledgers, now ask the server. A failed signal to other devices is sent again and no longer overwritten.
- Added: none
- Updated: US-SYNC-009, US-SYNC-010, US-CUST-012
- Removed: none
- Questions: Q-121, Q-122 resolved

## 2027-01-01 (UPDATE, fewer reads from the server)

- Reason: reading the shop's data from the server cost too much. A download is now skipped when the server shows that nothing changed, an unsent signal to other devices is kept, and some full downloads are not repeated. Pages, buttons and the calculation of the ledger are unchanged.
- Added: US-SYNC-009, US-SYNC-010, US-SYNC-011, US-SYNC-012, US-BILL-047, US-CUST-012
- Updated: US-SYNC-001, US-SYNC-003
- Removed: none
- Questions: Q-121, Q-122 added

## 2027-01-01 (UPDATE, full name of the owner in the menus)

- Reason: the user wanted the full name for the account. The account tile and the top of the side menu now show first, middle and last name from sign-up instead of only the first name, on up to 3 lines. A name saved in My Profile still comes first.
- Added: none
- Updated: US-DASH-006, US-DASH-004
- Removed: none
- Questions: none

## 2027-01-01 (UPDATE, arrow on the button that collapses the menu)

- Reason: the user found the old icon of the button unclear. It is now a double arrow that points to where the menu will move. What the button does and its tooltips are unchanged.
- Added: none
- Updated: US-DASH-004
- Removed: none
- Questions: none

## 2027-01-01 (UPDATE, raised look of the menu bar and cards)

- Reason: the user wanted a 3D look. The menu bar on web and desktop, cards, search boxes, chips and desktop buttons are drawn raised. Only the appearance changed; menu items, access, actions, figures and ledger are unchanged.
- Added: none
- Updated: US-DASH-004, US-CORE-003
- Removed: none
- Questions: none

## 2026-12-31 (UPDATE, pages open faster)

- Reason: pages opened slowly. The dashboard calculates its figures once on opening, the bill list no longer syncs without end, hidden sections wait until they are opened, lists are read once on opening, and unread copies of lists are removed. Figures, ledger and layout are unchanged.
- Added: US-DASH-007, US-BILL-046, US-CORE-015, US-CORE-016
- Updated: US-SYNC-003
- Removed: none
- Questions: Q-119 added and resolved, Q-120 added

## 2026-12-30 (UPDATE, drug schedule in Add Purchase)

- Reason: the Schedule H1 register needs a drug schedule on the product, but only the full product form had the field. Medical shops can now also choose it in Add Purchase. Prices, stock and ledger are unchanged.
- Added: US-PURC-011, US-PURC-012
- Updated: US-PURC-006
- Removed: none
- Questions: Q-118 added

## 2026-12-30 (UPDATE, first bill during the first download)

- Reason: the first bill after a new sign-in waited or failed while all data was downloaded. Downloaded records are now saved in short steps, and a bill and its PDF go first. The order of bill, ledger and payment and all calculations are unchanged.
- Added: US-SYNC-006, US-SYNC-007, US-SYNC-008
- Updated: US-PRNT-006, US-BILL-001, US-CUST-002, US-AUTH-006
- Removed: none
- Questions: Q-115, Q-116, Q-117 added

## 2026-12-30 (UPDATE, movement of pages, drawers, popups and paper)

- Reason: the user wanted animation when moving between screens, for drawers and for printing. Only movement was added; no bill, stock or ledger code changed.
- Added: US-CORE-014, US-PRNT-011
- Updated: US-PRNT-007
- Removed: none
- Questions: none

## 2026-12-30 (UPDATE, one layout for all report PDFs)

- Reason: the report PDFs now share one design with the shop heading, main figures on page 1, column names on every page and a TOTAL row. How figures are written changed, not their values. The Excel files and the GST report PDFs are unchanged.
- Added: US-REPT-002, US-REPT-003, US-STOCK-001
- Updated: US-REPT-001, US-BILL-007, US-PURC-001, US-EVNT-005, US-CUST-011
- Removed: none
- Questions: Q-114 added

## 2026-12-30 (UPDATE, app tour only about its own module)

- Reason: the user wanted each tour to stay within its module, a "Finish" button at the end, and "Skip" at the bottom of the card. The message icon of a customer is now explained as SMS, not WhatsApp.
- Added: none
- Updated: US-TOUR-002, US-TOUR-007, US-TOUR-008
- Removed: US-TOUR-006
- Questions: none

## 2026-12-30 (UPDATE, two-step verification hidden for the time being)

- Reason: the user wanted two-step verification out of the settings for now. It is hidden, not removed; only people who have it on still see the menu line. Sign-in is unchanged.
- Added: US-AUTH-012, US-AUTH-013
- Updated: US-AUTH-003
- Removed: none
- Questions: Q-113 added

## 2026-12-30 (UPDATE, help of the phone tabs in the three-dot menu)

- Reason: the user wanted the help of the tab pages inside the options drawer, so the top bar of the main screen has only two buttons. Other pages, web and desktop keep their help button. The tour "Start Here" now tells this on phones.
- Added: none
- Updated: US-TOUR-003, US-TOUR-007
- Removed: none
- Questions: none

## 2026-12-30 (UPDATE, buttons at the end of the phone top bar)

- Reason: the buttons at the right end of the phone top bar looked too heavy. They are now small icons in a new order, the tour button has a help icon, and it is also shown on phones narrower than 360. What the buttons do is unchanged.
- Added: none
- Updated: US-TOUR-003, US-TOUR-007
- Removed: none
- Questions: none

## 2026-12-29 (UPDATE, app tour for every window, and fixes)

- Reason: the tour now explains every popup, drawer and page. Fixed: New Order did nothing on desktop, a purchase return could not be started on desktop, and Bluetooth printing failed after leaving Billing or Invoices.
- Added: US-TOUR-007, US-TOUR-008, US-PRET-001, US-PRNT-010
- Updated: US-TOUR-002, US-TOUR-003, US-TOUR-005, US-EVNT-001, US-DASH-005
- Removed: none
- Questions: Q-110 resolved, Q-112 added

## 2026-12-29 (UPDATE, app tour)

- Reason: new guided tour, so that anyone can learn the app without training. New module TOUR.
- Added: US-TOUR-001, US-TOUR-002, US-TOUR-003, US-TOUR-004, US-TOUR-005, US-TOUR-006
- Updated: US-DASH-005
- Removed: none
- Questions: Q-110, Q-111 added

## 2026-12-29 (UPDATE, name on the account tile)

- Reason: the account tile showed a part of the email instead of the name, and the highlighted row could be seen behind the tile in a low window.
- Added: US-DASH-006
- Updated: US-DASH-004
- Removed: none
- Questions: none

## 2026-12-29 (UPDATE, new look of the menu bar and the bill summary)

- Reason: the user sent a design picture for the menu bar and the billing page on web and desktop. The Total card is now pale; this replaces the solid theme colour of the entry below. Looks only, no change to amounts.
- Added: none
- Updated: US-DASH-004, US-BILL-039, US-CORE-003
- Removed: none
- Questions: none

## 2026-12-29 (UPDATE, colour of the bill total and GST to pay)

- Reason: the user wanted these two cards in the theme colour, like the menu bar. Colours only, no change to amounts.
- Added: none
- Updated: US-CORE-003, US-BILL-039, US-GST-011
- Removed: none
- Questions: none

## 2026-12-29 (UPDATE, short years in the popup calendar)

- Reason: a typed year with two digits was read as the year 26. It now counts as 20xx.
- Added: none
- Updated: US-CORE-013
- Removed: none
- Questions: Q-108 resolved, Q-109 added

## 2026-12-29 (UPDATE, typed dates in the popup calendar)

- Reason: "Apply range" ignored typed dates that were not confirmed with Enter. It now uses them, and shows a message when a date cannot be read.
- Added: none
- Updated: US-CORE-013
- Removed: none
- Questions: Q-107 resolved, Q-108 added

## 2026-12-29 (UPDATE, popup calendar for date ranges, colour of the menu bar)

- Reason: Custom in My GST opened a calendar over the full screen. It now uses the same popup as the other pages, and the popup was improved. The menu bar on web and desktop now has the chosen theme colour, because the very dark shade looked different from the rest of the app.
- Added: US-CORE-013
- Updated: US-GST-001, US-CORE-003, US-DASH-004
- Removed: none
- Questions: Q-107 added

## 2026-12-29 (UPDATE, My GST on web and desktop)

- Reason: on web and desktop, My GST was the phone layout in a narrow column. The figures, the files and the phone layout are unchanged.
- Added: US-GST-011, US-GST-012, US-GST-013
- Updated: US-GST-003, US-GST-005
- Removed: none
- Questions: Q-106 added

## 2026-12-29 (UPDATE, stock limit in the desktop table and typing the shown limit)

- Reason: the desktop table still showed Meter for a line in Feet, and the shown limit could be refused because it is rounded.
- Added: none
- Updated: US-BILL-044
- Removed: none
- Questions: Q-105 resolved

## 2026-12-29 (UPDATE, stock limit shown in the second unit)

- Reason: the message for too little stock showed Meter for a line sold in Feet.
- Added: none
- Updated: US-BILL-044
- Removed: none
- Questions: Q-105 partly resolved

## 2026-12-29 (UPDATE, buy in one unit and sell in another)

- Reason: shops buy cable in Kg but sell it in Meter and Feet.
- Added: US-PURC-008, US-PURC-009, US-PURC-010, US-BILL-044, US-BILL-045
- Updated: US-BILL-010, US-BILL-011, US-BILL-038
- Removed: none
- Questions: Q-100 extended, Q-105 added

## 2026-12-28 (UPDATE, search box and price field of the wide billing page)

- Reason: a typed name could be deleted after a short pause, and a refused price of 0 stayed on the screen.
- Added: none
- Updated: US-BILL-040, US-BILL-041
- Removed: none
- Questions: Q-103 resolved, Q-104 partly resolved

## 2026-12-28 (UPDATE, new design of menu, headings, billing and invoices on web and desktop)

- Reason: the web, Windows and macOS app got a new design. Editing a line in the bill table also lost its batch, expiry and inner unit before. Phones and tablets are unchanged.
- Added: US-BILL-039, US-BILL-040, US-BILL-041, US-BILL-042, US-BILL-043
- Updated: US-DASH-004, US-DASH-005, US-CORE-003, US-BILL-001, US-BILL-008, US-BILL-018
- Removed: none
- Questions: Q-102 updated, Q-103 and Q-104 added

## 2026-12-28 (UPDATE, menu bar arrows on web and desktop)

- Reason: the arrows to expand the menu bar did nothing in a window narrower than 900, and their tooltips were always in English.
- Added: none
- Updated: US-DASH-004
- Removed: none
- Questions: Q-102 partly resolved

## 2026-12-28 (UPDATE, menu bar, page heading and side drawers on web and desktop)

- Reason: the web, Windows and macOS app got a standard desktop layout. Phones and tablets are unchanged.
- Added: US-DASH-004, US-DASH-005, US-CORE-012
- Updated: US-PURC-001
- Removed: none
- Questions: Q-006 partly resolved, Q-102 added

## 2026-12-28 (UPDATE, bills and pending report without a long loader after a new installation)

- Reason: after a new installation, the first bill preview or pending report waited for the shop details while the first download used the connection.
- Added: US-CUST-011
- Updated: US-PRNT-006, US-PRNT-007
- Removed: none
- Questions: Q-033 extended, Q-101 added

## 2026-12-28 (UPDATE, returns counted in the unit that was sold)

- Reason: a sold strip could be raised to 10 on the return page, because tablets were counted. Two lines of the same product could also share one quantity.
- Added: US-BILL-038
- Updated: US-BILL-034, US-BILL-036
- Removed: none
- Questions: Q-100 added

## 2026-12-28 (UPDATE, replace products of a bill)

- Reason: the user asked for an option beside the return, to take products back, bill new ones and settle only the difference.
- Added: US-BILL-036, US-BILL-037, US-CUST-010, US-DASH-003
- Updated: US-BILL-008
- Removed: none
- Questions: Q-098 and Q-099 added

## 2026-12-28 (UPDATE, right value of a returned bill with a service charge)

- Reason: a service charge was counted twice when a bill was returned, so the balance of the customer went below zero. The profit of bills with a service charge was too high too.
- Added: US-DASH-002
- Updated: US-BILL-034, US-CUST-002
- Removed: none
- Questions: Q-096 and Q-097 added

## 2026-12-27 (UPDATE, company name on the start page)

- Reason: the user asked for "Powered by" in very small letters above "Chaturbhuj Solutions" at the end of the start page, in place of the version number. The loading page on the web shows the same. An earlier text of the same day, "CHATURBHUJ SOLUTIONS" on one line, was replaced.
- Added: none
- Updated: US-AUTH-005
- Removed: none
- Questions: none

## 2026-12-27 (UPDATE, reset link email from the server)

- Reason: the email with the reset link now comes from the server in the C-Billing design. Firebase sends its own email only when the server cannot. The server part is not published yet.
- Added: none
- Updated: US-AUTH-008, US-AUTH-009
- Removed: none
- Questions: Q-085 extended, Q-091 partly resolved, Q-095 added

## 2026-12-26 (UPDATE, right balances after returns, and a faster look at sign-in)

- Reason: a returned bill became due again after a sync, a payment dated today could show a negative supplier balance, and entries could go to the wrong bill after a new sign-in. Sign-in now shows the shape of the first screen at once.
- Added: US-BILL-034, US-BILL-035, US-CUST-009, US-SUPP-001, US-SUPP-002 (new file `supplier.md`)
- Updated: US-CUST-002, US-PRNT-001, US-AUTH-001, US-AUTH-004
- Removed: none
- Questions: Q-011 partly resolved, Q-093 and Q-094 added

## 2026-12-26 (UPDATE, more pages wait for the settings after sign-in)

- Reason: on a phone, pages from Quick Actions and the side menu could open before the GST, unit and product settings were loaded.
- Added: none
- Updated: US-AUTH-004
- Removed: none
- Questions: Q-092 resolved

## 2026-12-26 (UPDATE, faster sign-in)

- Reason: the Sign In button showed its spinner for a long time, because the app asked the server one question after another. The questions are now asked together, and more steps go on after the app has opened.
- Added: none
- Updated: US-AUTH-001, US-AUTH-002, US-AUTH-003, US-AUTH-004, US-SUB-001
- Removed: none
- Questions: Q-067 extended, Q-092 added

## 2026-12-26 (UPDATE, new design of the password reset emails)

- Reason: the emails looked very plain. They now have the C-Billing logo and a clear design. The change is not published yet, and the text for the link email must still be pasted into the Firebase Console.
- Added: none
- Updated: US-AUTH-008, US-AUTH-009
- Removed: none
- Questions: Q-091 added

## 2026-12-26 (UPDATE, corrections stay while typing)

- Reason: small first letters such as in "de Souza" could not be kept, the full name in My Profile was left out, and the note of a manual supplier entry still had a sample text.
- Added: none
- Updated: US-CORE-010, US-CORE-011
- Removed: none
- Questions: Q-089 and Q-090 resolved

## 2026-12-26 (UPDATE, capital letters while typing and empty description fields)

- Reason: the owner asked for tidy names in the whole app and for description fields without sample text. Cleared texts of saved orders and quotations are now saved empty.
- Added: US-CORE-010, US-CORE-011, US-QUOT-004
- Updated: US-EVNT-002, US-AUTH-011
- Removed: none
- Questions: Q-052 resolved, Q-089 and Q-090 added

## 2026-12-26 (UPDATE, language of the QR display)

- Reason: the payment screen showed Marathi text although another language was selected. All its fixed texts now follow the selected language, which can also be changed without pairing again.
- Added: US-BILL-033
- Updated: US-BILL-021, US-BILL-022, US-BILL-024
- Removed: none

## 2026-12-26 (UPDATE, new waiting screen of the QR display)

- Reason: the owner wanted a bigger offer card, the discount in the right corner and no "Paired" label. A label with the saving was added.
- Added: none
- Updated: US-BILL-021, US-BILL-022, US-BILL-025, US-BILL-026, US-BILL-029, US-BILL-031
- Removed: none
- Questions: Q-049 reworded

## 2026-12-26 (UPDATE, discount of an offer rounded to 2 decimals)

- Reason: the typed discount is now rounded before it is checked, shown and saved, so "100% OFF" can no longer appear.
- Added: none
- Updated: US-BILL-031, US-BILL-032
- Removed: none

## 2026-12-26 (UPDATE, discounts and changing offers on the QR display)

- Reason: the owner wants to advertise a discount percent on the QR display. Offers can now also be changed, and the app asks before it deletes one.
- Added: US-BILL-031, US-BILL-032
- Updated: US-BILL-027, US-BILL-028, US-BILL-029, US-BILL-030
- Removed: none
- Questions: Q-080 resolved, Q-082 updated

## 2026-12-26 (UPDATE, sign up in two steps and sign in with a contact number)

- Reason: the owner asked for better sign-up pages and for sign-in with email or contact number. The first name is now required at sign-up. The server part for the contact number is not published yet.
- Added: US-AUTH-010, US-AUTH-011
- Updated: US-AUTH-001, US-AUTH-008
- Removed: none
- Questions: Q-086, Q-087, Q-088 added

## 2026-12-26 (UPDATE, new design of the pairing screen on the QR display)

- Reason: the scan screen of the QR agent app got a new design, with three steps that show where the pairing QR is, and a card when the pairing has expired.
- Added: none
- Updated: US-BILL-021, US-BILL-024, US-BILL-026
- Removed: none
- Questions: none

## 2026-12-26 (UPDATE, connection advice of the QR display behind an i icon)

- Reason: the owner did not want the connection warning on the waiting screen. The advice and "Scan pairing QR again" are now in a popup that an i icon opens while the display is disconnected.
- Added: none
- Updated: US-BILL-022, US-BILL-023, US-BILL-024, US-BILL-025
- Removed: none
- Questions: none

## 2026-12-26 (UPDATE, unpair the QR display from a popup)

- Reason: Unpair could be tapped by accident on the display, also by a customer. The button is gone; a tap on the logo of the waiting screen now asks first.
- Added: none
- Updated: US-BILL-022, US-BILL-024, US-BILL-026
- Removed: none
- Questions: none

## 2026-12-26 (UPDATE, new design of the payment screen on the QR display)

- Reason: the payment screen of the QR agent app got a new design, with the bill number, a second language and the website. The UPI ID and phone number are no longer shown with the QR.
- Added: none
- Updated: US-BILL-022, US-BILL-026
- Removed: none
- Questions: Q-016 extended

## 2026-12-26 (UPDATE, reset a forgotten password)

- Reason: "Forgot password?" on the login page opened the page to change a password, which needs the old one. It now opens a page that sends a code or a link by email. The server part for the code is not published yet, so users get the link.
- Added: US-AUTH-008, US-AUTH-009
- Updated: none
- Removed: none
- Questions: Q-084, Q-085 added

## 2026-12-26 (UPDATE, saving an offer while a payment QR arrives)

- Reason: saving an offer at the moment a payment QR arrived could close the payment screen on the display. This is fixed. No story impact.
- Added: none
- Updated: none
- Removed: none
- Questions: Q-083 resolved

## 2026-12-26 (UPDATE, a payment QR closes the Offers page on the display)

- Reason: a payment QR stayed hidden while the Offers page or the form for an offer was open on the display. These pages now close when a QR arrives.
- Added: none
- Updated: US-BILL-022, US-BILL-027, US-BILL-028, US-BILL-029
- Removed: none
- Questions: Q-081 resolved, Q-083 added

## 2026-12-26 (UPDATE, the QR display fits all screens and plays videos)

- Reason: on some devices the QR agent app did not show the whole QR. It now fits all screen sizes and has the same turning border as the cashier app. The owner can also add advertisement videos. The offers of the agent app had no stories yet.
- Added: US-BILL-026, US-BILL-027, US-BILL-028, US-BILL-029, US-BILL-030
- Updated: none
- Removed: none
- Questions: Q-080, Q-081, Q-082 added

## 2026-12-26 (UPDATE, a QR display paired with a browser asks for internet)

- Reason: a display paired with C-BILLINGS in a web browser gave advice about Wi-Fi, although it can use only the internet. It now asks to check the internet and to open C-BILLINGS in the browser.
- Added: none
- Updated: US-BILL-023, US-BILL-025
- Removed: none
- Questions: Q-079 resolved

## 2026-12-26 (UPDATE, the waiting QR display says what to switch on)

- Reason: a QR agent app that could not connect did not say why. It now gives advice about Wi-Fi and Bluetooth. A refused internet route is tried again after 15 seconds instead of 1 minute.
- Added: none
- Updated: US-BILL-023, US-BILL-025
- Removed: none
- Questions: Q-079 added

## 2026-12-26 (UPDATE, payment QR display works after every start and over the internet)

- Reason: "View QR" did not show the QR on the agent app, because the link was started only when Bill Settings was opened. It now starts with the app and at sign-in. A new internet route also works from a web browser. The server rule for it is not published yet. The folder of the agent app is now `../CB-Agent`; the paths were corrected.
- Added: US-BILL-025
- Updated: US-BILL-021, US-BILL-022, US-BILL-023, US-BILL-024
- Removed: none
- Questions: Q-050 resolved; Q-049 partly resolved; Q-048 extended; Q-078 added

## 2026-12-26 (UPDATE, WhatsApp reminders use the changed mobile number)

- Reason: for older customer records a reminder could go to an old mobile number. The number last saved in the app is now used first.
- Added: none
- Updated: US-CUST-003, US-CUST-004
- Removed: none
- Questions: Q-076 resolved; Q-077 added

## 2026-12-26 (UPDATE, WhatsApp reminders for pending amounts)

- Reason: shops want to collect pending amounts by WhatsApp without pressing Send in each chat. One C-Billing number sends for all shops, by hand or on a schedule. The code is complete, but nothing is sent until the server part is published and switched on. Also, the start page no longer causes an error when it opens before the services of the app are ready.
- Added: US-CUST-003, US-CUST-004, US-CUST-005, US-CUST-006, US-CUST-007, US-CUST-008
- Updated: US-AUTH-005
- Removed: none
- Questions: Q-074, Q-075, Q-076 added

## 2026-12-25 (UPDATE, change of shop waits for the running sync)

- Reason: when an employee was moved to another shop, a running sync could mix the data of the two shops. The open app now keeps the old shop until that sync has ended, and only then changes to the new one.
- Added: none
- Updated: US-AUTH-006, US-AUTH-007
- Removed: none
- Questions: Q-072 resolved; Q-073 stays open

## 2026-12-25 (UPDATE, deletes always reach the server)

- Reason: a deleted ledger entry, or a new record deleted during its first sending, could stay on the server and come back. A deleted record is now kept hidden until the sync has handled it. When the account belongs to another shop, the sync is stopped before the old data is removed, and the new shop is downloaded.
- Added: none
- Updated: US-SYNC-001, US-SYNC-005, US-AUTH-006
- Removed: none
- Questions: Q-070, Q-071 resolved; Q-072 partly resolved; Q-073 added

## 2026-12-25 (UPDATE, saved and edited records sync at once)

- Reason: a saved record could wait up to 5 minutes when older ones kept failing, and an edit made while a record was being sent stayed on the device only. Both are fixed. Ledger entries follow a new customer or supplier directly. A deleted product or order is removed from the device only after the server deleted it. The start page runs again when a late answer names another shop.
- Added: US-SYNC-004, US-SYNC-005
- Updated: US-SYNC-001, US-SYNC-002, US-AUTH-006
- Removed: none
- Questions: Q-068, Q-069 resolved; Q-070, Q-071, Q-072 added

## 2026-12-25 (UPDATE, sync no longer repeats itself)

- Reason: one saved record kept its kind of record syncing for minutes, which the shop had to pay for. A sync now follows only a waiting record, a signal from another device or a request by the app. Unsent records are retried with growing waits, a customer is sent again only when the balance changed, and downloading salary slips gives no signal. Also, a late "deactivated" answer at app start always logs out.
- Added: US-SYNC-001, US-SYNC-002, US-SYNC-003, US-CUST-002
- Updated: US-AUTH-006
- Removed: none
- Questions: Q-066 resolved; Q-068, Q-069 added

## 2026-12-24 (UPDATE, faster app start for a signed-in user)

- Reason: the start page took too long, because the server checks ran one after another and some ran twice. They now run together with one wait of 2 seconds, after which the app opens from answers confirmed before. Late refusals still act. An employee keeps the last confirmed modules without a connection.
- Added: US-AUTH-005, US-AUTH-006, US-AUTH-007, US-SUB-002
- Updated: US-AUTH-002
- Removed: none
- Questions: Q-005 partly resolved; Q-065, Q-066, Q-067 added

## 2026-12-24 (UPDATE, reminder for an order taken late for the same day)

- Reason: an order taken after the reminder time for later the same day got no reminder. It is now reminded 1 hour before.
- Added: none
- Updated: US-CORE-004
- Removed: none
- Questions: Q-061 partly resolved

## 2026-12-24 (UPDATE, order reminders and low stock alerts on the phone)

- Reason: the shop asked to be notified one day before and on the day of an order, and when the stock of a product is low. New on Android and iOS. Orders, stock, bills and the ledger are only read.
- Added: US-CORE-004, US-CORE-005, US-CORE-006, US-CORE-007, US-CORE-008, US-CORE-009
- Updated: none (only a reference to US-CORE-004 in `event-order.md`)
- Removed: none
- Questions: Q-061, Q-062, Q-063, Q-064 added

## 2026-12-24 (UPDATE, order charges and schedule on every order)

- Reason: the user asked for order charges, a switch to add schedule items and a placeholder instead of 0 in amount fields. Every order can now have order charges and a schedule, and both count in its total and due. Reopening a quotation no longer rounds its service charges and discount to whole rupees.
- Added: US-EVNT-014
- Updated: US-EVNT-001, US-EVNT-002, US-EVNT-003, US-EVNT-007, US-EVNT-009, US-EVNT-012, US-QUOT-002, US-QUOT-003, US-PRNT-002
- Removed: none
- Questions: Q-060 added

## 2026-12-24 (UPDATE, add products to an order as in billing)

- Reason: the user asked for the same way of adding products on the order page as in billing. A barcode can now be typed or scanned into the code field, a product that is not on the server yet no longer gets a second line, and a failed save keeps the form open with an error.
- Added: US-EVNT-010, US-EVNT-011, US-EVNT-012, US-EVNT-013
- Updated: US-EVNT-001, US-EVNT-002
- Removed: none
- Questions: Q-051 resolved; Q-058, Q-059 added

## 2026-12-24 (UPDATE, event and order are one order flow)

- Reason: the user asked for orders only, without the word "event". New orders have no type choice, the list has no type filter, and older event bookings are shown as orders with their amounts unchanged. New quotations have no type choice either. Changing an order that was already sent to the server is now really saved. Orders had no stories yet, so the changed parts were written now.
- Added: US-EVNT-001, US-EVNT-002, US-EVNT-003, US-EVNT-004, US-EVNT-005, US-EVNT-006, US-EVNT-007, US-EVNT-008, US-EVNT-009, US-QUOT-002, US-QUOT-003, US-CUST-001, US-DASH-001, US-REPT-001
- Updated: US-PRNT-001, US-PRNT-002, US-PRNT-003, US-PRNT-005, US-PRNT-006, US-PRNT-007, US-PRNT-008, US-PRNT-009, US-BILL-022
- Removed: none
- Questions added: Q-051, Q-052, Q-053, Q-054, Q-055, Q-056, Q-057

## 2026-12-24 (UPDATE, first bill preview faster)

- Reason: the first bill after opening Billing or Invoices showed a loading preview, because it waited for the column settings, the shop details from the server and the Marathi or Hindi shop texts. These are now prepared in the background, the preview can start with the shop details saved on the device, and the progress circle is shown only after 600 milliseconds.
- Added: none
- Updated: US-PRNT-006, US-PRNT-007
- Removed: none

## 2026-12-24 (UPDATE, payment QR display)

- Reason: with both apps on phones, the payment QR did not reach the display when Wi-Fi could not connect them. The Bluetooth link now works after every start, and a lost link is noticed and repaired. Remote QR had no stories yet, so they were written now.
- Added: US-BILL-021, US-BILL-022, US-BILL-023, US-BILL-024
- Updated: US-BILL-005
- Removed: none
- Questions added: Q-048, Q-049, Q-050

## 2026-12-24 (UPDATE, payment QR, first sale unit and partial payment)

- Reason: the open payment QR now follows the bill, asks before a payment is recorded and shows "Fully paid" instead of a QR. A sale starts on the smallest unit instead of the master unit. On a phone the received amount is directly below Partial Payment instead of in Adjustments.
- Added: US-BILL-018, US-BILL-019, US-BILL-020
- Updated: US-BILL-001, US-BILL-005, US-BILL-006, US-BILL-009, US-BILL-010, US-BILL-014, US-BILL-015, US-PROD-001, US-QUOT-001
- Removed: none
- Questions: Q-045, Q-046 added; Q-047 added and resolved; Q-016 partly resolved; Q-020, Q-021 updated
- Not written: changes to how the customer display (Remote QR) is found on the network, because that part has no stories yet and is still being changed

## 2026-12-24 (UPDATE, drug licence number and search by composition)

- Reason: a medical shop wanted its drug licence number on the bill. The field was already there but hard to find, and the number could not be read on the normal A4 bill. It is now printed only for a medical shop. Add Items also finds bought medicines by their composition.
- Added: US-SHOP-001, US-PRNT-009
- Updated: US-BILL-017, US-PRNT-002
- Removed: none
- Questions: Q-044 resolved

## 2026-12-24 (UPDATE, best sellers first in Add Items)

- Reason: the shop owner wanted the top products always on top when choosing a product for a bill. The list and the search results were in A-Z order.
- Added: US-BILL-016, US-BILL-017
- Updated: US-QUOT-001
- Removed: none
- Questions added: Q-044

## 2026-12-24 (UPDATE, payment QR on a paid bill)

- Reason: a fully paid bill was printed without the payment QR of the shop. It now has one without an amount, because the money was already received.
- Added: US-PRNT-008
- Updated: US-PRNT-002, US-PRNT-004, US-BILL-006
- Removed: none
- Questions added: Q-043

## 2026-12-24 (UPDATE, payment QR of a bill)

- Reason: the payment QR wasted space. It now has a larger QR and new buttons to share the QR and print the bill. Copying the UPI ID was already possible and is now written down. "Payment Received" is now "Mark ₹... as received".
- Added: US-BILL-014, US-BILL-015
- Updated: US-BILL-005, US-BILL-006, US-BILL-009
- Removed: none
- Questions: Q-042 added, Q-016 extended

## 2026-12-24 (UPDATE, error message in the bill preview)

- Reason: the message shown when a bill cannot be made is in the app language again, and unused code was removed.
- Added: none
- Updated: US-BILL-003, US-PRNT-007
- Removed: none
- Questions: Q-041 partly resolved

## 2026-12-24 (UPDATE, bill preview opens at once)

- Reason: after a tap on Print or Preview the app waited for the server, for a saved file and for employee token points. Now the preview opens first, and the bill is corrected if the shop details changed.
- Added: US-BILL-013
- Updated: US-BILL-003, US-PRNT-006, US-PRNT-007
- Removed: none
- Questions added: Q-040, Q-041

## 2026-12-24 (UPDATE, GST report and My GST)

- Reason: a shop with sales saw "No sales in this period", because bills saved without GST were left out. My GST and the GST report now count every bill and contain workings for the returns. More prints use the quick loading of shop details, and the drug licence label is readable in Marathi and Hindi.
- Added: US-GST-001, US-GST-002, US-GST-003, US-GST-004, US-GST-005, US-GST-006, US-GST-007, US-GST-008, US-GST-009, US-GST-010
- Updated: US-PRNT-003, US-PRNT-006
- Removed: none
- Questions: Q-032 and Q-034 resolved, Q-035 to Q-039 added

## 2026-12-24 (UPDATE, bill PDFs: speed, pages and shop details)

- Reason: bill PDFs were slow, a bill longer than one A4 page came out blank, and a slow connection gave an error or a bill without the shop's details.
- Added: US-PRNT-005, US-PRNT-006, US-PRNT-007
- Updated: US-PRNT-002, US-PRNT-003 (new title)
- Removed: none
- Questions added: Q-032, Q-033, Q-034

## 2026-12-24 (UPDATE, GST on the POS receipt of orders)

- Reason: the POS receipt of an event or sales order showed GST that is inside the prices as added on top (Q-030). The subtotal now also contains the service charges.
- Added: none
- Updated: US-PRNT-002
- Removed: none
- Questions: Q-030 resolved, Q-031 added

## 2026-12-24 (UPDATE, POS receipt, Theme drawer and Reset)

- Reason: the POS receipt has a new layout, Theme opens as a drawer with a preview, and Reset in the price window of a bill line uses the price of the unit on the line.
- Added: US-PRNT-002, US-PRNT-003, US-PRNT-004, US-CORE-002, US-CORE-003
- Updated: US-PRNT-001, US-CORE-001, US-BILL-010
- Removed: none
- Questions: Q-024 resolved, Q-018 partly resolved, Q-027 to Q-030 added

## 2026-12-24 (UPDATE, sale price for every unit)

- Reason: with Box > Pack > Ampoule, Add Purchase asked no sale price for Pack. Every middle unit can now have its own price, used in bills, quotations and barcode labels.
- Added: US-PURC-007, US-PROD-002
- Updated: US-PURC-006, US-PROD-001, US-BILL-010, US-QUOT-001
- Removed: none
- Questions added: Q-024, Q-025, Q-026

## 2026-12-24 (UPDATE, same master unit chosen again)

- Reason: Add Purchase dropped typed quantities when the same nested master unit was chosen again (Q-023). They now stay.
- Added: none
- Updated: US-PURC-004
- Removed: none
- Questions resolved: Q-023

## 2026-12-24 (UPDATE, Add Custom Unit drawer)

- Reason: the owner wants quantities to be entered while purchasing, not while adding a unit, and a drawer instead of a popup. Tapping "Add unit inside" seemed to do nothing because the new level opened out of sight. The "Box has bottles inside" switch was not useful and is gone; products already saved that way keep their bottle fields.
- Added: none
- Updated: US-PURC-003, US-PURC-004, US-PROD-001
- Removed: none (inventory item INV-PURC-009 is marked as removed)
- Questions added: Q-023

## 2026-12-24 (UPDATE, nested custom units)

First stories for PROD and QUOT, written only for behaviour that changed.

- Reason: a master unit can now hold up to three units inside each other, for example Bunch, Box, Bottle and ml, and products can be bought, sold and quoted in them. Also fixed: a pack purchase or its edit no longer clears other product details, products with stock in ml or gm change by 1 in the bill, and the MRP check uses the product's pack size.
- Added: US-PURC-003, US-PURC-004, US-PURC-005, US-PURC-006, US-PROD-001, US-BILL-010, US-BILL-011, US-BILL-012, US-QUOT-001
- Updated: none
- Removed: none
- Questions added: Q-019, Q-020, Q-021, Q-022

## 2026-12-24 (UPDATE, app font)

First story for CORE, written only for behaviour that changed.

- Reason: the owner wants to choose the font of the app, like the theme. The Theme dialog now offers eight fonts.
- Added: US-CORE-001
- Updated: none
- Removed: none
- Questions added: Q-017, Q-018

## 2026-12-24 (UPDATE, received and pending amount in View QR)

- Reason: the owner wants the QR after billing to show the amount taken with the bill, and the QR from Invoices to show what is still pending, with a switch between both for partly paid bills.
- Added: US-BILL-009
- Updated: US-BILL-006
- Removed: none
- Questions added: Q-016

## 2026-12-24 (UPDATE, late customer search answers)

- Reason: a customer search that took longer than 3 seconds could still select the customer on the bill being saved or on the next bill. Late and outdated answers are now ignored.
- Added: none
- Updated: US-BILL-008
- Removed: none
- Questions resolved: Q-015

## 2026-12-24 (UPDATE, bills with only a phone number)

- Reason: when Print was tapped before the customer search had finished, a known customer's bill could be saved as paid without a name (Q-015). Print now waits up to 3 seconds for that search.
- Added: none
- Updated: US-BILL-001, US-BILL-008
- Removed: none
- Questions updated: Q-015 (mostly solved; a search that takes longer than 3 seconds is still open)

## 2026-12-24 (UPDATE, bills without a customer name)

- Reason: the shop always collects the whole amount from customers without a name. Such a bill is now saved as paid in full without opening the "Record payment" sheet.
- Added: US-BILL-008
- Updated: US-BILL-001, US-BILL-002, US-BILL-003, US-BILL-004
- Removed: none
- Questions added: Q-014, Q-015
- Questions updated: Q-008 (now seen in fewer cases), Q-013 (wording)

## 2026-12-23 (UPDATE, billing payment)

First stories for BILL and PRNT, written only for behaviour that changed and the flow around it.

- Reason: a bill was saved and printed as unpaid before the payment was asked, so a skipped payment left the full amount pending in the customer's ledger. The payment is now chosen before the bill is saved, and recorded before it is printed.
- Reason: the QR for a partial payment asked for the pending amount. Before saving, it now asks for the amount received.
- Reason: printed bills showed Balance Due 0.00 on paid bills. The line is now printed only when something is owed.
- Reason: the Bill Report did not show paid and pending amounts. It now has both columns and their totals.
- Added: US-BILL-001, US-BILL-002, US-BILL-003, US-BILL-004, US-BILL-005, US-BILL-006, US-BILL-007, US-PRNT-001
- Updated: none
- Removed: none
- Questions added: Q-008 to Q-013

## 2026-12-23 (UPDATE)

First stories, written only for behaviour that changed.

- Reason: sign-in waited for many server calls one after another. Calls that do not depend on each other now run together, repeated calls are gone, and the button keeps its spinner until the next screen opens.
- Reason: the download arrow in the purchase filter bar was removed, because the report can be opened in other ways.
- Added: US-AUTH-001, US-AUTH-002, US-AUTH-003, US-AUTH-004, US-SUB-001, US-PURC-001
- Updated: none
- Removed: US-PURC-002 (recorded as removed; it had no story before)
- Questions added: Q-001 to Q-007
