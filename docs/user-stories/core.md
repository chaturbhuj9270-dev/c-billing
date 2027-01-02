# Shared parts of the app (CORE)

Coverage: partial. Only the Theme drawer (font, light or dark mode and accent colour), the phone notifications (order reminders and low stock alerts), the capital letters while typing, the side drawers on web and desktop, the popup calendar for a date range, the movement of pages, drawers and popups, sections that wait while they are hidden, removing old copies of lists, and the table of the lists on web and desktop are described here. Language, the rest of the app start, shared dialogs and fields, and the native platform code are not written yet.

### US-CORE-001: Choose the app font
Status: Implemented

As a shop owner or employee, I want to choose the font of the app, so that the screens are easy and pleasant for me to read.

Acceptance criteria:
- Success: Given the side menu, when I tap Theme, choose a font under "Font" and tap "Apply theme", then the drawer closes, all open screens change to that font at once and "Theme set to <theme>" appears.
- Success (open work): Given I have typed something on a screen that is still open, when the font changes, then what I typed is still there.
- Success (sample): Given the Theme drawer, when I look at the fonts, then each name is shown in its own font and the chosen one is marked. The preview at the top shows a small bill with "₹1,250.00" in the chosen font.
- Success (menu): Given a font other than Poppins is chosen, when I open the side menu, then the Theme row also shows the font name.
- Success (next start): Given I chose a font, when I start the app again on the same device, then it opens in that font.
- Success (cancel): Given I tapped another font in the drawer, when I tap Cancel or the close button, then the app keeps its current font.
- Validation: Given nothing was changed in the drawer, when I tap "Apply theme", then the drawer closes and nothing changes.
- Errors: Given the saved font is not known to the app, when the app starts, then Poppins is used.
- Empty states: Given no font was ever chosen, when the app starts, then Poppins is used.
- Permissions: None in code. Every signed-in user can open Theme in the side menu.

Business rules:
- Fonts: Poppins (default), Inter, DM Sans, Plus Jakarta, Manrope, Figtree, Nunito Sans and Rubik.
- The choice works in light and dark mode.
- It is saved on the device only. It is not sent to other devices, and it stays after logout, so the next user of the device sees it too.
- The fonts are part of the app, so no internet is needed.
- Hindi and Marathi letters are always shown in Poppins, because the other fonts do not have them.
- Printed bills, PDF files and barcode stickers do not follow this choice.

Source: `lib/features/dashboard/presentation/pages/flyout_menu.dart` (`_FlyoutMenuState._showThemeDialog`), `lib/features/dashboard/presentation/widgets/theme_sheet.dart` (`ThemeSheet`, `_buildPreview`, `_buildFonts`, `_fontCard`, `_apply`), `lib/core/services/theme_service.dart` (`ThemeService.init`, `setFont`, `preferencesTrailing`), `lib/core/theme/app_font.dart` (`AppFont`, `AppTextStyle`), `lib/core/theme/app_theme.dart` (`AppTheme`), `lib/main.dart` (`main`)

Inventory IDs: INV-CORE-001, INV-CORE-002, INV-CORE-003, INV-CORE-004, INV-CORE-005, INV-CORE-006, INV-CORE-007

### US-CORE-002: Choose light or dark mode
Status: Implemented

As a shop owner or employee, I want to choose light, dark or the setting of my device, so that the app is comfortable to look at.

Acceptance criteria:
- Success: Given the Theme drawer, when I choose Light, Dark or System and tap "Apply theme", then the app changes to that mode, the drawer closes and "Theme set to <theme>" appears.
- Success (preview): Given the Theme drawer, when I tap a mode, then only the preview changes, until I tap "Apply theme".
- Success (System): Given System is chosen, when the device is dark, then the app is dark.
- Success (cancel): Given I tapped another mode, when I tap Cancel or the close button, then the app keeps its mode.
- Validation: Given nothing was changed, when I tap "Apply theme", then the drawer closes and nothing changes.
- Errors: None in code.
- Empty states: Given no mode was ever chosen, when the app starts, then System is used.
- Permissions: None in code.

Business rules:
- The choice is saved on the device only.

Source: `lib/features/dashboard/presentation/widgets/theme_sheet.dart` (`_buildModes`, `_apply`), `lib/features/dashboard/presentation/pages/flyout_menu.dart` (`_FlyoutMenuState._showThemeDialog`), `lib/core/services/theme_service.dart` (`ThemeService.applyPreferences`, `init`)

Inventory IDs: INV-CORE-008

### US-CORE-003: Choose the accent colour
Status: Implemented

As a shop owner or employee, I want to choose the main colour of the app, so that it suits my taste or my shop.

Acceptance criteria:
- Success: Given Light in the Theme drawer, when I tap a colour and "Apply theme", then buttons and headers get that colour, and on web, Windows and macOS also the card "GST to pay in cash" of the wide My GST page (US-GST-011). The menu bar and the soft glow behind it (US-DASH-004) and the Total card of the wide billing page (US-BILL-039) get shades of that colour.
- Success (own colour): Given the last circle, when I tap it, set hue, saturation and lightness and tap "Use colour", then my own colour is chosen in the drawer.
- Success (cancel): Given I tapped another colour, when I tap Cancel or the close button, then the app keeps its colour.
- Validation: None in code. The lightness of an own colour can only be set between 12% and 55%.
- Errors: Given the saved colour is not known to the app, when the app starts, then Green is used.
- Empty states: Given no colour was ever chosen, when the app starts, then Green is used.
- Permissions: None in code.

