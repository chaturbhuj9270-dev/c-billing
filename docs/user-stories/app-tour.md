# App tour (TOUR)

Coverage: partial. All parts of the tour are described here. The Hindi and Marathi texts, the full list of explanations for single fields and buttons, and whether each step says exactly what its page does, are not checked.

A tour explains the app on its real pages. It shows and explains only: it saves no bill, stock, ledger entry or setting. The only thing it saves is which tours were seen.

### US-TOUR-001: Be asked once whether I want the app tour
Status: Implemented

As a new shop owner or employee, I want the app to offer a tour after I sign in, so that I learn it without training.

Acceptance criteria:
- Success: Given I was never asked on this device, when the main screen has been open for about 1 second, then "Shall We Show You Around?" appears with the languages English, Hindi and Marathi, "Start Tour" and "Later".
- Success (language): Given this question, when I tap a language, then the whole app changes to it and the question stays open.
- Success (start): Given this question, when I tap "Start Tour", then the tour "Start Here" starts (US-TOUR-002), and hints for the modules are switched on (US-TOUR-005).
- Success (later): Given this question, when I tap "Later" or next to the window, then it closes and is not asked again.
- Validation: Given another page or window is open above the main screen at that moment, then the question is not shown. It is tried again the next time the main screen is opened.
- Errors: None in code.
- Empty states: None in code.
- Permissions: None in code. Every signed-in user is asked.

Business rules:
- It is asked once for each login on each device. It counts as asked as soon as it appears, whatever is chosen.
- The answer is saved on the device only.

Source: `lib/features/app_tour/app_tour.dart` (`AppTour.welcome`, `storeKey`), `lib/features/app_tour/tour_welcome.dart` (`showTourWelcome`, `TourWelcome`), `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` (`_OptimizedDashboardViewState.initState`), `lib/core/services/language_service.dart` (`LanguageService.setLanguage`)

Inventory IDs: INV-TOUR-001, INV-TOUR-002, INV-TOUR-003

### US-TOUR-002: Follow a tour on the real page
Status: Implemented

As a shop owner or employee, I want to be shown the real buttons one after the other, so that I know what each one does.

Acceptance criteria:
- Success: Given a tour starts, when a step is shown, then the page is dark except for a glowing frame around the button, a finger points at it, and a card explains it. The card shows the name of the tour, the number of the step and the progress.
- Success (move): Given a step, when I tap "Next" or the dark page, then the next step comes. The back arrow on the card shows the step before.
- Success (settings): Given a step about settings or the account menu, when it is reached, then the tour opens that page or menu itself and closes it again afterwards.
- Success (popups and drawers): See US-TOUR-008.
- Success (stop): Given a tour is running, when I tap "Skip", press Escape or use the Back button of the phone, then the tour ends. A page that the tour opened for its module stays open.
- Success (keyboard): Given a keyboard, when I press the right arrow, Enter or Space, then the next step comes. The left arrow goes back.
- Success (finish): Given the last step, when it is shown, then paper bits fall and the button is "Finish". Only this card has "Finish"; all others have "Next".
- Validation: Given a tour is running, when I tap or scroll the page below, then the page does not react.
- Errors: Given the button of a step cannot be found, then the step is explained in a card in the middle, without a frame.
- Empty states: Given an empty bill on a phone, then the steps for customer, total, payment and Print are explained in the middle, because these parts are not on the page yet.
- Permissions: Given a module I may not use, then its tour cannot be started.

Business rules:
- "Skip" is at the bottom left of the card, in one row with the back arrow and "Next". The last card has no "Skip"; Escape and the Back button of the phone still end the tour there.
- A tour does not offer the tour of another module at its end.
- A tour that is finished counts as seen. A tour that is stopped does not.
- Some steps are only for phones and some only for web, Windows and macOS.
- Some steps have a row of pictures that light up one after the other to show how things work.
- When the device asks for less motion, there are no moving effects and no paper bits.
- The tour "Suppliers" says to write the agency name, the supplier person and the phone number, and to search by agency or person (US-SUPP-003, US-SUPP-004).
- The tour "Purchase" has the step "Settings: Your Own Fields" about the custom fields in Purchase Settings (US-PROD-003).
- On web, Windows and macOS the tour "Purchase" also has the steps "Find A Purchase" (the search, US-PURC-017), "The Purchase Table" (the batch number with its expiry, sorting, opening and ticking rows, US-PURC-016, US-PURC-019, US-PURC-021) and "Your Own Table" (Columns and Compact, US-PURC-020). In a window narrower than 980 there is no table, so they are explained in the middle. Without purchases this is so for "The Purchase Table".
- On web, Windows and macOS the tours "Products", "Stock", "Invoices", "Customers", "Orders", "Quotations", "Purchase Return", "Suppliers", "Companies" and "Expenses" have a step "The Table". It explains what is special in that table, such as Net Sales, Pay, the three dots, or the oldest batch and "+1" in Stock, and in most of them sorting (US-CORE-017 to US-CORE-020 and the story of each list). When the table or its heading is not on the page, the step is explained in the middle.
- The tour "Invoices" has the step "Customer Is Back?". It points to the button that scans the barcode of a printed bill (US-BILL-049).
- The tour "Invoices" has the step "Cash Or UPI?", which points to the payment filter (US-BILL-054), and the step "Wrong Payment Type?", which explains in the middle how to correct the type in the bill details (US-BILL-053). The tour does not change a type.
- The steps about the report columns of Purchase, Stock and the bill, and about choosing a Business Report, mention the batch number (US-REPT-005).
- The texts are in English, Hindi and Marathi and follow the app language.

