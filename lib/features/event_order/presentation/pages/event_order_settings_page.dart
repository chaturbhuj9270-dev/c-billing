import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/language_service.dart';
import '../../domain/entities/event_order.dart';
import 'event_order_custom_columns_page.dart';
import '../../data/services/event_order_format_settings.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/core/theme/app_theme.dart';

// Settings page for Event/Order list configuration
class EventOrderSettingsPage extends StatefulWidget {
  final OrderType? currentType;
  final Function(OrderType?) onTypeChanged;

  const EventOrderSettingsPage({
    super.key,
    required this.currentType,
    required this.onTypeChanged,
  });

  @override
  State<EventOrderSettingsPage> createState() => _EventOrderSettingsPageState();
}

class _EventOrderSettingsPageState extends State<EventOrderSettingsPage> {
  static const _prefsKey = 'event_order_show_event_mode';
  Color get _primaryColor => AppColors.action(context);
  static const _eventColor = AppTheme.purple;
  static const _salesColor = AppTheme.blue;

  bool _showEventMode = true;
  bool _isLoading = true;
  // Invoice / print format: 'pos' (thermal receipt) or 'normal' (A4 invoice)
  String _invoiceFormat = EventOrderFormatSettings.defaultFormat;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedMode = prefs.getBool(_prefsKey);
      final savedFormat = await EventOrderFormatSettings.getFormatType();