Business rules:
- Colours: Green (default), Yellow, Maroon, Violet, Purple, Pink, Orange and Custom.
- The colours are hidden when dark is chosen, or when System is chosen and the device is dark.
- On web, Windows and macOS, Green is a calmer green than on phones, tablets and Linux. The other colours are the same everywhere.
- In light mode, the shadows of raised cards, search boxes and chips carry a little of the chosen colour. In dark mode they are black.
- The choice is saved on the device only.
- The names of the colours, the window for an own colour and "Theme set to" are always in English (see Q-018).

Source: `lib/features/dashboard/presentation/widgets/theme_sheet.dart` (`_buildSwatches`, `_pickCustomColor`), `lib/core/theme/brand_accent.dart` (`AppAccentPalette`, `BrandAccent`), `lib/core/services/theme_service.dart` (`ThemeService.applyPreferences`), `lib/core/theme/app_theme.dart` (`AppColors.brandCard`), `lib/core/theme/app_depth.dart` (`AppDepth.card`, `control`), `lib/core/ui/shell_backdrop.dart` (`ShellColors.of`)

Inventory IDs: INV-CORE-009, INV-CORE-010

### US-CORE-004: Get reminded of an order on the phone
Status: Implemented

As a shop owner or employee with access to Orders, I want a phone notification one day before and on the day of an order, so that I do not forget to deliver it.

Acceptance criteria:
- Success (day before): Given an open order for 5 January 17:00 and the reminder time 9:00 AM, when it is 4 January 9:00 AM, then the phone shows "Order tomorrow: <order name>" with the customer, date and time.
- Success (order day): Given the same order, when it is 5 January 9:00 AM, then the phone shows "Order today: <order name>".
- Success (early order): Given an order at or before the reminder time, when its day comes, then the reminder for that day is shown 1 hour before the order.
- Success (order taken late): Given the reminder time 9:00 AM, when I take an order at 10:00 for 17:00 the same day, then it is reminded at 16:00.
- Success (schedule): Given schedule items on other days than the order, when those days come, then each day has its own reminders. The names of the schedule items of that day are in the text.
- Success (app closed): Given the reminders were set on this phone, when the app is closed or there is no internet, then they are still shown. On Android they are set again after the phone restarts.
- Success (change): Given an order that gets another date, or becomes delivered, cancelled, converted to a bill or deleted, when this phone has the change, then its reminders are moved or removed.
- Validation: None in code.
- Errors: Given the reminders cannot be set, when that happens, then no message is shown. The app tries again at the next change of an order or the next time it is opened.
- Empty states: Given no open orders, when the app checks, then no reminder is set. Given an order without a name, then the title is only "Order tomorrow" or "Order today".
- Permissions: Given an employee without the Orders module, when the app checks, then no order reminders are set on that phone.

Business rules:
- Orders that are Pending, Confirmed or In Progress get reminders.
- The text has no amounts, because it can be read on a locked phone.
- A time of 00:00 counts as "no time": only the date is shown.
- If a day has several times, the earliest one is used.
- At most 60 reminders are set, the nearest first. Later ones are added when the app is opened again.
- A reminder whose moment has already passed when the order is saved is not shown. So an order taken after the reminder time for the next day gets only the reminder on the day itself, and an order taken less than 1 hour before it is due gets none.
- An order taken after the reminder time for later the same day is reminded 1 hour before only when it has a time. What counts is when the order was first made: an older order that is moved to later today after the reminder time gets no reminder (see Q-061).
- An order made on another phone is reminded here only after the app on this phone has received it.
- Android may show a reminder a few minutes late.
- For an order between 00:00 and 01:00, the reminder of 1 hour before comes on the evening before and still says "Order today" (see Q-062).
- Reminders only read orders. They change no order, stock, bill or ledger.

Source: `lib/core/notifications/app_notifications.dart` (`AppNotifications.refresh`, `_syncOrderReminders`, `_openOrders`, `_orderText`), `lib/core/notifications/notification_rules.dart` (`NotificationRules.planOrderReminders`), `lib/core/notifications/notification_gateway.dart` (`PluginNotificationGateway.schedule`), `lib/core/database/local_store.dart` (`loadOrdersToRemind`), `android/app/src/main/AndroidManifest.xml` (`ScheduledNotificationBootReceiver`)

Inventory IDs: INV-CORE-011, INV-CORE-012, INV-CORE-013

### US-CORE-005: Get an alert when stock is low
Status: Implemented

As a shop owner or employee with access to Availability, I want a phone notification when a product is running low, so that I can buy more in time.

Acceptance criteria:
- Success (low): Given a product with enough stock, when its stock reaches the minimum stock level, then the phone shows "Low Stock: <product name>" with "Only <quantity> <unit> left".
- Success (empty): Given a product with some stock, when it runs out, then the phone shows "Out of Stock: <product name>" with "Time to buy more stock."
- Success (once): Given a product that was already reported as low, when more is sold but some is left, then there is no new notification.
- Success (again): Given a low product that was restocked above its level, when it gets low again, then it is reported again.
- Success (several): Given several products that get low together, when the app checks, then one notification "<number> products are low on stock" lists the first 5 and "+<number>" for the rest, with empty products first.
- Success (first check): Given the first check on this phone, when some products are already low, then they are reported once in one notification. Products that are already out of stock are not in it (see Q-063).
- Validation: None in code.
- Errors: Given the check fails, when that happens, then no message is shown and it is tried again at the next change of stock or the next time the app is opened.
- Empty states: Given no active products, when the app checks, then nothing is reported.
- Permissions: Given an employee without the Availability module, when the app checks, then no stock alert is shown on that phone.

