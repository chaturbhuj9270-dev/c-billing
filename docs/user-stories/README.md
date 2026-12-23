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
| BILL | Not generated yet. |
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
| PRNT | Not generated yet. |
| CORE | Not generated yet. |
| ADMN | Not generated yet. |
