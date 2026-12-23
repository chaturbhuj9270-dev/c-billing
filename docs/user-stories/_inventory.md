# Inventory

## Progress

| Module | Story file | Status | What is left | Date |
|---|---|---|---|---|
| AUTH | `authentication.md` | Partial | Everything except email and password sign-in | 2026-12-23 |
| SUB | `subscription.md` | Partial | Everything except the check during sign-in | 2026-12-23 |
| DASH | `dashboard.md` | Not started | Everything |  |
| BILL | `billing.md` | Not started | Everything |  |
| CUST | `customer.md` | Not started | Everything |  |
| SUPP | `supplier.md` | Not started | Everything |  |
| COMP | `company.md` | Not started | Everything |  |
| PROD | `product.md` | Not started | Everything |  |
| PURC | `purchase.md` | Partial | Everything except the purchase report download | 2026-12-23 |
| PRET | `purchase-return.md` | Not started | Everything |  |
| STOCK | `availability.md` | Not started | Everything |  |
| EVNT | `event-order.md` | Not started | Everything |  |
| QUOT | `quotation.md` | Not started | Everything |  |
| EXPN | `expense.md` | Not started | Everything |  |
| EMPL | `employee.md` | Not started | Everything |  |
| GST | `gst.md` | Not started | Everything |  |
| REPT | `reports.md` | Not started | Everything |  |
| SHOP | `shop.md` | Not started | Everything |  |
| SYNC | `sync.md` | Not started | Everything |  |
| PRNT | `printing.md` | Not started | Everything |  |
| CORE | `core.md` | Not started | Everything |  |
| ADMN | `admin-and-website.md` | Not started | Everything |  |

## AUTH

| ID | Type | Name | File | Story |
|---|---|---|---|---|
| INV-AUTH-001 | Screen | Login page | `lib/features/authentication/presentation/pages/login.dart` | US-AUTH-001 |
| INV-AUTH-002 | Form field | Email | `lib/features/authentication/presentation/pages/login.dart` | US-AUTH-001 |
| INV-AUTH-003 | Form field | Password | `lib/features/authentication/presentation/pages/login.dart` | US-AUTH-001 |
| INV-AUTH-004 | Button | Sign In | `lib/features/authentication/presentation/pages/login.dart` | US-AUTH-001 |
| INV-AUTH-005 | Loading state | Sign In button spinner | `lib/features/authentication/presentation/pages/login.dart` | US-AUTH-001 |
| INV-AUTH-006 | Validation | Email and password required | `lib/features/authentication/presentation/pages/login.dart` | US-AUTH-001 |
| INV-AUTH-007 | Validation | Email must be verified | `lib/features/authentication/presentation/pages/login.dart` | US-AUTH-001 |
| INV-AUTH-008 | Permission | Deactivated employee is refused | `lib/features/authentication/presentation/pages/login.dart` | US-AUTH-001 |
| INV-AUTH-009 | Session rule | 2-hour session timer | `lib/core/services/session_manager.dart` | US-AUTH-001 |
| INV-AUTH-010 | Business rule | Two devices per account | `lib/core/services/active_session_policy.dart` | US-AUTH-002 |
| INV-AUTH-011 | Service method | ActiveSessionService.gateLogin | `lib/core/services/active_session_service.dart` | US-AUTH-002 |
| INV-AUTH-012 | Dialog | Device limit sheet | `lib/core/ui/active_session_prompts.dart` | US-AUTH-002 |
| INV-AUTH-013 | Database table | Firestore users/{uid}/session/active | `lib/core/services/active_session_service.dart` | US-AUTH-002 |
| INV-AUTH-014 | Permission | Own device list only | `firestore.rules` | US-AUTH-002 |
| INV-AUTH-015 | Business rule | Login code required when two-step is on | `lib/features/authentication/presentation/pages/login.dart` | US-AUTH-003 |
| INV-AUTH-016 | API endpoint | sendLoginOtp | `functions/index.js` | US-AUTH-003 |
| INV-AUTH-017 | Service method | ProductSettingsService.reload | `lib/core/services/product_settings_service.dart` | US-AUTH-004 |
| INV-AUTH-018 | Service method | UnitCatalogService.reload | `lib/core/services/unit_catalog_service.dart` | US-AUTH-004 |
| INV-AUTH-019 | Service method | GstSettingsService.reload | `lib/core/services/gst_settings_service.dart` | US-AUTH-004 |
| INV-AUTH-020 | Background job | Report column settings load after sign-in | `lib/features/authentication/presentation/pages/login.dart` | US-AUTH-004 |

## SUB

| ID | Type | Name | File | Story |
|---|---|---|---|---|
| INV-SUB-001 | API endpoint | getSubscriptionAccess | `functions/index.js` | US-SUB-001 |
| INV-SUB-002 | Service method | SubscriptionService.isValidFromPendingAccess | `lib/core/services/subscription_service.dart` | US-SUB-001 |
| INV-SUB-003 | Business rule | When access counts as paid | `functions/index.js` | US-SUB-001 |
| INV-SUB-004 | Offline behaviour | Last known paid period | `lib/core/services/subscription_service.dart` | US-SUB-001 |

## PURC

| ID | Type | Name | File | Story |
|---|---|---|---|---|
| INV-PURC-001 | Export | Purchase report PDF | `lib/features/inventory_management/presentation/pages/enhanced_purchase_screen.dart` | US-PURC-001 |
| INV-PURC-002 | Menu | Three-dot menu: Download (Purchase tab) | `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` | US-PURC-001 |
| INV-PURC-003 | Menu | Side menu: Download (web and desktop) | `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` | US-PURC-001 |
| INV-PURC-004 | Button | Document icon in the expanded purchase view | `lib/features/inventory_management/presentation/pages/enhanced_purchase_screen.dart` | US-PURC-001 |
| INV-PURC-005 | Empty state | No purchases for the report | `lib/features/inventory_management/presentation/pages/enhanced_purchase_screen.dart` | US-PURC-001 |
| INV-PURC-006 | Button | Download arrow in the filter bar (removed 2026-12-23) | `lib/features/inventory_management/presentation/widgets/purchase_filter_widget.dart` | US-PURC-002 |