Business rules:
- Low = stock at or below the minimum stock level of the product, or 10 when none is set (see Q-064). Out of stock = 0.
- The stock is the sum of the open purchase batches, or the product's own stock when it has none, in the stock unit.
- The check runs only while the app is running: about 4 seconds after the last change of a product or batch, and when the app is opened. It waits while data is being synced.
- A product that the app sees for the first time after the first check is only remembered, not reported, even when it is low (see Q-063).
- Nothing is checked while low stock alerts are switched off or the phone does not allow notifications.

Source: `lib/core/notifications/app_notifications.dart` (`AppNotifications.checkStock`, `_stockChanged`, `_stockText`), `lib/core/notifications/notification_rules.dart` (`NotificationRules.checkStock`, `StockItem.level`), `lib/core/notifications/notification_settings.dart` (`NotificationSettings.loadStockLevels`, `saveStockLevels`), `lib/core/database/local_store.dart` (`loadStockItems`), `lib/core/services/sync_bootstrap.dart` (`SyncBootstrap.isSyncing`)

Inventory IDs: INV-CORE-014, INV-CORE-015, INV-CORE-016

### US-CORE-006: Choose which notifications this phone gets
Status: Implemented

As a shop owner or employee, I want to choose my notifications and the time of the reminders, so that the phone tells me only what I need.

Acceptance criteria:
- Success: Given the side menu, when I tap Notifications under the settings, then a page opens with the switches "1 day before", "On the order day" and "Low stock alerts", and the "Reminder time".
- Success (change): Given that page, when I change a switch or the time, then it is saved at once and the reminders are set again.
- Success (test): Given the phone allows notifications, when I tap "Send a test notification", then "Notifications are working on this phone." is shown as a notification.
- Validation: Given both order switches are off, when I tap the reminder time, then nothing happens.
- Errors: None in code.
- Empty states: Given nothing was changed before, when the page opens, then all three switches are on and the time is 9:00 AM. While loading, a progress circle is shown.
- Permissions: Given an employee without the Orders module, then the order settings are not shown. Without the Availability module, the stock setting is not shown. The menu item itself is shown to everyone.

Business rules:
- Only on Android and iOS. On Windows, macOS, Linux and in a web browser the menu item is not shown and there are no notifications.
- The choices are kept on this phone only and are not sent to other devices. They stay after logout, so the next user of the phone has them too.

Source: `lib/core/notifications/notification_settings_page.dart` (`NotificationSettingsPage`), `lib/core/notifications/notification_settings.dart` (`NotificationSettings`), `lib/core/notifications/app_notifications.dart` (`AppNotifications.isSupported`, `saveSettings`, `sendTest`), `lib/features/dashboard/presentation/pages/flyout_menu.dart` (`_FlyoutMenuState`)

Inventory IDs: INV-CORE-017, INV-CORE-018, INV-CORE-019, INV-CORE-020, INV-CORE-021

### US-CORE-007: Allow notifications on the phone
Status: Implemented

As a shop owner or employee, I want to be told why the app wants to send notifications, so that I can decide to turn them on.

Acceptance criteria:
- Success: Given I am signed in and the phone does not allow notifications yet, when the app has been open for about 2 seconds, then "Never miss an order" explains them once, with "Turn on" and "Not now".
- Success (turn on): Given that explanation, when I tap "Turn on", then the phone asks for its permission. When I allow it, the reminders and alerts start.
- Success (not now): Given that explanation, when I tap "Not now", then the phone asks nothing and the explanation does not come back.
- Success (later): Given notifications are off, when I open the Notifications page, then "Notifications are off" is shown with "Turn on".
- Validation: None in code.
- Errors: Given the phone no longer shows its question, when I tap "Turn on" on the Notifications page, then the phone settings of the app open. When I come back, the page checks the permission again.
- Empty states: Given the phone already allows notifications, when the app opens, then no explanation is shown.
- Permissions: Given an employee with neither the Orders nor the Availability module, when the app opens, then the explanation is not shown.

Business rules:
- The explanation is shown once per phone. If another page or window is open at that moment, it is shown the next time the app starts.

Source: `lib/core/notifications/notification_settings_page.dart` (`showNotificationPrompt`, `_NotificationSettingsPageState._turnOn`), `lib/core/notifications/app_notifications.dart` (`AppNotifications.shouldAsk`, `requestPermission`), `lib/core/notifications/notification_settings.dart` (`NotificationSettings.wasAsked`, `markAsked`), `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` (`_OptimizedDashboardViewState._startNotifications`)

Inventory IDs: INV-CORE-022, INV-CORE-023

### US-CORE-008: Open the right page from a notification
Status: Implemented

As a shop owner or employee, I want to tap a notification and see what it is about, so that I can act at once.

