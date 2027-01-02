# User stories

What the C-Billing app does today, written from the code. The `user-story-keeper` agent maintains these files. Open questions are in [_questions.md](_questions.md), changes in [CHANGELOG.md](CHANGELOG.md), and progress per module in [_inventory.md](_inventory.md).

## Story index

| Story | Title | Status | File |
|---|---|---|---|
| US-AUTH-001 | Sign in with email and password | Implemented | [authentication.md](authentication.md) |
| US-AUTH-002 | Limit an account to two devices at sign-in | Implemented | [authentication.md](authentication.md) |
| US-AUTH-003 | Ask for a login code when two-step verification is on | Implemented | [authentication.md](authentication.md) |
| US-AUTH-004 | Load shop settings during sign-in | Implemented | [authentication.md](authentication.md) |
| US-AUTH-005 | Open the app quickly when I am already signed in | Implemented | [authentication.md](authentication.md) |
| US-AUTH-006 | Act on a server answer that comes after the app has opened | Implemented | [authentication.md](authentication.md) |
| US-AUTH-007 | Keep the limits of an employee without a server answer | Implemented | [authentication.md](authentication.md) |
| US-AUTH-008 | Reset a forgotten password with a code from my email | Implemented | [authentication.md](authentication.md) |
| US-AUTH-009 | Reset a forgotten password with a link from my email | Implemented | [authentication.md](authentication.md) |
| US-AUTH-010 | Sign in with my contact number | Implemented | [authentication.md](authentication.md) |
| US-AUTH-011 | Create an account in two steps | Implemented | [authentication.md](authentication.md) |
| US-AUTH-012 | Turn off two-step verification | Partial | [authentication.md](authentication.md) |
| US-AUTH-013 | Turn on two-step verification | Partial | [authentication.md](authentication.md) |
| US-SUB-001 | Confirm paid access during sign-in | Implemented | [subscription.md](subscription.md) |
| US-SUB-002 | Confirm paid access when the app starts | Implemented | [subscription.md](subscription.md) |
| US-BILL-001 | Record the payment before a bill is printed | Implemented | [billing.md](billing.md) |
| US-BILL-002 | Leave a bill unpaid for a known customer | Implemented | [billing.md](billing.md) |
| US-BILL-003 | Keep the bill, customer ledger and print in step | Implemented | [billing.md](billing.md) |
| US-BILL-004 | Ask again when the payment of a saved bill was not recorded | Implemented | [billing.md](billing.md) |
| US-BILL-005 | Show a payment QR before the bill is saved | Implemented | [billing.md](billing.md) |
| US-BILL-006 | Collect the balance of a saved bill by QR | Implemented | [billing.md](billing.md) |
| US-BILL-007 | See paid and pending amounts in the Bill Report | Implemented | [billing.md](billing.md) |
| US-BILL-008 | Save a bill without a customer name as paid in full | Implemented | [billing.md](billing.md) |
| US-BILL-009 | Show a QR for the amount received on a saved bill | Implemented | [billing.md](billing.md) |
| US-BILL-010 | Sell a product in any of its units | Implemented | [billing.md](billing.md) |
| US-BILL-011 | Change the quantity of a bill line in sensible steps | Implemented | [billing.md](billing.md) |
| US-BILL-012 | Keep the selling price within the MRP | Implemented | [billing.md](billing.md) |
| US-BILL-013 | Add employee token points after a sale | Implemented | [billing.md](billing.md) |
| US-BILL-014 | Send the payment QR to the customer | Implemented | [billing.md](billing.md) |
| US-BILL-015 | Print the bill from the payment QR | Implemented | [billing.md](billing.md) |
| US-BILL-016 | See the best sellers first in Add Items | Implemented | [billing.md](billing.md) |
| US-BILL-017 | Search a product in Add Items | Implemented | [billing.md](billing.md) |
| US-BILL-018 | Enter a partial payment on the billing page | Implemented | [billing.md](billing.md) |
| US-BILL-019 | See that a bill is fully paid instead of a QR | Implemented | [billing.md](billing.md) |
| US-BILL-020 | Follow the payment of a bill on the open QR | Implemented | [billing.md](billing.md) |
| US-BILL-021 | Pair a second phone as payment QR display | Implemented | [billing.md](billing.md) |
| US-BILL-022 | Show the payment QR on the paired display | Implemented | [billing.md](billing.md) |
| US-BILL-023 | Keep the paired display connected | Implemented | [billing.md](billing.md) |
| US-BILL-024 | Disconnect the payment QR display | Implemented | [billing.md](billing.md) |
| US-BILL-025 | Send the payment QR to the display over the internet | Implemented | [billing.md](billing.md) |
| US-BILL-026 | See the payment QR on a display of any screen size | Implemented | [billing.md](billing.md) |
| US-BILL-027 | Add a photo offer to the display | Implemented | [billing.md](billing.md) |
| US-BILL-028 | Add an advertisement video to the display | Implemented | [billing.md](billing.md) |
| US-BILL-029 | Show the offers on the waiting display | Implemented | [billing.md](billing.md) |
| US-BILL-030 | Delete an offer from the display | Implemented | [billing.md](billing.md) |
| US-BILL-031 | Show a discount on an offer | Implemented | [billing.md](billing.md) |
| US-BILL-032 | Change a saved offer | Implemented | [billing.md](billing.md) |
| US-BILL-033 | Change the language of the paired display | Implemented | [billing.md](billing.md) |
| US-BILL-034 | Settle returned goods with what the customer paid | Implemented | [billing.md](billing.md) |
| US-BILL-035 | Take a deleted bill out of the ledger of its customer | Implemented | [billing.md](billing.md) |
| US-BILL-036 | Replace products of a bill with new ones | Implemented | [billing.md](billing.md) |
| US-BILL-037 | Finish a replacement when the new bill was not saved | Implemented | [billing.md](billing.md) |
| US-BILL-038 | Choose the returned quantity in the unit that was sold | Implemented | [billing.md](billing.md) |
| US-BILL-039 | Make a bill on one wide page on web and desktop | Implemented | [billing.md](billing.md) |
| US-BILL-040 | Add a product by barcode, code or name in one box on web and desktop | Implemented | [billing.md](billing.md) |
| US-BILL-041 | Edit the lines of a bill in the table on web and desktop | Implemented | [billing.md](billing.md) |
| US-BILL-042 | See the change to return for cash on web and desktop | Implemented | [billing.md](billing.md) |
| US-BILL-043 | See the figures of the invoices in a bar on web and desktop | Implemented | [billing.md](billing.md) |
| US-BILL-044 | Sell a product in its second unit | Implemented | [billing.md](billing.md) |
| US-BILL-045 | Print a returned bill without its returns | Implemented | [billing.md](billing.md) |
| US-BILL-046 | See new and changed bills in the list without a tap | Implemented | [billing.md](billing.md) |
| US-BILL-047 | Choose from the customers saved on this device | Implemented | [billing.md](billing.md) |
| US-BILL-048 | See my invoices in a table on a computer | Implemented | [billing.md](billing.md) |
| US-BILL-049 | Open a bill by the barcode printed on it | Implemented | [billing.md](billing.md) |
| US-BILL-050 | Open an old bill while making a new one | Implemented | [billing.md](billing.md) |
| US-BILL-051 | See the details of a bill on web and desktop | Implemented | [billing.md](billing.md) |
| US-BILL-052 | Use the bill details with the keyboard | Implemented | [billing.md](billing.md) |
| US-BILL-053 | Correct the payment type of a bill | Implemented | [billing.md](billing.md) |
| US-BILL-054 | Filter the invoices by payment type | Implemented | [billing.md](billing.md) |
| US-BILL-055 | See the payment type in the list of invoices | Implemented | [billing.md](billing.md) |
| US-PRNT-001 | Print Balance Due only when money is owed | Implemented | [printing.md](printing.md) |
| US-PRNT-002 | Print a bill as a POS receipt | Implemented | [printing.md](printing.md) |
| US-PRNT-003 | Print a bill in Marathi or Hindi | Implemented | [printing.md](printing.md) |
| US-PRNT-004 | Print a return bill on a Bluetooth printer | Implemented | [printing.md](printing.md) |
| US-PRNT-005 | Print a long bill on several pages | Implemented | [printing.md](printing.md) |
| US-PRNT-006 | Print the shop details also on a slow connection | Implemented | [printing.md](printing.md) |
| US-PRNT-007 | Open the bill PDF without a long wait | Implemented | [printing.md](printing.md) |
| US-PRNT-008 | Print a payment QR on the bill | Implemented | [printing.md](printing.md) |
| US-PRNT-009 | Print the drug licence number on bills | Implemented | [printing.md](printing.md) |
| US-PRNT-010 | Print by Bluetooth again after leaving Billing or Invoices | Implemented | [printing.md](printing.md) |
| US-PRNT-011 | See that the document is being printed | Implemented | [printing.md](printing.md) |
| US-PRNT-012 | Print a barcode at the end of a bill | Implemented | [printing.md](printing.md) |
| US-PRNT-013 | Print a bill on a full page | Implemented | [printing.md](printing.md) |
| US-PRNT-014 | See the GST of a full-page bill for each rate | Implemented | [printing.md](printing.md) |
| US-PRNT-015 | Check a bill in the whole window before printing on web and desktop | Implemented | [printing.md](printing.md) |
| US-CORE-001 | Choose the app font | Implemented | [core.md](core.md) |
| US-CORE-002 | Choose light or dark mode | Implemented | [core.md](core.md) |
| US-CORE-003 | Choose the accent colour | Implemented | [core.md](core.md) |
| US-CORE-004 | Get reminded of an order on the phone | Implemented | [core.md](core.md) |
| US-CORE-005 | Get an alert when stock is low | Implemented | [core.md](core.md) |
| US-CORE-006 | Choose which notifications this phone gets | Implemented | [core.md](core.md) |
| US-CORE-007 | Allow notifications on the phone | Implemented | [core.md](core.md) |
| US-CORE-008 | Open the right page from a notification | Implemented | [core.md](core.md) |
| US-CORE-009 | Stop the notifications of a shop after signing out | Implemented | [core.md](core.md) |
| US-CORE-010 | Get capital letters while I type | Implemented | [core.md](core.md) |
| US-CORE-011 | Start with an empty description field | Implemented | [core.md](core.md) |
| US-CORE-012 | Use side drawers on web and desktop | Implemented | [core.md](core.md) |
| US-CORE-013 | Choose a date range in a popup calendar | Implemented | [core.md](core.md) |
| US-CORE-014 | See where a page, drawer or popup comes from | Implemented | [core.md](core.md) |
| US-CORE-015 | Find a section up to date when I open it again | Implemented | [core.md](core.md) |
| US-CORE-016 | Remove old copies of lists from the app settings | Implemented | [core.md](core.md) |
| US-CORE-017 | See a list as a table on a computer | Implemented | [core.md](core.md) |
| US-CORE-018 | Sort a table | Implemented | [core.md](core.md) |
| US-CORE-019 | Add up ticked rows of a table | Implemented | [core.md](core.md) |
| US-CORE-020 | Choose how a table looks | Implemented | [core.md](core.md) |
| US-PURC-001 | Download the purchase report | Implemented | [purchase.md](purchase.md) |
| US-PURC-002 | Download the purchase report from the filter bar | Removed (2026-12-23) | [purchase.md](purchase.md) |
| US-PURC-003 | Create a master unit with units inside it | Implemented | [purchase.md](purchase.md) |
| US-PURC-004 | Buy a product in a nested master unit | Implemented | [purchase.md](purchase.md) |
| US-PURC-005 | Buy a product by one of its middle units | Implemented | [purchase.md](purchase.md) |
| US-PURC-006 | Keep the other product details when a pack purchase is saved | Implemented | [purchase.md](purchase.md) |
| US-PURC-007 | Set a sale price for every unit of a nested product | Implemented | [purchase.md](purchase.md) |
| US-PURC-008 | Buy in one unit and sell in another | Implemented | [purchase.md](purchase.md) |
| US-PURC-009 | Set a second unit a product is sold in | Implemented | [purchase.md](purchase.md) |
| US-PURC-010 | Keep the exact price when a purchase is edited | Implemented | [purchase.md](purchase.md) |
| US-PURC-011 | Set the drug schedule of a new medicine in Add Purchase | Implemented | [purchase.md](purchase.md) |
| US-PURC-012 | Change the drug schedule of a medicine while buying it | Implemented | [purchase.md](purchase.md) |
| US-PURC-013 | Add a supplier while buying | Implemented | [purchase.md](purchase.md) |
| US-PURC-014 | Use a new custom field in the open purchase form | Implemented | [purchase.md](purchase.md) |
| US-PURC-015 | See my purchases in a table on a computer | Implemented | [purchase.md](purchase.md) |
| US-PURC-016 | Sort the purchase table | Implemented | [purchase.md](purchase.md) |
| US-PURC-017 | Search the purchase table | Implemented | [purchase.md](purchase.md) |
| US-PURC-018 | Filter the purchases | Implemented | [purchase.md](purchase.md) |
| US-PURC-019 | Add up chosen purchases | Implemented | [purchase.md](purchase.md) |
| US-PURC-020 | Choose how the purchase table looks | Implemented | [purchase.md](purchase.md) |
| US-PURC-021 | Open a purchase from the table | Implemented | [purchase.md](purchase.md) |
| US-PROD-001 | Set the units inside a master unit on a product | Implemented | [product.md](product.md) |
| US-PROD-002 | Print the price of the chosen unit on a barcode label | Implemented | [product.md](product.md) |
| US-PROD-003 | Manage my own fields for products | Implemented | [product.md](product.md) |
| US-PROD-004 | See my products in a table on a computer | Implemented | [product.md](product.md) |
| US-QUOT-001 | Quote a product in any of its units | Implemented | [quotation.md](quotation.md) |
| US-QUOT-002 | Quote products with extra service charges | Implemented | [quotation.md](quotation.md) |
| US-QUOT-003 | Change an older quotation with scheduled services | Implemented | [quotation.md](quotation.md) |
| US-QUOT-004 | Clear a text of a saved quotation | Implemented | [quotation.md](quotation.md) |
| US-QUOT-005 | See my quotations in a table on a computer | Implemented | [quotation.md](quotation.md) |
| US-PRET-001 | Start a purchase return | Implemented | [purchase-return.md](purchase-return.md) |
| US-PRET-002 | See the return history in a table on a computer | Implemented | [purchase-return.md](purchase-return.md) |
| US-STOCK-001 | See how much stock is low or finished in the stock report | Implemented | [availability.md](availability.md) |
| US-STOCK-002 | See my stock in a table on a computer | Implemented | [availability.md](availability.md) |
| US-STOCK-003 | See the batches of a product in the stock table | Implemented | [availability.md](availability.md) |
| US-EVNT-001 | Create an order | Implemented | [event-order.md](event-order.md) |
| US-EVNT-002 | Change a saved order | Implemented | [event-order.md](event-order.md) |
| US-EVNT-003 | Keep the amounts of an older event booking | Implemented | [event-order.md](event-order.md) |
| US-EVNT-004 | Find an order in the list | Implemented | [event-order.md](event-order.md) |
| US-EVNT-005 | Make a report of the listed orders | Implemented | [event-order.md](event-order.md) |
| US-EVNT-006 | Cancel an order | Implemented | [event-order.md](event-order.md) |
| US-EVNT-007 | Use own fields on orders | Implemented | [event-order.md](event-order.md) |
| US-EVNT-008 | Choose the bill type for orders | Implemented | [event-order.md](event-order.md) |
| US-EVNT-009 | See every booking named as an order | Implemented | [event-order.md](event-order.md) |
| US-EVNT-010 | Add a product to an order by code or barcode | Implemented | [event-order.md](event-order.md) |
| US-EVNT-011 | Add several products from the Add Items drawer | Implemented | [event-order.md](event-order.md) |
| US-EVNT-012 | Choose unit, quantity, price and discount of an ordered product | Implemented | [event-order.md](event-order.md) |
| US-EVNT-013 | Change the products on an order | Implemented | [event-order.md](event-order.md) |
| US-EVNT-014 | Add a schedule to an order | Implemented | [event-order.md](event-order.md) |
| US-EVNT-015 | See my orders in a table on a computer | Implemented | [event-order.md](event-order.md) |
| US-CUST-001 | See orders and returned advances of a customer | Implemented | [customer.md](customer.md) |
| US-CUST-002 | Keep the balance of a customer equal to the ledger | Implemented | [customer.md](customer.md) |
| US-CUST-003 | Send WhatsApp reminders to chosen customers | Implemented | [customer.md](customer.md) |
| US-CUST-004 | Record that a customer agreed to WhatsApp reminders | Implemented | [customer.md](customer.md) |
| US-CUST-005 | Send WhatsApp reminders on a schedule | Implemented | [customer.md](customer.md) |
| US-CUST-006 | See what happened to the WhatsApp reminders | Implemented | [customer.md](customer.md) |
| US-CUST-007 | Stop WhatsApp reminders after a STOP reply | Implemented | [customer.md](customer.md) |
| US-CUST-008 | Control WhatsApp reminders for all shops | Implemented | [customer.md](customer.md) |
| US-CUST-009 | Keep ledger entries with their bill after a new sign-in | Implemented | [customer.md](customer.md) |
| US-CUST-010 | See what was received from a customer without return credit | Implemented | [customer.md](customer.md) |
| US-CUST-011 | Open the pending report of a customer without waiting | Implemented | [customer.md](customer.md) |
| US-CUST-012 | Look for missing entries when a customer's ledger is empty | Implemented | [customer.md](customer.md) |
| US-CUST-013 | See my customers in a table on a computer | Implemented | [customer.md](customer.md) |
| US-CUST-014 | Filter the customer table | Implemented | [customer.md](customer.md) |
| US-CUST-015 | Give bills the payment type of a customer payment | Implemented | [customer.md](customer.md) |
| US-CUST-016 | See how a payment was made in the customer details | Implemented | [customer.md](customer.md) |
| US-SUPP-001 | Add every purchase to the supplier ledger once | Implemented | [supplier.md](supplier.md) |
| US-SUPP-002 | See the supplier ledger in the order of entry | Implemented | [supplier.md](supplier.md) |
| US-SUPP-003 | Save a supplier as an agency with a supplier person | Implemented | [supplier.md](supplier.md) |
| US-SUPP-004 | Find a supplier by agency or person | Implemented | [supplier.md](supplier.md) |
| US-SUPP-005 | See my suppliers in a table on a computer | Implemented | [supplier.md](supplier.md) |
| US-COMP-001 | See my companies in a table on a computer | Implemented | [company.md](company.md) |
| US-EXPN-001 | See my expenses in a table on a computer | Implemented | [expense.md](expense.md) |
| US-DASH-001 | See the upcoming orders | Implemented | [dashboard.md](dashboard.md) |
| US-DASH-002 | See sales and profit after returned goods | Implemented | [dashboard.md](dashboard.md) |
| US-DASH-003 | See the money collected without return credit | Implemented | [dashboard.md](dashboard.md) |
| US-DASH-004 | Move through the app with the menu bar on web and desktop | Implemented | [dashboard.md](dashboard.md) |
| US-DASH-005 | Use the tools of a section from the page heading on web and desktop | Implemented | [dashboard.md](dashboard.md) |
| US-DASH-006 | See who is signed in at the top of the side menu | Implemented | [dashboard.md](dashboard.md) |
| US-DASH-007 | See up-to-date figures on the dashboard | Implemented | [dashboard.md](dashboard.md) |
| US-REPT-001 | See the orders of a period in a report | Implemented | [reports.md](reports.md) |
| US-REPT-002 | Read every report in the same page layout | Implemented | [reports.md](reports.md) |
| US-REPT-003 | See what all customers owe together in the Customers report | Implemented | [reports.md](reports.md) |
| US-REPT-004 | Read a report in the whole window on web and desktop | Implemented | [reports.md](reports.md) |
| US-REPT-005 | See the batch number in the Business Reports with goods | Implemented | [reports.md](reports.md) |
| US-GST-001 | See the GST to pay for a period | Implemented | [gst.md](gst.md) |
| US-GST-002 | Find the sale bills saved without GST | Implemented | [gst.md](gst.md) |
| US-GST-003 | See all sales and purchases of a period | Implemented | [gst.md](gst.md) |
| US-GST-004 | See the filing dates | Implemented | [gst.md](gst.md) |
| US-GST-005 | Send the GST report to the CA | Implemented | [gst.md](gst.md) |
| US-GST-006 | Give the CA ready workings for the returns | Implemented | [gst.md](gst.md) |
| US-GST-007 | Warn in the report about points to check before filing | Implemented | [gst.md](gst.md) |
| US-GST-008 | Give up the credit on goods returned to a supplier | Implemented | [gst.md](gst.md) |
| US-GST-009 | Estimate the tax of a composition dealer | Implemented | [gst.md](gst.md) |
| US-GST-010 | See the profit of the period | Implemented | [gst.md](gst.md) |
| US-GST-011 | See My GST on one wide page on web and desktop | Implemented | [gst.md](gst.md) |
| US-GST-012 | Read the tax details as tables on web and desktop | Implemented | [gst.md](gst.md) |
| US-GST-013 | Open the right page for each point to fix | Implemented | [gst.md](gst.md) |
| US-SHOP-001 | Add the drug licence number of a medical shop | Implemented | [shop.md](shop.md) |
| US-SYNC-001 | Send a saved change to the server | Implemented | [sync.md](sync.md) |
| US-SYNC-002 | Try again when a change could not be sent | Implemented | [sync.md](sync.md) |
| US-SYNC-003 | Get changes made on another device | Implemented | [sync.md](sync.md) |
| US-SYNC-004 | Keep an edit made while the record is being sent | Implemented | [sync.md](sync.md) |
| US-SYNC-005 | Send a delete to the server | Implemented | [sync.md](sync.md) |
| US-SYNC-006 | Make a bill while the data is still being downloaded | Implemented | [sync.md](sync.md) |
| US-SYNC-007 | Stop saving the old shop's records when the shop changes | Implemented | [sync.md](sync.md) |
| US-SYNC-008 | Keep a new customer payment apart from an older one | Implemented | [sync.md](sync.md) |
| US-SYNC-009 | Skip a download when nothing changed | Implemented | [sync.md](sync.md) |
| US-SYNC-010 | Tell other devices about a change even after the app was closed | Implemented | [sync.md](sync.md) |
| US-SYNC-011 | Find records that are missing on this device | Implemented | [sync.md](sync.md) |
| US-SYNC-012 | Avoid repeated downloads at sign-in | Implemented | [sync.md](sync.md) |
| US-SYNC-013 | Bring a corrected payment type to other devices | Implemented | [sync.md](sync.md) |
| US-TOUR-001 | Be asked once whether I want the app tour | Implemented | [app-tour.md](app-tour.md) |
| US-TOUR-002 | Follow a tour on the real page | Implemented | [app-tour.md](app-tour.md) |
| US-TOUR-003 | Start the tour of the open page | Implemented | [app-tour.md](app-tour.md) |
| US-TOUR-004 | Choose a tour from the list | Implemented | [app-tour.md](app-tour.md) |
| US-TOUR-005 | Get a hint on the first visit of a module | Implemented | [app-tour.md](app-tour.md) |
| US-TOUR-006 | Go on with the next tour | Removed (2026-12-30) | [app-tour.md](app-tour.md) |
| US-TOUR-007 | Have an open popup, drawer or page explained | Implemented | [app-tour.md](app-tour.md) |
| US-TOUR-008 | See inside drawers during a module tour | Implemented | [app-tour.md](app-tour.md) |