Source: `lib/features/app_tour/app_tour.dart` (`AppTour.start`, `_openModule`, `_finish`), `lib/features/app_tour/tour_player.dart` (`TourPlayer`, `_TourPlayerState._show`, `_goTo`, `_leavePage`, `_onKey`, `_TourCard`), `lib/features/app_tour/tour_finder.dart` (`TourFinder.locate`), `lib/features/app_tour/tour_scene.dart` (`TourFlow`, `TourConfetti`), `lib/features/app_tour/tour_models.dart` (`TourModule.stepsFor`), `lib/features/app_tour/tour_catalog.dart` (`TourCatalog`), `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` (`_tourPage`)

Inventory IDs: INV-TOUR-004, INV-TOUR-005, INV-TOUR-006, INV-TOUR-007, INV-TOUR-008, INV-TOUR-009, INV-TOUR-028, INV-TOUR-029, INV-TOUR-030

### US-TOUR-003: Start the tour of the open page
Status: Implemented

As a shop owner or employee, I want a help button for the open page, so that I get help for exactly that page.

Acceptance criteria:
- Success (phone, tabs): Given the Dashboard, Customers, Billing, Stock or Purchase tab, when I tap the three-dot menu and then "Show Tour Of This Page", then the menu closes and the tour of that tab starts.
- Success (phone, modules): Given a module opened from Quick Actions, when I tap "?" at the top, then the tour of that module starts.
- Success (account menu): Given Shop Details or Employees opened from the side menu on a phone, when I tap "?", then its tour starts.
- Success (web and desktop): Given any section, when I tap "?" in its heading, then its tour starts. My Profile and Change Password start the tour "Account & Settings".
- Validation: None in code. The help does not depend on the screen width.
- Errors: None in code.
- Empty states: None in code.
- Permissions: Same as the page.

Business rules:
- The button can be used as often as I like, also when the tour was seen.
- The button is a question mark in a circle.
- On a phone, the main screen has at the right end of its top bar: the modules button (Quick Actions) and the three-dot menu, in this order. It has no "?" there. A yellow dot comes before them when the network is weak or lost. On other pages the buttons of the page come first and "?" is last.
- "Show Tour Of This Page" is the last line of the three-dot menu. The menu opens taller when it has more than 4 lines, as on Billing, Stock and Purchase.
- On a phone these buttons at the right end are small icons without a box. The button at the left, such as the back arrow or the logo, keeps its box. On web, Windows and macOS all buttons have a box.
- Some other ways to open a module on a phone, for example Stock from a notification, give a page whose "?" explains only that page (US-TOUR-007), not the whole tour of the module.

Source: `lib/features/app_tour/app_tour.dart` (`TourHelpButton`, `TourPage`), `lib/common_widgets/app_top_bar.dart` (`AppTopBar._help`, `actionFace`), `lib/common_widgets/action_menu.dart` (`ActionMenu`), `lib/common_widgets/quick_actions_overlay.dart` (`buildQuickActionItems`), `lib/features/dashboard/presentation/pages/flyout_menu.dart` (`_FlyoutMenuState._navigateToPage`), `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` (`_buildCommonHeader`, `_buildHeaderMenu`, `_webPageTools`)

Inventory IDs: INV-TOUR-010, INV-TOUR-026

### US-TOUR-004: Choose a tour from the list
Status: Implemented

As a shop owner or employee, I want a list of all tours, so that I can watch any of them again.