Acceptance criteria:
- Success (order): Given an order reminder, when I tap it, then the order list opens.
- Success (stock): Given a low stock alert or the test notification, when I tap it, then the Availability page opens.
- Success (open work): Given an unfinished bill, when I tap a notification, then the page opens on top and the bill is still there when I go back.
- Success (app closed): Given the app is closed, when I tap a notification, then the app starts and opens the page once the shop is open.
- Validation: None in code.
- Errors: None in code.
- Empty states: None in code.
- Permissions: Given an employee who no longer has access to the module, when they tap the notification, then no page opens.

Business rules:
- The page opens as a whole. The order or product of the notification is not selected.

Source: `lib/core/notifications/app_notifications.dart` (`AppNotifications.start`, `_onTap`, `_deliverWaiting`), `lib/core/notifications/notification_gateway.dart` (`PluginNotificationGateway.launchPayload`), `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` (`_OptimizedDashboardViewState._openFromNotification`)

Inventory IDs: INV-CORE-024

### US-CORE-009: Stop the notifications of a shop after signing out
Status: Implemented

As the system, I want to remove all notifications when the user signs out, so that nothing of the shop appears on the phone any more.

Acceptance criteria:
- Success: Given reminders are set on the phone, when the user signs out, then all of them are cancelled and the stock is no longer checked.
- Success (sign in again): Given the user signs in again, when the shop is open, then the reminders are set again.
- Validation: None in code.
- Errors: Given cancelling fails, when that happens, then no message is shown.
- Empty states: None in code.
- Permissions: None in code.

Business rules:
- The last known stock level of each product is kept on the phone per shop. After signing in again, only products that got worse since then are reported.

Source: `lib/core/notifications/app_notifications.dart` (`AppNotifications.stop`, `_listen`), `lib/core/notifications/notification_settings.dart` (`NotificationSettings.loadStockLevels`)

Inventory IDs: INV-CORE-025

### US-CORE-010: Get capital letters while I type
Status: Implemented

As a shop owner or employee, I want names, addresses and notes to get capital letters by themselves, so that my records and prints look tidy.

Acceptance criteria:
- Success (names): Given a field for a name, address or title, when I type or paste "rahul hajare", then it becomes "Rahul Hajare".
- Success (notes): Given a field for notes or a description, when I type "call first. pay later", then it becomes "Call first. Pay later".
- Success (own capitals): Given I type "GST" or "LED TV", then it stays as typed.
- Success (units): Given a name field, when I type "sugar 500 gm", then it becomes "Sugar 500 gm". A unit after a number stays small.
- Success (correction): Given "De Souza", when I delete the D and type a small d in front of "e", then "de Souza" stays, also when I type more words after it.
- Success (saved text): Given a saved text with small first letters, when I add a word, then only the new word gets a capital.
- Success (deleting): Given I delete letters, then nothing else is changed.
- Validation: None in code.
- Errors: None in code.
- Empty states: None in code.
- Permissions: None in code.

Business rules:
- Every word gets a capital: names and addresses at sign-up and of customers, suppliers and employees; company name, contact person and address; full name and address in My Profile; shop name, owner, address, bank and account holder; titles, customer, address and place of orders and quotations; schedule items; expense title and paid to; product name, category, company, colour and composition; storage location in a purchase; patient and doctor; service charge descriptions, names of extra charges on a bill, the name of the other tax and names of own columns.
- Only the first letter of a sentence gets a capital: descriptions of products, orders, quotations and expenses; notes of orders, quotations, schedule items, expenses, purchases and payments of customers and suppliers; the reason for cancelling an order; the shop terms.
- A new word starts after a space or one of . , / & ( ) -. A sentence starts after . ! or ? with a space, or on a new line.
- These units stay small after a number: kg, g, gm, gms, gram, grams, mg, mcg, q, l, lt, ltr, litre, ml, m, mm, cm, ft, feet, inch, in, mtr, sqft, w, v, pc, pcs, pkt, nos, x.
- Only the word that is typed or pasted is changed. When letters are added at the end of a word in small letters, that word gets its capital again.
- A word that already has a capital inside, such as "iPhone" or "mAh", stays as it is when pasted. When "iPhone" is typed letter by letter, the first letter becomes a capital and must be corrected as above. "5000 mAh" stays, because a small m after a number is kept.
- Email, password, codes, UPI ID, IFSC, GST number, drug licence, batch, reference number, phone, units and search are left as typed. For the names of the units in a master unit, only the keyboard of the phone suggests capitals.
- Hindi and Marathi letters are not changed.
- Saved records change only when somebody edits them. Downloads, imports and the texts the app writes in the ledger are not changed.

