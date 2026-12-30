import 'package:flutter/material.dart';

import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/services/theme_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/desktop_canvas.dart';
import 'package:c_billing/common_widgets/desktop_drawer_scope.dart';
import 'package:c_billing/core/ui/app_motion.dart';

typedef ThemeApply =
    Future<void> Function(
      ThemeMode mode,
      AppAccentPalette accent,
      Color? customPrimary,
      AppFont font,
    );

/// Theme drawer: live preview, light / dark / system, font and accent colour.
/// Choices are a draft until Apply theme. Feature: app-ui-font.
class ThemeSheet extends StatefulWidget {
  final ScrollController scrollController;
  final ThemeApply onApply;

  const ThemeSheet({
    super.key,
    required this.scrollController,
    required this.onApply,
  });

  @override
  State<ThemeSheet> createState() => _ThemeSheetState();
}

class _ThemeSheetState extends State<ThemeSheet> {
  late ThemeMode _draftMode;
  late AppAccentPalette _draftAccent;
  late Color _draftCustomPrimary;
  late AppFont _draftFont;
  bool _applying = false;

  @override
  void initState() {
    super.initState();
    final service = ThemeService.instance;
    _draftMode = service.themeMode;
    _draftAccent = service.accent;
    _draftCustomPrimary = service.customPrimary;
    _draftFont = service.font;
  }

  bool get _draftIsDark {
    if (_draftMode == ThemeMode.dark) return true;
    if (_draftMode == ThemeMode.light) return false;
    return WidgetsBinding.instance.platformDispatcher.platformBrightness ==
        Brightness.dark;
  }

  BrandAccent get _draftColors => BrandAccent.forPalette(
        _draftAccent,
        customPrimary: _draftCustomPrimary,
      );

  bool get _hasChanges {
    final service = ThemeService.instance;
    if (_draftMode != service.themeMode) return true;
    if (_draftAccent != service.accent) return true;
    if (_draftFont != service.font) return true;
    if (_draftAccent == AppAccentPalette.custom &&
        _draftCustomPrimary.toARGB32() != service.customPrimary.toARGB32()) {
      return true;
    }
    return false;
  }

