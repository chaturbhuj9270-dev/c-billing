# Shared parts of the app (CORE)

Coverage: partial. Only the Theme drawer (font, light or dark mode and accent colour) is described here. Language, app start, shared dialogs and fields, and the native platform code are not written yet.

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
- Success: Given Light in the Theme drawer, when I tap a colour and "Apply theme", then buttons and headers get that colour.
- Success (own colour): Given the last circle, when I tap it, set hue, saturation and lightness and tap "Use colour", then my own colour is chosen in the drawer.
- Success (cancel): Given I tapped another colour, when I tap Cancel or the close button, then the app keeps its colour.
- Validation: None in code. The lightness of an own colour can only be set between 12% and 55%.
- Errors: Given the saved colour is not known to the app, when the app starts, then Green is used.
- Empty states: Given no colour was ever chosen, when the app starts, then Green is used.
- Permissions: None in code.

Business rules:
- Colours: Green (default), Yellow, Maroon, Violet, Purple, Pink, Orange and Custom.
- The colours are hidden when dark is chosen, or when System is chosen and the device is dark.
- The choice is saved on the device only.
- The names of the colours, the window for an own colour and "Theme set to" are always in English (see Q-018).

Source: `lib/features/dashboard/presentation/widgets/theme_sheet.dart` (`_buildSwatches`, `_pickCustomColor`), `lib/core/theme/brand_accent.dart` (`AppAccentPalette`, `BrandAccent`), `lib/core/services/theme_service.dart` (`ThemeService.applyPreferences`)

Inventory IDs: INV-CORE-009, INV-CORE-010