Source: `lib/core/utils/app_text_case.dart` (`AppTextCase.words`, `sentences`, `formatters`), `lib/features/authentication/presentation/widgets/auth_form.dart` (`AuthTextField`), `lib/features/billing/presentation/pages/billing_page.dart`, `lib/features/billing/presentation/pages/bill_settings_page.dart`, `lib/features/customer/presentation/pages/enhanced_customer_page.dart`, `lib/features/customer/presentation/pages/customer_details_page.dart`, `lib/features/customer/presentation/pages/customer_transactions_page.dart`, `lib/features/supplier/presentation/pages/enhanced_supplier_page.dart`, `lib/features/supplier/presentation/pages/supplier_transactions_page.dart`, `lib/features/company/presentation/pages/enhanced_company_page.dart`, `lib/features/employee/presentation/pages/employees_page.dart`, `lib/features/dashboard/presentation/pages/profile_page.dart`, `lib/features/shop/presentation/pages/shop_details_page.dart`, `lib/features/expense/presentation/pages/expenses_page.dart`, `lib/features/event_order/presentation/pages/event_order_screen.dart`, `lib/features/event_order/presentation/pages/event_order_list_page.dart`, `lib/features/event_order/presentation/pages/event_order_custom_columns_page.dart`, `lib/features/event_order/presentation/widgets/quick_add_order_sheets.dart`, `lib/features/quotation/presentation/pages/quotation_screen.dart`, `lib/features/inventory_management/presentation/pages/enhanced_product_page.dart`, `lib/features/inventory_management/presentation/pages/product_settings_page.dart`, `lib/features/inventory_management/presentation/pages/purchase_page.dart`, `lib/features/inventory_management/presentation/pages/enhanced_purchase_screen.dart`, `lib/features/inventory_management/presentation/pages/invoice_scanner_page.dart`, `lib/features/inventory_management/presentation/widgets/quick_add_party_sheet.dart`

Inventory IDs: INV-CORE-026, INV-CORE-027, INV-CORE-028, INV-CORE-030

### US-CORE-011: Start with an empty description field
Status: Implemented

As a shop owner or employee, I want description and notes fields to be empty, so that I do not take a sample text for something that is saved.

Acceptance criteria:
- Success: Given a new service charge on a bill, order or quotation, a new expense, a new purchase, the receipt of a customer payment or a manual supplier entry, when the form opens, then its description or notes field is empty and shows only its name, without a sample text.
- Validation: Given a service charge without a description, when I add it, then it is refused as before. The other fields are optional.
- Errors: None in code.
- Empty states: Same as Success.
- Permissions: Same as the page with the field.

Business rules:
- An expense, order or quotation that is opened again shows its saved text.
- The reason for cancelling an order still shows an example.

Source: `lib/features/billing/presentation/pages/billing_page.dart` (`_AddServiceChargePageState`), `lib/features/event_order/presentation/pages/event_order_screen.dart` (`_AddEventServiceChargePageState`), `lib/features/quotation/presentation/pages/quotation_screen.dart` (`_QuotationScreenState._addServiceCharge`), `lib/features/expense/presentation/pages/expenses_page.dart` (`_AddExpenseSheetState`), `lib/features/customer/presentation/pages/customer_details_page.dart` (`ReceivePaymentSheet`), `lib/features/inventory_management/presentation/pages/purchase_page.dart` (`_PurchasePageState`), `lib/features/supplier/presentation/pages/supplier_transactions_page.dart` (`_SupplierTransactionsPageState`)

Inventory IDs: INV-CORE-029

### US-CORE-012: Use side drawers on web and desktop
Status: Implemented

As a shop owner or employee on web, Windows or macOS, I want forms and settings to open in a panel at the side, so that I still see the page I came from.

Acceptance criteria:
- Success: Given I open a form, a settings page or another page that slides in, when it opens, then it is a panel at the right edge over the full height, and the page behind it is dimmed.
- Success (close): Given an open drawer, when I tap its X, then it closes and the page behind can be used again. A page with its own heading has the X there, in place of the back arrow, and it does the same as the back arrow did.
- Success (keyboard and mouse): Given a drawer that may be dismissed, when I press Escape or click the dimmed page, then it closes too.
- Validation: None in code.
- Errors: None in code.
- Empty states: None in code.
- Permissions: Same as the page that opened the drawer.

Business rules:
- A page takes 50% of the window, at least 520 and at most 760. A form or sheet takes 34%, at least 380 and at most 460. A drawer is never wider than the window minus 24.
- A drawer shows one X. The drawer hides its own while a heading inside it has one.
- Changed bill settings reach the page behind with every way of closing.
- Phones and tablets, and Linux, keep the bottom sheets and full pages with a back arrow.

Source: `lib/common_widgets/glass_bottom_sheet.dart` (`_showDesktopSideDrawer`, `showAppPage`), `lib/common_widgets/desktop_drawer_scope.dart` (`DesktopDrawerScope`, `DesktopDrawerHeader`), `lib/common_widgets/app_top_bar.dart` (`AppTopBar._buildDesktopBar`), `lib/common_widgets/app_form_sheet.dart` (`AppFormSheetHeader`), `lib/features/billing/presentation/pages/bill_settings_page.dart`

Inventory IDs: INV-CORE-031, INV-CORE-032

### US-CORE-013: Choose a date range in a popup calendar
Status: Implemented

As a shop owner or employee, I want to choose the first and last day in a small calendar over the page, so that I still see which page I am on.