Acceptance criteria:
- Success: Given the side menu, when I tap "App Tour" under the settings, then a page lists the tours with a short text, the number of steps, and how many I have seen, for example "3 / 20 Tours Seen".
- Success (start): Given the list, when I tap a tour, then the list closes, the page of that module opens and its tour starts.
- Success (seen): Given I finished a tour, when I open the list, then it has a check mark and "Seen".
- Validation: None in code.
- Errors: None in code.
- Empty states: Given I have seen no tour, then the progress is 0.
- Permissions: Given I am an employee, then only the tours of modules I may use are listed, with "Start Here", "Business Reports" and "Account & Settings".

Business rules:
- There are 20 tours, in this order: Start Here, Shop Details, Products, Purchase, Stock, Billing, Invoices, Customers, Dashboard, Orders, Quotations, Barcode, Purchase Return, Suppliers, Companies, Expenses, Business Reports, My GST, Employees, Account & Settings.
- The seen marks belong to the login and are saved on the device only. On another device they start at 0.

Source: `lib/features/app_tour/tour_hub_page.dart` (`TourHubPage`), `lib/features/app_tour/app_tour.dart` (`AppTour.tours`, `isSeen`, `load`), `lib/features/app_tour/tour_catalog.dart` (`TourCatalog.all`), `lib/features/dashboard/presentation/pages/flyout_menu.dart` (`_FlyoutMenuState._menuSections`)

Inventory IDs: INV-TOUR-011, INV-TOUR-012, INV-TOUR-013, INV-TOUR-014

### US-TOUR-005: Get a hint on the first visit of a module
Status: Implemented

As a new shop owner or employee, I want a small hint when I open a module for the first time, so that I can see its tour at the right moment.

Acceptance criteria:
- Success: Given I tapped "Start Tour" in the first question (US-TOUR-001), when I open a module whose tour I have not seen, then "New Here?" with the name of the module and "Show Me" appears at the top.
- Success (show): Given the hint, when I tap "Show Me", then the tour of that module starts.
- Success (close): Given the hint, when I tap X, wait 9 seconds or go to another module with a tour, then it disappears. The page can be used while the hint is shown.
- Validation: Given a hint for a module was shown once, then it is not shown for that module again.
- Errors: None in code.
- Empty states: None in code.
- Permissions: Given a module I may not use, then there is no hint for it.

Business rules:
- After "Later" there are no hints, also when a tour is started from the list or with "?" afterwards.
- No hint is shown while a tour is running.
- On a phone there is no hint on a module page whose "?" explains only that page (US-TOUR-003).

Source: `lib/features/app_tour/app_tour.dart` (`AppTour.visited`, `_hideOffer`, `TourPage`), `lib/features/app_tour/tour_welcome.dart` (`TourOffer`), `lib/features/dashboard/presentation/pages/optimized_dashboard_page.dart` (`_navigateToPage`)

Inventory IDs: INV-TOUR-015, INV-TOUR-016

### US-TOUR-006: Go on with the next tour
Status: Removed (2026-12-30)

The last card of a tour now has only "Finish" (US-TOUR-002). Another tour is started from the list (US-TOUR-004). The text below describes the app before that date.

As a new shop owner or employee, I want to go straight to the next tour, so that I learn the app step by step.

Acceptance criteria:
- Success: Given the last step of a tour, when I tap "Next: <name>", then this tour counts as seen, and the page and the tour of the next module open.
- Validation: None in code.
- Errors: None in code.
- Empty states: Given I have seen all other tours, then only "Done" is shown.
- Permissions: Given I am an employee, then only tours of modules I may use are offered.

Business rules:
- The next tour is the first unseen one after the present tour in the order of US-TOUR-004. After the last one it goes on from the beginning.
- A page that the last tour opened itself on a phone is closed first.

Source: `lib/features/app_tour/app_tour.dart` (the method for the next tour is no longer in the code), `lib/features/app_tour/tour_player.dart` (`_TourCard`)

Inventory IDs: INV-TOUR-017

### US-TOUR-007: Have an open popup, drawer or page explained
Status: Implemented

As a shop owner or employee, I want a "?" on every window, so that I understand each box and button where I use it.

Acceptance criteria:
- Success: Given an open popup, side drawer, bottom sheet or page, when I tap its "?", then its fields, switches, choices, lists and buttons are framed and explained one after the other. The first card introduces the window.
- Success (place): Given a window with a heading, then the "?" is in the heading, as a question mark in a circle. Given any other window, then a round "?" is beside or on it, in the first place where it covers no button.
- Success (long window): Given a window that is longer than the screen, when an item further down is explained, then the window scrolls to it.
- Success (question): Given a question such as "Delete?", when I tap "?", then the first card says that the app asks before it goes on.
- Validation: Given a list of choices of one field, or a window that only shows progress, then there is no "?".
- Errors: Given a field or button the app has no text for, then it is explained with a general sentence that has its name in it.
- Empty states: Given a page that is still loading, then the round "?" comes when there is something to explain.
- Permissions: Same as the window.

