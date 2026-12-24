# User stories

What the C-Billing app does today, written from the code. The `user-story-keeper` agent maintains these files. Open questions are in [_questions.md](_questions.md), changes in [CHANGELOG.md](CHANGELOG.md), and progress per module in [_inventory.md](_inventory.md).

## Story index

| Story | Title | Status | File |
|---|---|---|---|
| US-AUTH-001 | Sign in with email and password | Implemented | [authentication.md](authentication.md) |
| US-AUTH-002 | Limit an account to two devices at sign-in | Implemented | [authentication.md](authentication.md) |
| US-AUTH-003 | Ask for a login code when two-step verification is on | Implemented | [authentication.md](authentication.md) |
| US-AUTH-004 | Load shop settings during sign-in | Implemented | [authentication.md](authentication.md) |
| US-SUB-001 | Confirm paid access during sign-in | Implemented | [subscription.md](subscription.md) |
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
| US-PRNT-001 | Print Balance Due only when money is owed | Implemented | [printing.md](printing.md) |
| US-CORE-001 | Choose the app font | Implemented | [core.md](core.md) |
| US-PURC-001 | Download the purchase report | Implemented | [purchase.md](purchase.md) |
| US-PURC-002 | Download the purchase report from the filter bar | Removed (2026-12-23) | [purchase.md](purchase.md) |
| US-PURC-003 | Create a master unit with units inside it | Implemented | [purchase.md](purchase.md) |
| US-PURC-004 | Buy a product in a nested master unit | Implemented | [purchase.md](purchase.md) |
| US-PURC-005 | Buy a product by one of its middle units | Implemented | [purchase.md](purchase.md) |
| US-PURC-006 | Keep the other product details when a pack purchase is saved | Implemented | [purchase.md](purchase.md) |
| US-PURC-007 | Set a sale price for every unit of a nested product | Implemented | [purchase.md](purchase.md) |
| US-PROD-001 | Set the units inside a master unit on a product | Implemented | [product.md](product.md) |
| US-PROD-002 | Print the price of the chosen unit on a barcode label | Implemented | [product.md](product.md) |
| US-QUOT-001 | Quote a product in any of its units | Implemented | [quotation.md](quotation.md) |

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
| INV-SUB-001 | US-SUB-001 |
| INV-SUB-002 | US-SUB-001 |
| INV-SUB-003 | US-SUB-001 |
| INV-SUB-004 | US-SUB-001 |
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
| INV-PRNT-001 | US-PRNT-001 |
| INV-PRNT-002 | US-PRNT-001 |
| INV-PRNT-003 | US-PRNT-001 |
| INV-PRNT-004 | US-PRNT-001 |
| INV-PRNT-005 | US-PRNT-001 |
| INV-CORE-001 | US-CORE-001 |
| INV-CORE-002 | US-CORE-001 |
| INV-CORE-003 | US-CORE-001 |
| INV-CORE-004 | US-CORE-001 |
| INV-CORE-005 | US-CORE-001 |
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
| INV-PROD-001 | US-PROD-001 |
| INV-PROD-002 | US-PROD-001 |
| INV-PROD-003 | US-PROD-001 |
| INV-PROD-004 | US-PROD-001 |
| INV-PROD-005 | US-PROD-001 |
| INV-PROD-006 | US-PROD-001 |
| INV-PROD-007 | US-PROD-001 |
| INV-PROD-008 | US-PROD-001 |
| INV-PROD-009 | US-PROD-002 |
| INV-QUOT-001 | US-QUOT-001 |
| INV-QUOT-002 | US-QUOT-001 |

## Not covered

Every inventory item listed so far has a story. The inventory itself is not complete for these modules:

| Module | Reason |
|---|---|
| AUTH | Partly written: only email and password sign-in is covered. Needs GENERATE. |
| SUB | Partly written: only the check during sign-in is covered. Needs GENERATE. |
| DASH | Not generated yet. |
| BILL | Partly written: only payment while printing a new bill, the payment QR, the Bill Report PDF, selling in any unit, quantity steps and the MRP check are covered. Needs GENERATE. |
| CUST | Not generated yet. |
| SUPP | Not generated yet. |
| COMP | Not generated yet. |
| PROD | Partly written: only setting nested units on a product and the unit price on a barcode label are covered. Needs GENERATE. |
| PURC | Partly written: only the purchase report download, nested units and what a pack purchase changes on the product are covered. Needs GENERATE. |
| PRET | Not generated yet. |
| STOCK | Not generated yet. |
| EVNT | Not generated yet. |
| QUOT | Partly written: only choosing the unit of a product with nested units is covered. Needs GENERATE. |
| EXPN | Not generated yet. |
| EMPL | Not generated yet. |
| GST | Not generated yet. |
| REPT | Not generated yet. |
| SHOP | Not generated yet. |
| SYNC | Not generated yet. |
| PRNT | Partly written: only the Paid and Balance Due lines are covered. Needs GENERATE. |
| CORE | Partly written: only choosing the app font is covered. Needs GENERATE. |
| ADMN | Not generated yet. |