## Coverage

| Inventory ID | Story |
|---|---|
| INV-AUTH-001 | US-AUTH-001 |
| INV-AUTH-002 | US-AUTH-001 |
| INV-AUTH-003 | US-AUTH-001 |
| INV-AUTH-004 | US-AUTH-001 |
| INV-AUTH-005 | US-AUTH-001 |
| INV-AUTH-006 | US-AUTH-001 |
| INV-AUTH-007 | US-AUTH-001 |
| INV-AUTH-008 | US-AUTH-001 |
| INV-AUTH-009 | US-AUTH-001 |
| INV-AUTH-010 | US-AUTH-002 |
| INV-AUTH-011 | US-AUTH-002 |
| INV-AUTH-012 | US-AUTH-002 |
| INV-AUTH-013 | US-AUTH-002 |
| INV-AUTH-014 | US-AUTH-002 |
| INV-AUTH-015 | US-AUTH-003 |
| INV-AUTH-016 | US-AUTH-003 |
| INV-AUTH-017 | US-AUTH-004 |
| INV-AUTH-018 | US-AUTH-004 |
| INV-AUTH-019 | US-AUTH-004 |
| INV-AUTH-020 | US-AUTH-004 |
| INV-AUTH-021 | US-AUTH-005 |
| INV-AUTH-022 | US-AUTH-005 |
| INV-AUTH-023 | US-AUTH-005 |
| INV-AUTH-024 | US-AUTH-006 |
| INV-AUTH-025 | US-AUTH-007 |
| INV-AUTH-026 | US-AUTH-007 |
| INV-AUTH-027 | US-AUTH-008 |
| INV-AUTH-028 | US-AUTH-008 |
| INV-AUTH-029 | US-AUTH-008 |
| INV-AUTH-030 | US-AUTH-008 |
| INV-AUTH-031 | US-AUTH-008 |
| INV-AUTH-032 | US-AUTH-008 |
| INV-AUTH-033 | US-AUTH-008 |
| INV-AUTH-034 | US-AUTH-008 |
| INV-AUTH-035 | US-AUTH-008 |
| INV-AUTH-036 | US-AUTH-008 |
| INV-AUTH-037 | US-AUTH-008 |
| INV-AUTH-038 | US-AUTH-009 |
| INV-AUTH-039 | US-AUTH-009 |
| INV-AUTH-040 | US-AUTH-010 |
| INV-AUTH-041 | US-AUTH-010 |
| INV-AUTH-042 | US-AUTH-010 |
| INV-AUTH-043 | US-AUTH-010 |
| INV-AUTH-044 | US-AUTH-011 |
| INV-AUTH-045 | US-AUTH-011 |
| INV-AUTH-046 | US-AUTH-011 |
| INV-AUTH-047 | US-AUTH-011 |
| INV-AUTH-048 | US-AUTH-011 |
| INV-AUTH-049 | US-AUTH-008 |
| INV-AUTH-050 | US-AUTH-009 |
| INV-AUTH-051 | US-AUTH-002 |
| INV-AUTH-052 | US-AUTH-004 |
| INV-AUTH-053 | US-AUTH-001 |
| INV-AUTH-054 | US-AUTH-001 |
| INV-AUTH-055 | US-AUTH-009 |
| INV-AUTH-056 | US-AUTH-012 |
| INV-AUTH-057 | US-AUTH-012 |
| INV-AUTH-058 | US-AUTH-012 |
| INV-AUTH-059 | US-AUTH-013 |
| INV-AUTH-060 | US-AUTH-013 |
| INV-SUB-001 | US-SUB-001 |
| INV-SUB-002 | US-SUB-001 |
| INV-SUB-003 | US-SUB-001 |
| INV-SUB-004 | US-SUB-001 |
| INV-SUB-005 | US-SUB-002 |
| INV-SUB-006 | US-SUB-002 |
| INV-SUB-007 | US-SUB-001 |
| INV-BILL-001 | US-BILL-001 |
| INV-BILL-002 | US-BILL-001 |
| INV-BILL-003 | US-BILL-001 |
| INV-BILL-004 | US-BILL-001 |
| INV-BILL-005 | US-BILL-001 |
| INV-BILL-006 | US-BILL-001 |
| INV-BILL-007 | US-BILL-001 |
| INV-BILL-008 | US-BILL-001 |
| INV-BILL-009 | US-BILL-001 |
| INV-BILL-010 | US-BILL-002 |
| INV-BILL-011 | US-BILL-002 |
| INV-BILL-012 | US-BILL-002 |
| INV-BILL-013 | US-BILL-003 |
| INV-BILL-014 | US-BILL-003 |
| INV-BILL-015 | US-BILL-003 |
| INV-BILL-016 | US-BILL-003 |
| INV-BILL-017 | US-BILL-003 |
| INV-BILL-018 | US-BILL-003 |
| INV-BILL-019 | US-BILL-003 |
| INV-BILL-020 | US-BILL-004 |
| INV-BILL-021 | US-BILL-005 |
| INV-BILL-022 | US-BILL-005 |
| INV-BILL-023 | US-BILL-005 |
| INV-BILL-024 | US-BILL-005 |
| INV-BILL-025 | US-BILL-005 |
| INV-BILL-026 | US-BILL-006 |
| INV-BILL-027 | US-BILL-006 |
| INV-BILL-028 | US-BILL-007 |
| INV-BILL-029 | US-BILL-007 |
| INV-BILL-030 | US-BILL-007 |
| INV-BILL-031 | US-BILL-007 |
| INV-BILL-032 | US-BILL-007 |
| INV-BILL-033 | US-BILL-008 |
| INV-BILL-034 | US-BILL-008 |
| INV-BILL-035 | US-BILL-008 |
| INV-BILL-036 | US-BILL-009 |
| INV-BILL-037 | US-BILL-009 |
| INV-BILL-038 | US-BILL-009 |
| INV-BILL-039 | US-BILL-010 |
| INV-BILL-040 | US-BILL-010 |
| INV-BILL-041 | US-BILL-010 |
| INV-BILL-042 | US-BILL-010 |
| INV-BILL-043 | US-BILL-010 |
| INV-BILL-044 | US-BILL-011 |
| INV-BILL-045 | US-BILL-012 |
| INV-BILL-046 | US-BILL-012 |
| INV-BILL-047 | US-BILL-010 |
| INV-BILL-048 | US-BILL-013 |
| INV-BILL-049 | US-BILL-013 |
| INV-BILL-050 | US-BILL-014 |
| INV-BILL-051 | US-BILL-014 |
| INV-BILL-052 | US-BILL-015 |
| INV-BILL-053 | US-BILL-016 |
| INV-BILL-054 | US-BILL-016 |
| INV-BILL-055 | US-BILL-016 |
| INV-BILL-056 | US-BILL-016 |
| INV-BILL-057 | US-BILL-017 |
| INV-BILL-058 | US-BILL-017 |
| INV-BILL-059 | US-BILL-005 |
| INV-BILL-060 | US-BILL-006 |
| INV-BILL-061 | US-BILL-018 |
| INV-BILL-062 | US-BILL-018 |
| INV-BILL-063 | US-BILL-018 |
| INV-BILL-064 | US-BILL-018 |
| INV-BILL-065 | US-BILL-019 |
| INV-BILL-066 | US-BILL-020 |
| INV-BILL-067 | US-BILL-020 |
| INV-BILL-068 | US-BILL-021 |
| INV-BILL-069 | US-BILL-021 |
| INV-BILL-070 | US-BILL-021 |
| INV-BILL-071 | US-BILL-021 |
| INV-BILL-072 | US-BILL-021 |
| INV-BILL-073 | US-BILL-022 |
| INV-BILL-074 | US-BILL-023 |
| INV-BILL-075 | US-BILL-023 |
| INV-BILL-076 | US-BILL-023 |
| INV-BILL-077 | US-BILL-023 |
| INV-BILL-078 | US-BILL-024 |
| INV-BILL-079 | US-BILL-025 |
| INV-BILL-080 | US-BILL-025 |
| INV-BILL-081 | US-BILL-025 |
| INV-BILL-082 | US-BILL-023 |
| INV-BILL-083 | US-BILL-026 |
| INV-BILL-084 | US-BILL-026 |
| INV-BILL-085 | US-BILL-027 |
| INV-BILL-086 | US-BILL-027 |
| INV-BILL-087 | US-BILL-027 |
| INV-BILL-088 | US-BILL-027 |
| INV-BILL-089 | US-BILL-027 |
| INV-BILL-090 | US-BILL-028 |
| INV-BILL-091 | US-BILL-028 |
| INV-BILL-092 | US-BILL-028 |
| INV-BILL-093 | US-BILL-029 |
| INV-BILL-094 | US-BILL-029 |
| INV-BILL-095 | US-BILL-030 |
| INV-BILL-096 | US-BILL-022 |
| INV-BILL-097 | US-BILL-024 |
| INV-BILL-098 | US-BILL-024 |
| INV-BILL-099 | US-BILL-023 |
| INV-BILL-100 | US-BILL-021 |
| INV-BILL-101 | US-BILL-021 |
| INV-BILL-102 | US-BILL-031 |
| INV-BILL-103 | US-BILL-031 |
| INV-BILL-104 | US-BILL-031 |
| INV-BILL-105 | US-BILL-032 |
| INV-BILL-106 | US-BILL-030 |
| INV-BILL-107 | US-BILL-031 |
| INV-BILL-108 | US-BILL-033 |
| INV-BILL-109 | US-BILL-034 |
| INV-BILL-110 | US-BILL-034 |
| INV-BILL-111 | US-BILL-034 |
| INV-BILL-112 | US-BILL-035 |
| INV-BILL-113 | US-BILL-034 |
| INV-BILL-114 | US-BILL-036 |
| INV-BILL-115 | US-BILL-036 |
| INV-BILL-116 | US-BILL-036 |
| INV-BILL-117 | US-BILL-036 |
| INV-BILL-118 | US-BILL-036 |
| INV-BILL-119 | US-BILL-036 |
| INV-BILL-120 | US-BILL-037 |
| INV-BILL-121 | US-BILL-038 |
| INV-BILL-122 | US-BILL-038 |
| INV-BILL-123 | US-BILL-038 |
| INV-BILL-124 | US-BILL-039 |
| INV-BILL-125 | US-BILL-039 |
| INV-BILL-126 | US-BILL-039 |
| INV-BILL-127 | US-BILL-040 |
| INV-BILL-128 | US-BILL-040 |
| INV-BILL-129 | US-BILL-040 |
| INV-BILL-130 | US-BILL-041 |
| INV-BILL-131 | US-BILL-041 |
| INV-BILL-132 | US-BILL-041 |
| INV-BILL-133 | US-BILL-041 |
| INV-BILL-134 | US-BILL-042 |
| INV-BILL-135 | US-BILL-043 |
| INV-BILL-136 | US-BILL-044 |
| INV-BILL-137 | US-BILL-044 |
| INV-BILL-138 | US-BILL-044 |
| INV-BILL-139 | US-BILL-044 |
| INV-BILL-140 | US-BILL-045 |
| INV-BILL-141 | US-BILL-046 |
| INV-BILL-142 | US-BILL-046 |
| INV-BILL-143 | US-BILL-046 |
| INV-BILL-144 | US-BILL-047 |
| INV-BILL-145 | US-BILL-007 |
| INV-BILL-146 | US-BILL-048 |
| INV-BILL-147 | US-BILL-048 |
| INV-BILL-148 | US-BILL-048 |
| INV-BILL-149 | US-BILL-048 |
| INV-BILL-150 | US-BILL-048 |
| INV-BILL-151 | US-BILL-049 |
| INV-BILL-152 | US-BILL-049 |
| INV-BILL-153 | US-BILL-049 |
| INV-BILL-154 | US-BILL-049 |
| INV-BILL-155 | US-BILL-049 |
| INV-BILL-156 | US-BILL-050 |
| INV-BILL-157 | US-BILL-051 |
| INV-BILL-158 | US-BILL-051 |
| INV-BILL-159 | US-BILL-051 |
| INV-BILL-160 | US-BILL-051 |
| INV-BILL-161 | US-BILL-052 |
| INV-BILL-162 | US-BILL-053 |
| INV-BILL-163 | US-BILL-053 |
| INV-BILL-164 | US-BILL-053 |
| INV-BILL-165 | US-BILL-053 |
| INV-BILL-166 | US-BILL-054 |
| INV-BILL-167 | US-BILL-054 |
| INV-BILL-168 | US-BILL-055 |
| INV-BILL-169 | US-BILL-055 |
| INV-PRNT-001 | US-PRNT-001 |
| INV-PRNT-002 | US-PRNT-001 |
| INV-PRNT-003 | US-PRNT-001 |
| INV-PRNT-004 | US-PRNT-001 |
| INV-PRNT-005 | US-PRNT-001 |
| INV-PRNT-006 | US-PRNT-002 |
| INV-PRNT-007 | US-PRNT-002 |
| INV-PRNT-008 | US-PRNT-002 |
| INV-PRNT-009 | US-PRNT-002 |
| INV-PRNT-010 | US-PRNT-002 |
| INV-PRNT-011 | US-PRNT-003 |
| INV-PRNT-012 | US-PRNT-003 |
| INV-PRNT-013 | US-PRNT-004 |
| INV-PRNT-014 | US-PRNT-004 |
| INV-PRNT-015 | US-PRNT-002 |
| INV-PRNT-016 | US-PRNT-005 |
| INV-PRNT-017 | US-PRNT-005 |
| INV-PRNT-018 | US-PRNT-006 |
| INV-PRNT-019 | US-PRNT-006 |
| INV-PRNT-020 | US-PRNT-007 |
| INV-PRNT-021 | US-PRNT-007 |
| INV-PRNT-022 | US-PRNT-007 |
| INV-PRNT-023 | US-PRNT-006 |
| INV-PRNT-024 | US-PRNT-006 |
| INV-PRNT-025 | US-PRNT-007 |
| INV-PRNT-026 | US-PRNT-007 |
| INV-PRNT-027 | US-PRNT-007 |
| INV-PRNT-028 | US-PRNT-008 |
| INV-PRNT-029 | US-PRNT-009 |
| INV-PRNT-030 | US-PRNT-009 |
| INV-PRNT-031 | US-PRNT-007 |
| INV-PRNT-032 | US-PRNT-006 |
| INV-PRNT-033 | US-PRNT-006 |
| INV-PRNT-034 | US-PRNT-010 |
| INV-PRNT-035 | US-PRNT-011 |
| INV-PRNT-036 | US-PRNT-011 |
| INV-PRNT-037 | US-PRNT-012 |
| INV-PRNT-038 | US-PRNT-012 |
| INV-PRNT-039 | US-PRNT-013 |
| INV-PRNT-040 | US-PRNT-013 |
| INV-PRNT-041 | US-PRNT-013 |
| INV-PRNT-042 | US-PRNT-014 |
| INV-PRNT-043 | US-PRNT-014 |
| INV-PRNT-044 | US-PRNT-015 |
| INV-PRNT-045 | US-PRNT-015 |
| INV-PRNT-046 | US-PRNT-015 |
| INV-CORE-001 | US-CORE-001 |
| INV-CORE-002 | US-CORE-001 |
| INV-CORE-003 | US-CORE-001 |
| INV-CORE-004 | US-CORE-001 |
| INV-CORE-005 | US-CORE-001 |
| INV-CORE-006 | US-CORE-001 |
| INV-CORE-007 | US-CORE-001 |
| INV-CORE-008 | US-CORE-002 |
| INV-CORE-009 | US-CORE-003 |
| INV-CORE-010 | US-CORE-003 |
| INV-CORE-011 | US-CORE-004 |
| INV-CORE-012 | US-CORE-004 |
| INV-CORE-013 | US-CORE-004 |
| INV-CORE-014 | US-CORE-005 |
| INV-CORE-015 | US-CORE-005 |
| INV-CORE-016 | US-CORE-005 |
| INV-CORE-017 | US-CORE-006 |
| INV-CORE-018 | US-CORE-006 |
| INV-CORE-019 | US-CORE-006 |
| INV-CORE-020 | US-CORE-006 |
| INV-CORE-021 | US-CORE-006 |
| INV-CORE-022 | US-CORE-007 |
| INV-CORE-023 | US-CORE-007 |
| INV-CORE-024 | US-CORE-008 |
| INV-CORE-025 | US-CORE-009 |
| INV-CORE-026 | US-CORE-010 |
| INV-CORE-027 | US-CORE-010 |
| INV-CORE-028 | US-CORE-010 |
| INV-CORE-029 | US-CORE-011 |
| INV-CORE-030 | US-CORE-010 |
| INV-CORE-031 | US-CORE-012 |
| INV-CORE-032 | US-CORE-012 |
| INV-CORE-033 | US-CORE-013 |
| INV-CORE-034 | US-CORE-013 |
| INV-CORE-035 | US-CORE-013 |
| INV-CORE-036 | US-CORE-013 |
| INV-CORE-037 | US-CORE-013 |
| INV-CORE-038 | US-CORE-014 |
| INV-CORE-039 | US-CORE-014 |
| INV-CORE-040 | US-CORE-014 |
| INV-CORE-041 | US-CORE-015 |
| INV-CORE-042 | US-CORE-016 |
| INV-CORE-043 | US-CORE-017 |
| INV-CORE-044 | US-CORE-017 |
| INV-CORE-045 | US-CORE-017 |
| INV-CORE-046 | US-CORE-017 |
| INV-CORE-047 | US-CORE-017 |
| INV-CORE-048 | US-CORE-018 |
| INV-CORE-049 | US-CORE-019 |
| INV-CORE-050 | US-CORE-020 |
| INV-CORE-051 | US-CORE-020 |
| INV-CORE-052 | US-CORE-017 |
| INV-PURC-001 | US-PURC-001 |
| INV-PURC-002 | US-PURC-001 |
| INV-PURC-003 | US-PURC-001 |
| INV-PURC-004 | US-PURC-001 |
| INV-PURC-005 | US-PURC-001 |
| INV-PURC-006 | US-PURC-002 |
| INV-PURC-007 | US-PURC-003 |
| INV-PURC-008 | US-PURC-003 |
| INV-PURC-009 | US-PURC-003 |
| INV-PURC-010 | US-PURC-003 |
| INV-PURC-011 | US-PURC-003 |
| INV-PURC-012 | US-PURC-003 |
| INV-PURC-013 | US-PURC-003 |
| INV-PURC-014 | US-PURC-004 |
| INV-PURC-015 | US-PURC-004 |
| INV-PURC-016 | US-PURC-004 |
| INV-PURC-017 | US-PURC-004 |
| INV-PURC-018 | US-PURC-005 |
| INV-PURC-019 | US-PURC-006 |
| INV-PURC-020 | US-PURC-006 |
| INV-PURC-021 | US-PURC-003 |
| INV-PURC-022 | US-PURC-004 |
| INV-PURC-023 | US-PURC-004 |
| INV-PURC-024 | US-PURC-007 |
| INV-PURC-025 | US-PURC-007 |
| INV-PURC-026 | US-PURC-007 |
| INV-PURC-027 | US-PURC-008 |
| INV-PURC-028 | US-PURC-008 |
| INV-PURC-029 | US-PURC-008 |
| INV-PURC-030 | US-PURC-008 |
| INV-PURC-031 | US-PURC-008 |
| INV-PURC-032 | US-PURC-008 |
| INV-PURC-033 | US-PURC-009 |
| INV-PURC-034 | US-PURC-009 |
| INV-PURC-035 | US-PURC-010 |
| INV-PURC-036 | US-PURC-011 |
| INV-PURC-037 | US-PURC-012 |
| INV-PURC-038 | US-PURC-012 |
| INV-PURC-039 | US-PURC-012 |
| INV-PURC-040 | US-PURC-013 |
| INV-PURC-041 | US-PURC-013 |
| INV-PURC-042 | US-PURC-014 |
| INV-PURC-043 | US-PURC-001 |
| INV-PURC-044 | US-PURC-015 |
| INV-PURC-045 | US-PURC-015 |
| INV-PURC-046 | US-PURC-015 |
| INV-PURC-047 | US-PURC-015 |
| INV-PURC-048 | US-PURC-015 |
| INV-PURC-049 | US-PURC-015 |
| INV-PURC-050 | US-PURC-016 |
| INV-PURC-051 | US-PURC-017 |
| INV-PURC-052 | US-PURC-017 |
| INV-PURC-053 | US-PURC-018 |
| INV-PURC-054 | US-PURC-018 |
| INV-PURC-055 | US-PURC-019 |
| INV-PURC-056 | US-PURC-019 |
| INV-PURC-057 | US-PURC-020 |
| INV-PURC-058 | US-PURC-020 |
| INV-PURC-059 | US-PURC-021 |
| INV-PURC-060 | US-PURC-015 |
| INV-PROD-001 | US-PROD-001 |
| INV-PROD-002 | US-PROD-001 |
| INV-PROD-003 | US-PROD-001 |
| INV-PROD-004 | US-PROD-001 |
| INV-PROD-005 | US-PROD-001 |
| INV-PROD-006 | US-PROD-001 |
| INV-PROD-007 | US-PROD-001 |
| INV-PROD-008 | US-PROD-001 |
| INV-PROD-009 | US-PROD-002 |
| INV-PROD-010 | US-PROD-003 |
| INV-PROD-011 | US-PROD-003 |
| INV-PROD-012 | US-PROD-003 |
| INV-PROD-013 | US-PROD-003 |
| INV-PROD-014 | US-PROD-003 |
| INV-PROD-015 | US-PROD-004 |
| INV-PROD-016 | US-PROD-004 |
| INV-PROD-017 | US-PROD-004 |
| INV-PROD-018 | US-PROD-004 |
| INV-QUOT-001 | US-QUOT-001 |
| INV-QUOT-002 | US-QUOT-001 |
| INV-QUOT-003 | US-QUOT-002 |
| INV-QUOT-004 | US-QUOT-002 |
| INV-QUOT-005 | US-QUOT-003 |
| INV-QUOT-006 | US-QUOT-003 |
| INV-QUOT-007 | US-QUOT-004 |
| INV-QUOT-008 | US-QUOT-005 |
| INV-QUOT-009 | US-QUOT-005 |
| INV-QUOT-010 | US-QUOT-005 |
| INV-PRET-001 | US-PRET-001 |
| INV-PRET-002 | US-PRET-001 |
| INV-PRET-003 | US-PRET-001 |
| INV-PRET-004 | US-PRET-002 |
| INV-PRET-005 | US-PRET-002 |
| INV-PRET-006 | US-PRET-002 |
| INV-STOCK-001 | US-STOCK-001 |
| INV-STOCK-002 | US-STOCK-001 |
| INV-STOCK-003 | US-STOCK-001 |
| INV-STOCK-004 | US-STOCK-001 |
| INV-STOCK-005 | US-STOCK-002 |
| INV-STOCK-006 | US-STOCK-002 |
| INV-STOCK-007 | US-STOCK-002 |
| INV-STOCK-008 | US-STOCK-002 |
| INV-STOCK-009 | US-STOCK-003 |
| INV-STOCK-010 | US-STOCK-003 |
| INV-STOCK-011 | US-STOCK-002 |
| INV-EVNT-001 | US-EVNT-001 |
| INV-EVNT-002 | US-EVNT-001 |
| INV-EVNT-003 | US-EVNT-001 |
| INV-EVNT-004 | US-EVNT-001 |
| INV-EVNT-005 | US-EVNT-002 |
| INV-EVNT-006 | US-EVNT-002 |
| INV-EVNT-007 | US-EVNT-003 |
| INV-EVNT-008 | US-EVNT-014 |
| INV-EVNT-009 | US-EVNT-001 |
| INV-EVNT-010 | US-EVNT-004 |
| INV-EVNT-011 | US-EVNT-004 |
| INV-EVNT-012 | US-EVNT-004 |
| INV-EVNT-013 | US-EVNT-004 |
| INV-EVNT-014 | US-EVNT-004 |
| INV-EVNT-015 | US-EVNT-005 |
| INV-EVNT-016 | US-EVNT-006 |
| INV-EVNT-017 | US-EVNT-006 |
| INV-EVNT-018 | US-EVNT-007 |
| INV-EVNT-019 | US-EVNT-007 |
| INV-EVNT-020 | US-EVNT-007 |
| INV-EVNT-021 | US-EVNT-008 |
| INV-EVNT-022 | US-EVNT-009 |
| INV-EVNT-023 | US-EVNT-010 |
| INV-EVNT-024 | US-EVNT-010 |
| INV-EVNT-025 | US-EVNT-011 |
| INV-EVNT-026 | US-EVNT-011 |
| INV-EVNT-027 | US-EVNT-012 |
| INV-EVNT-028 | US-EVNT-012 |
| INV-EVNT-029 | US-EVNT-013 |
| INV-EVNT-030 | US-EVNT-013 |
| INV-EVNT-031 | US-EVNT-013 |
| INV-EVNT-032 | US-EVNT-014 |
| INV-EVNT-033 | US-EVNT-001 |
| INV-EVNT-034 | US-EVNT-001 |
| INV-EVNT-035 | US-EVNT-002 |
| INV-EVNT-036 | US-EVNT-002 |
| INV-EVNT-037 | US-EVNT-001 |
| INV-EVNT-038 | US-EVNT-015 |
| INV-EVNT-039 | US-EVNT-015 |
| INV-EVNT-040 | US-EVNT-015 |
| INV-EVNT-041 | US-EVNT-015 |
| INV-CUST-001 | US-CUST-001 |
| INV-CUST-002 | US-CUST-001 |
| INV-CUST-003 | US-CUST-002 |
| INV-CUST-004 | US-CUST-003 |
| INV-CUST-005 | US-CUST-003 |
| INV-CUST-006 | US-CUST-003 |
| INV-CUST-007 | US-CUST-003 |
| INV-CUST-008 | US-CUST-003 |
| INV-CUST-009 | US-CUST-003 |
| INV-CUST-010 | US-CUST-003 |
| INV-CUST-011 | US-CUST-003 |
| INV-CUST-012 | US-CUST-003 |
| INV-CUST-013 | US-CUST-003 |
| INV-CUST-014 | US-CUST-004 |
| INV-CUST-015 | US-CUST-004 |
| INV-CUST-016 | US-CUST-004 |
| INV-CUST-017 | US-CUST-004 |
| INV-CUST-018 | US-CUST-005 |
| INV-CUST-019 | US-CUST-005 |
| INV-CUST-020 | US-CUST-005 |
| INV-CUST-021 | US-CUST-006 |
| INV-CUST-022 | US-CUST-006 |
| INV-CUST-023 | US-CUST-006 |
| INV-CUST-024 | US-CUST-006 |
| INV-CUST-025 | US-CUST-007 |
| INV-CUST-026 | US-CUST-008 |
| INV-CUST-027 | US-CUST-008 |
| INV-CUST-028 | US-CUST-008 |
| INV-CUST-029 | US-CUST-009 |
| INV-CUST-030 | US-CUST-002 |
| INV-CUST-031 | US-CUST-010 |
| INV-CUST-032 | US-CUST-011 |
| INV-CUST-033 | US-CUST-011 |
| INV-CUST-034 | US-CUST-012 |
| INV-CUST-035 | US-CUST-013 |
| INV-CUST-036 | US-CUST-013 |
| INV-CUST-037 | US-CUST-013 |
| INV-CUST-038 | US-CUST-013 |
| INV-CUST-039 | US-CUST-014 |
| INV-CUST-040 | US-CUST-014 |
| INV-CUST-041 | US-CUST-015 |
| INV-CUST-042 | US-CUST-016 |
| INV-SUPP-001 | US-SUPP-001 |
| INV-SUPP-002 | US-SUPP-001 |
| INV-SUPP-003 | US-SUPP-002 |
| INV-SUPP-004 | US-SUPP-003 |
| INV-SUPP-005 | US-SUPP-003 |
| INV-SUPP-006 | US-SUPP-003 |
| INV-SUPP-007 | US-SUPP-003 |
| INV-SUPP-008 | US-SUPP-004 |
| INV-SUPP-009 | US-SUPP-004 |
| INV-SUPP-010 | US-SUPP-005 |
| INV-SUPP-011 | US-SUPP-005 |
| INV-SUPP-012 | US-SUPP-005 |
| INV-SUPP-013 | US-SUPP-005 |
| INV-COMP-001 | US-COMP-001 |
| INV-COMP-002 | US-COMP-001 |
| INV-COMP-003 | US-COMP-001 |
| INV-EXPN-001 | US-EXPN-001 |
| INV-EXPN-002 | US-EXPN-001 |
| INV-EXPN-003 | US-EXPN-001 |
| INV-EXPN-004 | US-EXPN-001 |
| INV-EXPN-005 | US-EXPN-001 |
| INV-EXPN-006 | US-EXPN-001 |
| INV-EXPN-007 | US-EXPN-001 |
| INV-DASH-001 | US-DASH-001 |
| INV-DASH-002 | US-DASH-001 |
| INV-DASH-003 | US-DASH-002 |
| INV-DASH-004 | US-DASH-002 |
| INV-DASH-005 | US-DASH-003 |
| INV-DASH-006 | US-DASH-004 |
| INV-DASH-007 | US-DASH-004 |
| INV-DASH-008 | US-DASH-004 |
| INV-DASH-009 | US-DASH-005 |
| INV-DASH-010 | US-DASH-005 |
| INV-DASH-011 | US-DASH-006 |
| INV-DASH-012 | US-DASH-007 |
| INV-DASH-013 | US-DASH-007 |
| INV-DASH-014 | US-DASH-007 |
| INV-DASH-015 | US-DASH-007 |
| INV-DASH-016 | US-DASH-006 |
| INV-REPT-001 | US-REPT-001 |
| INV-REPT-002 | US-REPT-002 |
| INV-REPT-003 | US-REPT-002 |
| INV-REPT-004 | US-REPT-002 |
| INV-REPT-005 | US-REPT-002 |
| INV-REPT-006 | US-REPT-003 |
| INV-REPT-007 | US-REPT-004 |
| INV-REPT-008 | US-REPT-004 |
| INV-REPT-009 | US-REPT-004 |
| INV-REPT-010 | US-REPT-004 |
| INV-REPT-011 | US-REPT-002 |
| INV-REPT-012 | US-REPT-005 |
| INV-REPT-013 | US-REPT-005 |
| INV-GST-001 | US-GST-001 |
| INV-GST-002 | US-GST-001 |
| INV-GST-003 | US-GST-001 |
| INV-GST-004 | US-GST-001 |
| INV-GST-005 | US-GST-001 |
| INV-GST-006 | US-GST-001 |
| INV-GST-007 | US-GST-001 |
| INV-GST-008 | US-GST-002 |
| INV-GST-009 | US-GST-002 |
| INV-GST-010 | US-GST-002 |
| INV-GST-011 | US-GST-002 |
| INV-GST-012 | US-GST-003 |
| INV-GST-013 | US-GST-003 |
| INV-GST-014 | US-GST-003 |
| INV-GST-015 | US-GST-003 |
| INV-GST-016 | US-GST-004 |
| INV-GST-017 | US-GST-004 |
| INV-GST-018 | US-GST-005 |
| INV-GST-019 | US-GST-005 |
| INV-GST-020 | US-GST-005 |
| INV-GST-021 | US-GST-005 |
| INV-GST-022 | US-GST-005 |
| INV-GST-023 | US-GST-005 |
| INV-GST-024 | US-GST-005 |
| INV-GST-025 | US-GST-006 |
| INV-GST-026 | US-GST-006 |
| INV-GST-027 | US-GST-006 |
| INV-GST-028 | US-GST-006 |
| INV-GST-029 | US-GST-006 |
| INV-GST-030 | US-GST-006 |
| INV-GST-031 | US-GST-007 |
| INV-GST-032 | US-GST-008 |
| INV-GST-033 | US-GST-009 |
| INV-GST-034 | US-GST-009 |
| INV-GST-035 | US-GST-010 |
| INV-GST-036 | US-GST-010 |
| INV-GST-037 | US-GST-011 |
| INV-GST-038 | US-GST-011 |
| INV-GST-039 | US-GST-011 |
| INV-GST-040 | US-GST-011 |
| INV-GST-041 | US-GST-012 |
| INV-GST-042 | US-GST-012 |
| INV-GST-043 | US-GST-013 |
| INV-SHOP-001 | US-SHOP-001 |
| INV-SHOP-002 | US-SHOP-001 |
| INV-SHOP-003 | US-SHOP-001 |
| INV-SYNC-001 | US-SYNC-001 |
| INV-SYNC-002 | US-SYNC-001 |
| INV-SYNC-003 | US-SYNC-002 |
| INV-SYNC-004 | US-SYNC-002 |
| INV-SYNC-005 | US-SYNC-003 |
| INV-SYNC-006 | US-SYNC-003 |
| INV-SYNC-007 | US-SYNC-003 |
| INV-SYNC-008 | US-SYNC-001 |
| INV-SYNC-009 | US-SYNC-004 |
| INV-SYNC-010 | US-SYNC-005 |
| INV-SYNC-011 | US-SYNC-005 |
| INV-SYNC-012 | US-SYNC-006 |
| INV-SYNC-013 | US-SYNC-006 |
| INV-SYNC-014 | US-SYNC-006 |
| INV-SYNC-015 | US-SYNC-006 |
| INV-SYNC-016 | US-SYNC-006 |
| INV-SYNC-017 | US-SYNC-007 |
| INV-SYNC-018 | US-SYNC-008 |
| INV-SYNC-019 | US-SYNC-003 |
| INV-SYNC-020 | US-SYNC-003 |
| INV-SYNC-021 | US-SYNC-009 |
| INV-SYNC-022 | US-SYNC-009 |
| INV-SYNC-023 | US-SYNC-009 |
| INV-SYNC-024 | US-SYNC-009 |
| INV-SYNC-025 | US-SYNC-009 |
| INV-SYNC-026 | US-SYNC-009 |
| INV-SYNC-027 | US-SYNC-010 |
| INV-SYNC-028 | US-SYNC-011 |
| INV-SYNC-029 | US-SYNC-012 |
| INV-SYNC-030 | US-SYNC-012 |
| INV-SYNC-031 | US-SYNC-013 |
| INV-SYNC-032 | US-SYNC-013 |
| INV-TOUR-001 | US-TOUR-001 |
| INV-TOUR-002 | US-TOUR-001 |
| INV-TOUR-003 | US-TOUR-001 |
| INV-TOUR-004 | US-TOUR-002 |
| INV-TOUR-005 | US-TOUR-002 |
| INV-TOUR-006 | US-TOUR-002 |
| INV-TOUR-007 | US-TOUR-002 |
| INV-TOUR-008 | US-TOUR-002 |
| INV-TOUR-009 | US-TOUR-002 |
| INV-TOUR-010 | US-TOUR-003 |
| INV-TOUR-011 | US-TOUR-004 |
| INV-TOUR-012 | US-TOUR-004 |
| INV-TOUR-013 | US-TOUR-004 |
| INV-TOUR-014 | US-TOUR-004 |
| INV-TOUR-015 | US-TOUR-005 |
| INV-TOUR-016 | US-TOUR-005 |
| INV-TOUR-017 | US-TOUR-006 |
| INV-TOUR-018 | US-TOUR-007 |
| INV-TOUR-019 | US-TOUR-007 |
| INV-TOUR-020 | US-TOUR-007 |
| INV-TOUR-021 | US-TOUR-007 |
| INV-TOUR-022 | US-TOUR-008 |
| INV-TOUR-023 | US-TOUR-008 |
| INV-TOUR-024 | US-TOUR-008 |
| INV-TOUR-025 | US-TOUR-008 |
| INV-TOUR-026 | US-TOUR-003 |
| INV-TOUR-027 | US-TOUR-008 |
| INV-TOUR-028 | US-TOUR-002 |
| INV-TOUR-029 | US-TOUR-002 |
| INV-TOUR-030 | US-TOUR-002 |