Acceptance criteria:
- Success: Given a page with a choice for custom dates, when I tap it, then a calendar opens as a popup in the middle of the window, on phones and on computers. It opens on the month of the first marked day, or on the current month when no day is marked. Some pages, such as Orders and Dashboard, mark a range at the start.
- Success (choose): Given the calendar is open, when I tap a first and a last day and then "Apply range", then the popup closes and the page uses these dates. If I tap the later day first, the two days are put in the right order. A third tap starts a new range.
- Success (quick choices): Given the calendar is open, when I tap Today, Last 7 days, This month or Last month, then these days are marked. The page changes only after "Apply range".
- Success (type): Given I tap the pencil, when I type both dates and tap "Apply range", then the popup closes and the page uses the typed dates. When I press Enter, or tap the calendar icon that replaced the pencil, then these days are only marked.
- Success (close): Given the calendar is open, when I tap X or outside the popup, then it closes and the page keeps its dates.
- Validation: Given only a first day is chosen and the typed fields are closed, when I tap "Apply range", then nothing happens. Days outside the allowed period are grey and cannot be tapped.
- Errors: Given the typed fields are open, when a date is missing or cannot be read and I tap "Apply range", press Enter or tap the calendar icon, then the popup stays open, the marked days stay as they were, and "Enter Both Dates Like 31/12/2026" is shown in red below the fields. The message goes away when I tap a day or a quick choice, or when both dates can be read.
- Empty states: Given no day is chosen, then the title is "Select dates" and "Apply range" cannot be used while the typed fields are closed.
- Permissions: Same as the page that opens the calendar.

Business rules:
- Used by Invoices, the transactions of a customer, the customer list, Dashboard, Orders, Expenses, the purchase filter, Business reports and My GST.
- Each page sets its own first and last day. My GST allows 1 July 2017 up to 365 days from today. Invoices, Dashboard and the purchase filter allow 1 January 2020 up to today.
- Quick choices and typed dates are cut to the allowed days. "Last 7 days" includes today. "This month" runs to the end of the month if the page allows it.
- One day can be a range: tap it twice.
- The title shows the years only when the range goes from one year into another. The number of days is shown at the bottom, and both days count.
- Dates can be typed like Apr 1, 2026; Apr 1 2026; 1 Apr 2026; 01/04/2026 (day first) or 2026-04-01. A year with two digits counts as 20xx, so 31/01/26 is 31 January 2026. With dashes the year always comes first (Q-109). A typed date outside the allowed days becomes the nearest allowed day, without a message.
- In light mode the first and last day, the days between them and "Apply range" have the colour chosen in the Theme drawer (US-CORE-003).
- The popup is 640 wide in a window at least 720 wide, otherwise the window minus 28. It is always at least 24 lower than the window.
- Texts, quick choices and the message for typed dates follow the app language. Names of months, dates and the letters of the weekdays are in English.

Source: `lib/common_widgets/range_calendar_sheet.dart` (`showAppRangeCalendar`, `AppRangeCalendarPage`, `_AppRangeCalendarPageState._selectDay`, `_applyPreset`, `_applyTypedRange`, `_tryParse`, `_clamp`, `_apply`, `_title`), `lib/features/gst/presentation/pages/gst_module_page.dart` (`_GstModulePageState._selectPreset`), `lib/features/billing/presentation/pages/bills_list_page.dart` (`_showDateFilterDialog`), `lib/features/customer/presentation/pages/customer_transactions_page.dart` (`_showCustomDatePicker`), `lib/features/customer/presentation/widgets/customer_filter_widget.dart` (`_pickCustomRange`), `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` (`_showCustomDateRangePicker`), `lib/features/event_order/presentation/pages/event_order_list_page.dart` (`_showCustomDateRangePicker`), `lib/features/expense/presentation/pages/expenses_page.dart` (`_showCustomDatePicker`), `lib/features/inventory_management/presentation/widgets/purchase_filter_widget.dart` (`_showCustomDatePicker`), `lib/features/reports/presentation/pages/unified_reports_page.dart` (`_pickCustomRange`)

Inventory IDs: INV-CORE-033, INV-CORE-034, INV-CORE-035, INV-CORE-036, INV-CORE-037

### US-CORE-014: See where a page, drawer or popup comes from
Status: Implemented

As a shop owner or employee, I want pages, drawers and popups to move softly when they open and close, so that I can follow what happens on the screen.

Acceptance criteria:
- Success (page): Given a screen narrower than 700, when a page opens, then it slides in from the right and fades in, and the page below moves a little to the left. Going back does the opposite.
- Success (page, wide): Given a screen at least 700 wide, when a page opens, then it rises a little and fades in.
- Success (page, iPhone and iPad): Given iOS, then pages keep the movement of the system and the swipe from the left edge that goes back.
- Success (tabs): Given the main screen on a phone, when I choose another tab, then it glides in from the side it is on. On web, Windows and macOS a section of the menu rises a little.
- Success (drawers): Given a bottom drawer on a phone or a side drawer on web, Windows and macOS, when it opens or closes, then it slides from the bottom or from the right.
- Success (popups): Given a question or message, the preview on a computer, or the bill details or the stock report as a popup, when it opens or closes, then it grows or shrinks a little and fades.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given the first section after sign-in, then it is there without movement.
- Permissions: None in code.

Business rules:
- It is only movement. What a page, drawer or button does is not changed, and nothing waits for it.
- What I typed and how far I scrolled in a section stays when I change the section.
- Times: page 320 milliseconds, going back 260; bottom drawer 340, closing 240; side drawer 340; popup and section 240.
- When animations are switched off on the device, sections do not move. For pages, drawers and popups the app leaves this to Flutter, which shortens the movement.
- The popup calendar (US-CORE-013), the side menu and the first question of the app tour keep their own movement.