Business rules:
- It explains only. No button of the window is pressed.
- In the supplier form, "Agency Name" and "Supplier Person" have their own explanation (US-SUPP-003).
- The first card of every preview, also of a bill and on a phone, says that on a computer the buttons are at the top right (US-PRNT-015, US-REPT-004).
- It has no "Skip This Part", and no paper bits, and does not count as a seen tour.
- It also explains the parts that every page has, such as Back and Close.
- Lines of a list that look alike are explained once.
- A field that must be filled has "This box must be filled." added. Closing or going back is explained last.
- The round "?" is hidden while a tour is running. The main screen has its own help for each section instead: a "?" on web, Windows and macOS, and a line in the three-dot menu on a phone (US-TOUR-003).
- The texts are in English, Hindi and Marathi and follow the app language.

Source: `lib/features/app_tour/tour_badge.dart` (`TourBadgeObserver._fits`, `_look`, `_placeFor`), `lib/features/app_tour/app_tour.dart` (`AppTour.startPart`, `startRoute`, `TourPartButton`), `lib/features/app_tour/tour_reader.dart` (`TourReader.read`), `lib/features/app_tour/tour_guide.dart` (`TourGuide.read`), `lib/features/app_tour/tour_book.dart` (`TourBook`), `lib/features/app_tour/tour_words.dart` (`TourWords`), `lib/main.dart` (`MyApp`), `lib/common_widgets/app_form_sheet.dart` (`AppFormSheetHeader`), `lib/common_widgets/app_top_bar.dart` (`AppTopBar._help`), `lib/common_widgets/glass_bottom_sheet.dart`

Inventory IDs: INV-TOUR-018, INV-TOUR-019, INV-TOUR-020, INV-TOUR-021

### US-TOUR-008: See inside drawers during a module tour
Status: Implemented

As a shop owner or employee, I want the tour to open the drawers and popups of a page for me, so that I also learn what is inside them.

Acceptance criteria:
- Success: Given a step about a button that opens a drawer or popup, such as "Add Product", when I tap "Next", then the tour opens it, explains what is in it and closes it again. Then the next step comes.
- Success (skip a part): Given the tour is inside a drawer, when I tap "Skip This Part", then the drawer closes and the tour goes on with the next step.
- Success (back): Given the first card inside a drawer, when I tap the back arrow, then the drawer closes and the step before it is shown.
- Success (rest of the page): Given the last step of a page, when I tap "Next", then "Also On This Page" explains the buttons and boxes of the module that no step has shown yet. "Skip This Part" is there too.
- Validation: Given the button of the step is not on the page or opens nothing, then the tour goes on without a drawer. If it was the last step, the same card is shown again with "Finish".
- Errors: None in code.
- Empty states: Given an empty list, then the tour cannot open a line of it and goes on.
- Permissions: Same as the module.

Business rules:
- The tour presses only the buttons that are marked for it. None of them saves, sends, prints or makes a file, so no bill, stock or ledger entry changes.
- If a drawer is closed in another way while the tour is inside it, the tour ends.
- Inside a drawer the card has the name of the step and its own count.
- "Skip This Part" is above the row with "Skip" and "Next". The very last card of the tour does not have it.
- Drawers and "Also On This Page" leave out what every page has: the account logo and page title in the top bar, the modules button, the three-dot button, the bottom menu bar, Back, Close, and the arrows of a row of choices. The tour "Start Here" explains the menus in its own steps.
- The buttons "Compact" and "Columns" of every table, and "All Suppliers" and the search field of the purchase table, have their own explanation. So have "Pay" and "Collect" on a row, in all three languages. The explanation of "Batch" says that a batch can have its own number and expiry date. "Scan bill", "Bill code", "Open bill", "Payment type", "All payments" and "Change payment type" are explained too.
- "Also On This Page" is left out in the tours "Start Here" and "Account & Settings", in the part about the account menu, and when nothing of the module is left.

Source: `lib/features/app_tour/tour_player.dart` (`_TourPlayerState._openDrawer`, `_closeDrawer`, `_readRest`, `_restAfter`, `_forward`, `_backward`), `lib/features/app_tour/tour_guide.dart` (`TourGuide._isGeneral`), `lib/features/app_tour/tour_press.dart` (`TourPress`), `lib/features/app_tour/tour_models.dart` (`TourStep.opensWhen`), `lib/features/app_tour/tour_catalog.dart` (`TourCatalog`), `lib/features/app_tour/tour_book.dart` (`TourBook.words`)

Inventory IDs: INV-TOUR-022, INV-TOUR-023, INV-TOUR-024, INV-TOUR-025, INV-TOUR-027