## Not covered

Every inventory item listed so far has a story. The inventory itself is not complete for these modules:

| Module | Reason |
|---|---|
| AUTH | Partly written: only sign-in with email or contact number, sign-up, the server checks at app start, resetting a forgotten password, and turning two-step verification on and off are covered. Needs GENERATE. |
| SUB | Partly written: only the check during sign-in and at app start is covered. Needs GENERATE. |
| DASH | Partly written: only the Upcoming orders row, how returned goods change sales, returns and profit, which payments count as collected, the menu bar and page heading on web and desktop, the name at the top of the side menu, and when the figures are calculated again are covered. Needs GENERATE. |
| BILL | Partly written: only payment while printing a new bill, the payment QR, the Bill Report PDF, selling in any unit, quantity steps, the MRP check, adding employee token points, the order and search of products in Add Items, typing a partial payment on the billing page, the payment QR display (Remote QR), how returned and deleted bills change the ledger, choosing the quantity to return, replacing products of a bill, the wide billing page and invoice figures on web and desktop, selling in a second unit, printing without returns, when the bill list changes by itself, where the customer list comes from, the invoice table on web and desktop, opening a bill by its barcode, the bill details on web and desktop, and the payment type of a bill with its filter are covered. Needs GENERATE. |
| CUST | Partly written: only how orders and returned advances are named, recalculating the balance after a download or on opening, which payments count as received, opening the pending report, looking for missing ledger entries, the WhatsApp reminders, the customer table with its filters on web and desktop, and the payment type of a customer payment are covered. Needs GENERATE. |
| SUPP | Partly written: only adding a purchase to the ledger, the order of the ledger, the agency name and supplier person, searching the list, and the supplier table on web and desktop are covered. Needs GENERATE. |
| COMP | Partly written: only the company table on web and desktop is covered. Needs GENERATE. |
| PROD | Partly written: only setting nested units on a product, the unit price on a barcode label, managing custom fields, and the product table on web and desktop are covered. Needs GENERATE. |
| PURC | Partly written: only the purchase report download, nested units, what a pack purchase changes on the product, buying in one unit and selling in another, the exact price of an edited purchase, the drug schedule in Add Purchase, adding a supplier while buying, a new custom field in the open form, the purchase table on web and desktop, and the filters are covered. Needs GENERATE. |
| PRET | Partly written: only starting a return, and the return history as a table on web and desktop are covered. Needs GENERATE. |
| STOCK | Partly written: only the figures, layout and batch column of the stock report, and the stock table on web and desktop are covered. Needs GENERATE. |
| EVNT | Partly written: the GST choice for a whole order, creating a product from the order page, the payment QR sheet, sharing and printing, deleting an order and sync are missing. Needs GENERATE. |
| QUOT | Partly written: only choosing the unit of a product with nested units, the kind of content of a quotation, and the quotation table on web and desktop are covered. Needs GENERATE. |
| EXPN | Partly written: only the expense table with its filters on web and desktop is covered. Needs GENERATE. |
| EMPL | Not generated yet. |
| GST | Partly written: only the My GST home page, its wide page on web and desktop, bills without GST, the sale and purchase lists, the GST report and its workings, filing dates, composition dealers and profit are covered. Needs GENERATE. |
| REPT | Partly written: only the content of the Orders report, the common page layout of the report PDFs, the total of the Customers report, the report preview on web and desktop, and the batch number are covered. Needs GENERATE. |
| SHOP | Partly written: only the drug licence number is covered. Needs GENERATE. |
| SYNC | Partly written: only when changes are sent and downloaded while the app is open, when a download is skipped, finding missing records, avoiding repeated downloads at sign-in, working during a download, and a corrected payment type, are covered. Needs GENERATE. |
| PRNT | Partly written: only connecting a Bluetooth printer again after Billing or Invoices, the movement of the paper and the printer sign, the Paid and Balance Due lines, the content of the POS receipt, the payment QR, drug licence number and barcode on bills, the pages, language, shop details and speed of bill PDFs, the content of the normal A4 bill with its GST, and the preview on web and desktop are covered. Needs GENERATE. |
| CORE | Partly written: only the Theme drawer, the phone notifications, capital letters while typing, the side drawers on web and desktop, the popup calendar for a date range, the movement of pages, drawers and popups, sections that wait while hidden, removing old copies of lists, and the table of the lists on web and desktop are covered. Needs GENERATE. |
| ADMN | Not generated yet. |
| TOUR | All parts of the tour are covered. The Hindi and Marathi texts, the full list of explanations for single fields and buttons, and whether each step says exactly what its page does, are not checked. |
