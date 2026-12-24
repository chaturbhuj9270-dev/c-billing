# Changelog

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