Source: `lib/core/ui/app_motion.dart` (`AppMotion`, `AppPageTransitionsBuilder`, `PaneEntrance`, `showAppDialog`), `lib/core/theme/app_theme.dart` (`AppTheme`), `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` (`_buildWebContent`, `_mobilePanes`), `lib/common_widgets/glass_bottom_sheet.dart` (`showAppBottomSheet`, `_showDesktopSideDrawer`)

Inventory IDs: INV-CORE-038, INV-CORE-039, INV-CORE-040

### US-CORE-015: Find a section up to date when I open it again
Status: Implemented

As a shop owner or employee, I want a section I left to show the current data when I return, so that the open section stays fast and no list is old.

Acceptance criteria:
- Success: Given I opened a section and went to another one, when records are saved or downloaded meanwhile, then the hidden section does not read its list again.
- Success (open again): Given records changed while the section was hidden, when I open it again, then it shows the current records.
- Success (many changes): Given several changes while Stock, Purchase or Products was hidden, when I open it again, then the changes are loaded together.
- Success (visible): Given the section is open, when a record changes, then its list changes by itself.
- Validation: None in code.
- Errors: None in code for the waiting itself.
- Empty states: Given a section was never opened, then nothing is loaded for it.
- Permissions: Same as the section.

Business rules:
- This holds for Customers, Stock and Purchase on every device, and also for Invoices, Products, Suppliers and Companies on web, Windows and macOS, where they are sections of the menu bar.
- Billing and the dashboard do not wait while they are hidden. For the dashboard see US-DASH-007.
- A page that opens on top of the section does not make the section wait. A page opened on its own, such as Products from the quick actions, never waits.
- The Purchase list also changes when only the invoice of a purchase changes.

Source: `lib/core/ui/pane_visibility.dart` (`PaneVisibility`, `PaneRefreshMixin.pauseWhileHidden`, `reloadWhenVisible`), `lib/core/ui/app_motion.dart` (`PaneEntrance`), `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` (`_buildWebContent`, `_buildTabContent`), `lib/features/customer/presentation/pages/enhanced_customer_page.dart` (`_setupLocalStream`, `_setupEventOrderStream`), `lib/features/availability/presentation/pages/availability_page.dart` (`_setupBatchStream`, `_onProductsChanged`), `lib/features/inventory_management/presentation/pages/enhanced_purchase_screen.dart` (`_setupPurchaseStream`, `_reloadPurchases`), `lib/features/inventory_management/presentation/pages/enhanced_product_page.dart` (`_setupLocalStream`, `_setupBatchStream`, `_setupCrossPageRefresh`), `lib/features/supplier/presentation/pages/enhanced_supplier_page.dart` (`_setupLocalStream`), `lib/features/company/presentation/pages/enhanced_company_page.dart` (`_setupLocalStream`), `lib/features/billing/presentation/pages/bills_list_page.dart` (`_BillsListPageState.initState`)

Inventory IDs: INV-CORE-041

### US-CORE-016: Remove old copies of lists from the app settings
Status: Implemented

As the system, I want to remove copies of whole lists that older versions kept in the app settings, so that the app does not start slower as the shop grows.

Acceptance criteria:
- Success: Given copies from an older version, when the app starts, then they are removed in the background and the first screen does not wait for it.
- Success (data stays): Given the copies were removed, when I open a list, then all records are there, because they come from the database on the device.
- Validation: None in code.
- Errors: Given a copy cannot be removed, then no message is shown and it is tried again at the next start.
- Empty states: Given there are no copies, then nothing is changed.
- Permissions: None in code.

Business rules:
- Removed are the copies of customers, suppliers, bills, products and companies, the suppliers of the Companies page, and the products, suppliers and companies of the purchase form.
- Held bills, purchase units and other settings stay.
- The app no longer writes such copies.

Source: `lib/core/services/local_user_data_guard.dart` (`LocalUserDataGuard.removeOldListCaches`), `lib/main.dart` (`initializeServices`)

Inventory IDs: INV-CORE-042

### US-CORE-017: See a list as a table on a computer
Status: Implemented

As a shop owner or employee, I want the lists of the app as tables on a computer, so that I can compare many records at once.

The table is the same everywhere. What each list shows is in its own story: purchases US-PURC-015, products US-PROD-004, stock US-STOCK-002, suppliers US-SUPP-005, companies US-COMP-001, customers US-CUST-013, invoices US-BILL-048, quotations US-QUOT-005, orders US-EVNT-015, expenses US-EXPN-001 and return history US-PRET-002.

Acceptance criteria:
- Success: Given one of these lists on web, macOS or Windows in a window at least 980 wide, when it opens, then it is a table in one card: a bar with the search and the filters of the list, "Compact" and "Columns" at the top, then the headings and the rows.
- Success (total): Given a list with amounts, then the last row "Total" has the sums of all records that match the filters and the search, not only of the open page.
- Success (pages): Given more than 50 records match, when I press the arrows at the bottom right, then the next or previous 50 are shown. "Showing X of Y" and "Page X of Y" say where I am.
- Success (search): Given a list with a search, when I type, then only matching records stay and page 1 is shown. The cross in the field clears the search. The cursor stays in the field while the list loads.
- Success (narrower window): Given a window narrower than 980, or a phone, then the list has its cards.
- Validation: None in code.
- Errors: See the story of the list.
- Empty states: Given the list is loading for the first time, then grey lines are shown. Stock and Invoices show a progress circle for the whole page instead. Given nothing matches, then a message is in place of the headings and rows, and the bar stays.
- Permissions: Same as the page of the list.

