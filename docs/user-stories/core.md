# Shared parts of the app (CORE)

Coverage: partial. Only choosing the app font is described here. Light and dark mode, accent colours, language, app start, shared dialogs and fields, and the native platform code are not written yet.

### US-CORE-001: Choose the app font
Status: Implemented

As a shop owner or employee, I want to choose the font of the app, so that the screens are easy and pleasant for me to read.

Acceptance criteria:
- Success: Given the side menu, when I tap Theme, choose a font under "Font" and tap Apply, then the dialog closes, all open screens change to that font at once and "Theme set to <theme>" appears.
- Success (open work): Given I have typed something on a screen that is still open, when the font changes, then what I typed is still there.
- Success (sample): Given the Theme dialog, when I look at the fonts, then each name and the sample "₹1,250.00" are shown in their own font, and the chosen one is marked.
- Success (menu): Given a font other than Poppins is chosen, when I open the side menu, then the Theme row also shows the font name.
- Success (next start): Given I chose a font, when I start the app again on the same device, then it opens in that font.
- Success (cancel): Given I tapped another font in the dialog, when I tap Cancel, then the app keeps its current font.
- Validation: Given nothing was changed in the dialog, when I tap Apply, then the dialog closes and nothing changes.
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

Source: `lib/features/dashboard/presentation/pages/flyout_menu.dart` (`_FlyoutMenuState._showThemeDialog`, `_ThemeDialogState._buildFontChoices`, `_fontCard`, `_apply`), `lib/core/services/theme_service.dart` (`ThemeService.init`, `setFont`, `preferencesTrailing`), `lib/core/theme/app_font.dart` (`AppFont`, `AppTextStyle`), `lib/core/theme/app_theme.dart` (`AppTheme`), `lib/main.dart` (`main`)

Inventory IDs: INV-CORE-001, INV-CORE-002, INV-CORE-003, INV-CORE-004, INV-CORE-005