      setState(() {
        _invoiceFormat = savedFormat;
        // If we have a saved preference, use it Otherwise, infer from current type
        if (savedMode != null) {
          _showEventMode = savedMode;
        } else if (widget.currentType != null) {
          _showEventMode = widget.currentType == OrderType.event;
        }
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _showEventMode = widget.currentType == OrderType.event;
        _isLoading = false;
      });
    }
  }

  Future<void> _saveSettings(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsKey, value);
    } catch (e) {
      debugPrint('[EventOrderSettings] Error saving settings: $e');
    }
  }

  Future<void> _onFormatChanged(String value) async {
    if (value == _invoiceFormat) return;
    setState(() => _invoiceFormat = value);
    try {
      await EventOrderFormatSettings.setFormatType(value);
      if (mounted) {
        GlassyToast.show(
          context,
          AppLocalizations.of(
            LanguageService.instance.currentLanguage,
          ).settingsSaved,
        );
      }
    } catch (e) {
      debugPrint('[EventOrderSettings] Error saving invoice format: $e');
    }
  }

  void _onModeChanged(bool value) {
    setState(() => _showEventMode = value);
    _saveSettings(value);

    // Notify parent of type change
    final newType = value ? OrderType.event : OrderType.salesOrder;
    widget.onTypeChanged(newType);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold(context),
      body: Column(
        children: [
          AppTopBar(
            title: AppLocalizations.of(
              LanguageService.instance.currentLanguage,
            ).settings,
          ),
          Expanded(
            child: _isLoading
                ? Center(child: CircularProgressIndicator(color: _primaryColor))
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Section header
                        Padding(
                          padding: EdgeInsets.only(left: 4, bottom: 12),
                          child: Text(
                            AppLocalizations.of(
                              LanguageService.instance.currentLanguage,
                            ).displayMode,
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.mutedText(context),
                            ),
                          ),
                        ),
                        // Mode toggle card
                        Container(
                          decoration: BoxDecoration(
                            color: AppColors.card(context),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.black.withValues(alpha: 0.04),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              // Toggle row
                              Padding(
                                padding: const EdgeInsets.all(16),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: _showEventMode
                                              ? [
                                                  _eventColor,
                                                  _eventColor.withValues(
                                                    alpha: 0.7,
                                                  ),
                                                ]
                                              : [
                                                  _salesColor,
                                                  _salesColor.withValues(
                                                    alpha: 0.7,
                                                  ),
                                                ],
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Icon(
                                        _showEventMode
                                            ? Icons.celebration_rounded
                                            : Icons.shopping_bag_rounded,
                                        color: AppTheme.white,
                                        size: 22,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            AppLocalizations.of(
                                              LanguageService
                                                  .instance
                                                  .currentLanguage,
                                            ).showEvents,
                                            style: AppTextStyle(
                                              fontFamily: 'Poppins',
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.primaryText(context),
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            _showEventMode
                                                ? AppLocalizations.of(
                                                    LanguageService
                                                        .instance
                                                        .currentLanguage,
                                                  ).eventModeActive
                                                : AppLocalizations.of(
                                                    LanguageService
                                                        .instance
                                                        .currentLanguage,
                                                  ).orderModeActive,
                                            style: AppTextStyle(
                                              fontFamily: 'Poppins',
                                              fontSize: 12,
                                              color: AppColors.mutedText(context),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Switch.adaptive(
                                      value: _showEventMode,
                                      onChanged: _onModeChanged,
                                      activeThumbColor: _eventColor,
                                      inactiveThumbColor: _salesColor,
                                      inactiveTrackColor: _salesColor
                                          .withValues(alpha: 0.3),
                                    ),
                                  ],
                                ),
                              ),
                              // Divider
                              Divider(
                                height: 1,
                                color: AppColors.chipFill(context),
                              ),
                              // Mode description
                              Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildModeInfoRow(
                                      icon: Icons.celebration_rounded,
                                      color: _eventColor,
                                      title: AppLocalizations.of(
                                        LanguageService
                                            .instance
                                            .currentLanguage,
                                      ).eventModeTitle,
                                      description: AppLocalizations.of(
                                        LanguageService
                                            .instance
                                            .currentLanguage,
                                      ).eventModeDescription,
                                      isActive: _showEventMode,
                                    ),
                                    const SizedBox(height: 12),
                                    _buildModeInfoRow(
                                      icon: Icons.shopping_bag_rounded,
                                      color: _salesColor,
                                      title: AppLocalizations.of(
                                        LanguageService
                                            .instance
                                            .currentLanguage,
                                      ).orderModeTitle,
                                      description: AppLocalizations.of(
                                        LanguageService
                                            .instance
                                            .currentLanguage,
                                      ).orderModeDescription,
                                      isActive: !_showEventMode,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        // Additional info card
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: _primaryColor.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: _primaryColor.withValues(alpha: 0.2),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.info_outline_rounded,
                                color: AppColors.actionBright(context),
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppLocalizations.of(
                                        LanguageService
                                            .instance
                                            .currentLanguage,
                                      ).howItWorks,
                                      style: AppTextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.primaryText(context),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      AppLocalizations.of(
                                        LanguageService
                                            .instance
                                            .currentLanguage,
                                      ).settingsDescription,
                                      style: AppTextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 12,
                                        color: AppColors.secondaryText(context),
                                        height: 1.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        // Invoice format (POS printer / normal bill)
                        _buildInvoiceFormatSection(),
                        const SizedBox(height: 24),
                        // Custom Columns Section
                        Padding(
                          padding: const EdgeInsets.only(left: 4, bottom: 12),
                          child: Text(
                            AppLocalizations.of(
                              LanguageService.instance.currentLanguage,
                            ).customFields,
                            style: AppTextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.mutedText(context),
                            ),
                          ),
                        ),
                        // Custom columns navigation card
                        InkWell(
                          onTap: () {
                            showAppPage(
                              context,
                              const EventOrderCustomColumnsPage(),
                            );
                          },
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.card(context),
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.black.withValues(alpha: 0.04),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: _primaryColor.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    Icons.view_column_rounded,
                                    color: AppColors.actionBright(context),
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        AppLocalizations.of(
                                          LanguageService
                                              .instance
                                              .currentLanguage,
                                        ).customFields,
                                        style: AppTextStyle(
                                          fontFamily: 'Poppins',
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.primaryText(context),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        AppLocalizations.of(
                                          LanguageService
                                              .instance
                                              .currentLanguage,
                                        ).addCustomFieldsDesc,
                                        style: AppTextStyle(
                                          fontFamily: 'Poppins',
                                          fontSize: 12,
                                          color: AppColors.mutedText(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.arrow_forward_ios_rounded,
                                  color: AppTheme.grey400,
                                  size: 16,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildInvoiceFormatSection() {
    final l10n = AppLocalizations.of(LanguageService.instance.currentLanguage);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 12),
          child: Text(
            l10n.billType,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.mutedText(context),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.card(context),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: AppTheme.black.withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: _buildFormatOption(
                  title: l10n.posPrinter,
                  subtitle: l10n.thermalReceipt,
                  icon: Icons.print_rounded,
                  value: 'pos',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildFormatOption(
                  title: l10n.normalBill,
                  subtitle: l10n.pdfFormat,
                  icon: Icons.picture_as_pdf_rounded,
                  value: 'normal',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFormatOption({
    required String title,
    required String subtitle,
    required IconData icon,
    required String value,
  }) {
    final isSelected = _invoiceFormat == value;
    return GestureDetector(
      onTap: () => _onFormatChanged(value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected
              ? _primaryColor.withValues(alpha: 0.08)
              : AppColors.scaffold(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? _primaryColor : AppColors.border(context),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: isSelected ? AppColors.actionBright(context) : AppColors.mutedText(context),
              size: 28,
            ),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: isSelected
                    ? AppColors.actionBright(context)
                    : AppColors.primaryText(context),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 11,
                color: AppColors.mutedText(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModeInfoRow({
    required IconData icon,
    required Color color,
    required String title,
    required String description,
    required bool isActive,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isActive
            ? color.withValues(alpha: 0.1)
            : AppColors.scaffold(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isActive
              ? color.withValues(alpha: 0.3)
              : AppColors.border(context),
          width: isActive ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: isActive ? color : AppTheme.grey400, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isActive ? color : AppColors.mutedText(context),
                  ),
                ),
                Text(
                  description,
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    color: AppColors.mutedText(context),
                  ),
                ),
              ],
            ),
          ),
          if (isActive)
            Icon(Icons.check_circle_rounded, color: color, size: 20),
        ],
      ),
    );
  }
}