Business rules:
- On Linux, tablets and phones the lists always have cards.
- X in "Showing X of Y" is the number of rows on the open page.
- Every change of the search or a filter shows page 1.
- Amounts have ₹, two decimals and a comma after every three digits, for example ₹100,000.00.
- An empty value is "—". A long text is cut, and the tooltip shows it in full.
- Dates have the form 30 Dec 2026. The column Sync shows "Synced" or "Unsynced".
- When the table does not fit, some columns become narrower and Sync has only its icon. When it still does not fit, Invoices leaves out its column Payment type (US-BILL-055). After that the table scrolls sideways.
- The filters stand beside the search, or below it when the bar is narrower than 920. In Orders and Invoices they are always below it.
- The table itself only shows. It changes no record, stock or ledger entry.

Source: `lib/common_widgets/app_data_table.dart` (`AppDataTable`, `_AppDataTableState._table`, `_total`, `_footer`, `_toolbar`, `_searchField`, `_skeleton`, `AppTableEmpty`, `TableCells`), `lib/core/ui/desktop_canvas.dart` (`DesktopCanvas.wide`)

Inventory IDs: INV-CORE-043, INV-CORE-044, INV-CORE-045, INV-CORE-046, INV-CORE-047, INV-CORE-052

### US-CORE-018: Sort a table
Status: Implemented

As a shop owner or employee, I want to sort a table by a column, so that I quickly find the largest, newest or a certain record.

Acceptance criteria:
- Success: Given a table (US-CORE-017), when I press a heading, then all matching records are sorted by it and page 1 is shown. An arrow in the heading shows the direction.
- Success (reverse): Given the table is sorted by a column, when I press its heading again, then the order turns around.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given nothing matches, then there are no headings.
- Permissions: Same as the page of the list.

Business rules:
- Texts start from A, dates with the newest and figures with the largest. Stock quantities start with the smallest. Sync starts with the unsynced records.
- Capital and small letters count as the same. Codes of products, suppliers and companies are sorted by their number, so 9 comes before 10.
- Records with an equal value keep the order in which the list came. Records without a date stand at the end in both directions.
- Actions and the product names of a return cannot be sorted.
- The order is not saved. Only in Invoices it also changes the report (US-BILL-048).

Source: `lib/common_widgets/app_data_table.dart` (`_AppDataTableState._sortBy`, `_sorted`, `_headCell`, `AppTableColumn.descendingFirst`, `TableCells.codeKey`)

Inventory IDs: INV-CORE-048

### US-CORE-019: Add up ticked rows of a table
Status: Implemented

As a shop owner or employee, I want to tick some rows of a table, so that I see their amount together.

Acceptance criteria:
- Success: Given the table of purchases, invoices, quotations, orders, expenses or returned purchases, when I tick rows, then "N selected" and the sum of their amounts are shown at the bottom left, in place of "Showing X of Y".
- Success (whole page): Given such a table, when I tick the box in the heading, then all rows of the open page are ticked. When all of them are ticked, it unticks them.
- Success (clear): Given ticked rows, when I press "Clear", then no row is ticked.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given nothing matches, then there are no tick boxes.
- Permissions: Same as the page of the list.

Business rules:
- Ticking only adds up. Nothing else can be done with the ticked rows, and reports do not follow them.
- The sum is the net sales of invoices, the total of orders and the amount in the other lists.
- Rows stay ticked on the other pages and count in the sum. Ticked rows that a filter or the search hides are not counted.
- Ticks are not saved.
- Products, stock, suppliers, companies and customers have no tick boxes.

Source: `lib/common_widgets/app_data_table.dart` (`AppDataTable.amountOf`, `_AppDataTableState._head`, `_row`, `_checkbox`, `_footer`)

Inventory IDs: INV-CORE-049

### US-CORE-020: Choose how a table looks
Status: Implemented

As a shop owner or employee, I want to choose the height of the rows and the columns of each table, so that I see what matters to me.

Acceptance criteria:
- Success (rows): Given a table (US-CORE-017), when I press "Compact", then the rows become smaller. Pressing it again makes them normal.
- Success (columns): Given a table, when I press "Columns" and remove the tick of a column, then it is hidden. Ticking it shows it again. The menu stays open.
- Success (remembered): Given I changed the look of a list, when I open it again on this device, then it is the same.
- Validation: Given the menu "Columns", then the most important columns of the list and Actions cannot be hidden.
- Errors: None in code.
- Empty states: None in code.
- Permissions: Same as the page of the list.

Business rules:
- At first the rows are normal. Some columns are hidden at first. They are named in the story of the list.
- Each list has its own look. It is saved on the device only, for everyone who uses it.
- In small rows the second line of a cell is in the tooltip, and a label is beside the name.
- The arrow at the end of a row in Stock and in the return history has no name. It is always shown and is not in the menu.

Source: `lib/common_widgets/app_data_table.dart` (`_AppDataTableState._columnsMenu`, `_loadLayout`, `_saveLayout`, `AppTableColumn.canHide`, `hiddenAtFirst`, `TableCells.title`)

Inventory IDs: INV-CORE-050, INV-CORE-051
