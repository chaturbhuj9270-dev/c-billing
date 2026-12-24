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
| US-PRNT-001 | Print Balance Due only when money is owed | Implemented | [printing.md](printing.md) |
| US-PURC-001 | Download the purchase report | Implemented | [purchase.md](purchase.md) |
| US-PURC-002 | Download the purchase report from the filter bar | Removed (2026-12-23) | [purchase.md](purchase.md) |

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
| INV-PRNT-001 | US-PRNT-001 |
| INV-PRNT-002 | US-PRNT-001 |
| INV-PRNT-003 | US-PRNT-001 |
| INV-PRNT-004 | US-PRNT-001 |
| INV-PRNT-005 | US-PRNT-001 |
| INV-PURC-001 | US-PURC-001 |
| INV-PURC-002 | US-PURC-001 |
| INV-PURC-003 | US-PURC-001 |
| INV-PURC-004 | US-PURC-001 |
| INV-PURC-005 | US-PURC-001 |
| INV-PURC-006 | US-PURC-002 |

## Not covered

Every inventory item listed so far has a story. The inventory itself is not complete for these modules:

| Module | Reason |
|---|---|
| AUTH | Partly written: only email and password sign-in is covered. Needs GENERATE. |
| SUB | Partly written: only the check during sign-in is covered. Needs GENERATE. |
| DASH | Not generated yet. |
| BILL | Partly written: only payment while printing a new bill, the payment QR and the Bill Report PDF are covered. Needs GENERATE. |
| CUST | Not generated yet. |
| SUPP | Not generated yet. |
| COMP | Not generated yet. |
| PROD | Not generated yet. |
| PURC | Partly written: only the purchase report download is covered. Needs GENERATE. |
| PRET | Not generated yet. |
| STOCK | Not generated yet. |
| EVNT | Not generated yet. |
| QUOT | Not generated yet. |
| EXPN | Not generated yet. |
| EMPL | Not generated yet. |
| GST | Not generated yet. |
| REPT | Not generated yet. |
| SHOP | Not generated yet. |
| SYNC | Not generated yet. |
| PRNT | Partly written: only the Paid and Balance Due lines are covered. Needs GENERATE. |
| CORE | Not generated yet. |
| ADMN | Not generated yet. |