  Future<void> _pickCustomColor() async {
    var temp = _draftCustomPrimary;
    final picked = await showAppDialog<Color>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Custom accent',
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w700,
            ),
          ),
          content: StatefulBuilder(
            builder: (context, setLocal) {
              final hsl = HSLColor.fromColor(temp);
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: temp,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: temp.withValues(alpha: 0.4),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Hue',
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                  Slider(
                    value: hsl.hue,
                    max: 360,
                    onChanged: (v) {
                      setLocal(() {
                        temp = hsl.withHue(v).toColor();
                      });
                    },
                  ),
                  Text(
                    'Saturation',
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                  Slider(
                    value: hsl.saturation,
                    onChanged: (v) {
                      setLocal(() {
                        temp = hsl.withSaturation(v).toColor();
                      });
                    },
                  ),
                  Text(
                    'Lightness',
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                  Slider(
                    value: hsl.lightness.clamp(0.12, 0.55),
                    min: 0.12,
                    max: 0.55,
                    onChanged: (v) {
                      setLocal(() {
                        temp = hsl.withLightness(v).toColor();
                      });
                    },
                  ),
                ],
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'Cancel',
                style: AppTextStyle(
                  color: AppColors.secondaryText(ctx),
                  fontFamily: 'Poppins',
                ),
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(temp),
              style: FilledButton.styleFrom(
                backgroundColor: temp,
                foregroundColor: AppTheme.white,
              ),
              child: const Text(
                'Use colour',
                style: AppTextStyle(fontFamily: 'Poppins'),
              ),
            ),
          ],
        );
      },
    );
    if (picked == null || !mounted) return;
    setState(() {
      _draftCustomPrimary = picked;
      _draftAccent = AppAccentPalette.custom;
    });
  }

  Future<void> _apply() async {
    if (_applying) return;
    if (_hasChanges) {
      setState(() => _applying = true);
      await widget.onApply(
        _draftMode,
        _draftAccent,
        _draftAccent == AppAccentPalette.custom ? _draftCustomPrimary : null,
        _draftFont,
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  /// Colour of selected controls: the draft accent, or the bright green the
  /// dark theme uses.
  Color _selectedColor(BuildContext context) => AppColors.isDark(context)
      ? AppTheme.darkActionBright
      : _draftColors.primary;

  @override
  Widget build(BuildContext context) {
    final locs = AppLocalizations(LanguageService.instance.currentLanguage);
    final selected = _selectedColor(context);

    return ColoredBox(
      color: AppColors.card(context),
      child: Column(
        children: [
          if (!DesktopCanvas.isDesktopPlatform) const GlassSheetHandle(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    locs.themeTitle,
                    style: AppTextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w800,
                      fontSize: 22,
                      color: AppColors.primaryText(context),
                    ),
                  ),
                ),
                DesktopDrawerHeader(
                  child: IconButton(
                  tooltip: locs.close,
                  onPressed: () => Navigator.of(context).pop(),
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.chipFill(context),
                    fixedSize: const Size(44, 44),
                  ),
                  icon: Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: AppColors.primaryText(context),
                  ),
                ),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              controller: widget.scrollController,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: RepaintBoundary(child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildPreview(locs),
                  const SizedBox(height: 14),
                  _buildModes(context, locs, selected),
                  const SizedBox(height: 14),
                  _sectionLabel(context, locs.fontLabel),
                  const SizedBox(height: 10),
                  _buildFonts(context, selected),
                  if (!_draftIsDark) ...[
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _sectionLabel(context, locs.themeAccentLabel),
                        ),
                        Text(
                          _draftAccent.label,
                          style: AppTextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: selected,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _buildSwatches(context),
                  ],
                ],
              )),
            ),
          ),
          _buildFooter(context, locs),
        ],
      ),
    );
  }

  Widget _sectionLabel(BuildContext context, String text) => Text(
    text,
    style: AppTextStyle(
      fontFamily: 'Poppins',
      fontWeight: FontWeight.w700,
      fontSize: 14,
      color: AppColors.primaryText(context),
    ),
  );

  /// A small billing card in the drafted mode, accent and font.
  Widget _buildPreview(AppLocalizations locs) {
    final colors = _draftColors;
    final dark = _draftIsDark;
    final text = dark ? AppTheme.darkTextPrimary : AppTheme.lightText;
    // Plain TextStyle: the preview must not follow the selected app font.
    TextStyle style(Color color, FontWeight weight) => TextStyle(
      fontFamily: _draftFont.family,
      fontFamilyFallback: [AppFont.poppins.family],
      fontSize: 15,
      fontWeight: weight,
      color: color,
    );
    Widget button(String label, Color background, Color foreground) =>
        Container(
          height: 40,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style(foreground, FontWeight.w700),
          ),
        );

    return ExcludeSemantics(
      child: Container(
        key: const ValueKey('themePreview'),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: dark ? AppTheme.darkCard : AppTheme.white,
          borderRadius: BorderRadius.circular(16),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: dark
                ? AppTheme.darkBorder
                : AppTheme.grey.withValues(alpha: 0.3),
          ),
        ),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              color: dark ? AppTheme.headerDarkStart : colors.primary,
              child: Text(
                locs.billing,
                style: style(AppTheme.white, FontWeight.w800),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          locs.themeSampleTotal,
                          style: style(text, FontWeight.w500),
                        ),
                      ),
                      Text('₹1,250.00', style: style(text, FontWeight.w800)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: button(
                          locs.saveBill,
                          dark ? AppTheme.darkAction : colors.primary,
                          AppTheme.white,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: button(
                          locs.add,
                          dark
                              ? AppTheme.darkActionBright.withValues(alpha: 0.16)
                              : colors.container,
                          dark ? AppTheme.darkActionBright : colors.primary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModes(
    BuildContext context,
    AppLocalizations locs,
    Color selectedColor,
  ) {
    final dark = AppColors.isDark(context);
    Widget segment(ThemeMode mode, String label) {
      final selected = _draftMode == mode;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: GestureDetector(
            key: ValueKey(mode),
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _draftMode = mode),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(vertical: 13),
              decoration: BoxDecoration(
                color: !selected
                    ? AppTheme.transparent
                    : dark
                    ? AppTheme.white.withValues(alpha: 0.10)
                    : AppTheme.white,
                borderRadius: BorderRadius.circular(11),
                boxShadow: selected && !dark
                    ? [
                        BoxShadow(
                          color: AppTheme.black.withValues(alpha: 0.12),
                          blurRadius: 5,
                          offset: const Offset(0, 1),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: selected
                      ? selectedColor
                      : AppColors.secondaryText(context),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: dark
            ? AppTheme.white.withValues(alpha: 0.06)
            : AppTheme.grey.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          segment(ThemeMode.light, locs.themeLight),
          segment(ThemeMode.dark, locs.themeDark),
          segment(ThemeMode.system, locs.themeSystem),
        ],
      ),
    );
  }

  /// Two per row, each written in its own font.
  Widget _buildFonts(BuildContext context, Color selectedColor) {
    const fonts = AppFont.values;
    return Column(
      children: [
        for (var i = 0; i < fonts.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _fontCard(context, fonts[i], selectedColor)),
              const SizedBox(width: 10),
              Expanded(
                child: i + 1 < fonts.length
                    ? _fontCard(context, fonts[i + 1], selectedColor)
                    : const SizedBox(),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _fontCard(BuildContext context, AppFont font, Color selectedColor) {
    final selected = _draftFont == font;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? selectedColor.withValues(alpha: 0.10)
            : AppTheme.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected
                ? selectedColor
                : AppTheme.grey.withValues(alpha: 0.35),
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey(font),
          onTap: () => setState(() => _draftFont = font),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Text(
              font.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              // Plain TextStyle: a sample must not follow the app font.
              style: TextStyle(
                fontFamily: font.family,
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.primaryText(context),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Four per row; the last one opens the custom colour picker.
  Widget _buildSwatches(BuildContext context) {
    final swatches = [
      for (final palette in AppAccentPaletteX.presets)
        _swatch(
          context,
          key: ValueKey(palette),
          label: palette.label,
          color: BrandAccent.forPalette(palette).primary,
          selected: _draftAccent == palette,
          onTap: () => setState(() => _draftAccent = palette),
        ),
      _swatch(
        context,
        key: const ValueKey(AppAccentPalette.custom),
        label: AppAccentPalette.custom.label,
        color: _draftAccent == AppAccentPalette.custom
            ? _draftCustomPrimary
            : null,
        selected: _draftAccent == AppAccentPalette.custom,
        onTap: _pickCustomColor,
      ),
    ];
    return Column(
      children: [
        for (var row = 0; row < swatches.length; row += 4)
          Padding(
            padding: EdgeInsets.only(top: row == 0 ? 0 : 4),
            child: Row(
              children: [
                for (final swatch in swatches.skip(row).take(4))
                  Expanded(child: Center(child: swatch)),
              ],
            ),
          ),
      ],
    );
  }

  /// [color] null = "add your own" (dashed circle with a plus).
  Widget _swatch(
    BuildContext context, {
    required Key key,
    required String label,
    required Color? color,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        key: key,
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 54,
          height: 54,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: selected && color != null ? color : AppTheme.transparent,
              width: 2,
            ),
          ),
          child: color == null
              ? CustomPaint(
                  painter: _DashedCircle(AppColors.mutedText(context)),
                  child: Icon(
                    Icons.add_rounded,
                    size: 22,
                    color: AppColors.primaryText(context),
                  ),
                )
              : DecoratedBox(
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                  child: selected
                      ? const Icon(
                          Icons.check_rounded,
                          size: 22,
                          color: AppTheme.white,
                        )
                      : null,
                ),
        ),
      ),
    );
  }

  Widget _buildFooter(BuildContext context, AppLocalizations locs) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    const padding = EdgeInsets.symmetric(horizontal: 8, vertical: 15);
    Widget label(String text) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const AppTextStyle(
        fontFamily: 'Poppins',
        fontWeight: FontWeight.w700,
        fontSize: 15,
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryText(context),
                side: BorderSide(color: AppTheme.grey.withValues(alpha: 0.6)),
                shape: shape,
                padding: padding,
              ),
              child: label(locs.cancel),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: FilledButton(
              onPressed: _applying ? null : _apply,
              style: FilledButton.styleFrom(
                backgroundColor: _draftIsDark
                    ? AppTheme.darkAction
                    : _draftColors.primary,
                foregroundColor: AppTheme.white,
                shape: shape,
                padding: padding,
              ),
              child: label(locs.themeApply),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedCircle extends CustomPainter {
  final Color color;

  const _DashedCircle(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    const dashes = 16;
    const step = 2 * 3.141592653589793 / dashes;
    final rect = (Offset.zero & size).deflate(1);
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(rect, i * step, step * 0.6, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DashedCircle old) => old.color != color;
}
