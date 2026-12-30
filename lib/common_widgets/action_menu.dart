import 'package:flutter/material.dart';
import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/features/app_tour/tour_words.dart';

/// Three-dot Options menu. Tap opens a drawer that lists every enabled action.
///
/// Callbacks are unchanged: Expand, Download, Settings, Report Settings,
/// Language and Debug still run the same page/tab actions after the drawer closes.
class ActionMenu extends StatelessWidget {
  final VoidCallback? onSettingsTap;
  final VoidCallback? onReportSettingsTap;
  final VoidCallback? onLanguageTap;
  final VoidCallback? onBugReportTap;

  /// Shows the tour of the open tab.
  final VoidCallback? onHelpTap;
  final VoidCallback? onExpandTap;
  final VoidCallback? onDownloadTap;

  const ActionMenu({
    super.key,
    this.onSettingsTap,
    this.onReportSettingsTap,
    this.onLanguageTap,
    this.onBugReportTap,
    this.onHelpTap,
    this.onExpandTap,
    this.onDownloadTap,
  });

  List<_MenuEntry> _entries(BuildContext context, AppLocalizations localizations) {
    final entries = <_MenuEntry>[];
    if (onExpandTap != null) {
      entries.add(
        _MenuEntry(
          icon: Icons.open_in_full_rounded,
          color: AppColors.action(context),
          label: localizations.expandAction,
          onTap: onExpandTap!,
        ),
      );
    }
    if (onDownloadTap != null) {
      entries.add(
        _MenuEntry(
          icon: Icons.file_download_outlined,
          color: AppTheme.toneCyan,
          label: localizations.downloadAction,
          onTap: onDownloadTap!,
        ),
      );
    }
    if (onSettingsTap != null) {
      entries.add(
        _MenuEntry(
          icon: Icons.settings_outlined,
          color: AppColors.action(context),
          label: localizations.settings,
          onTap: onSettingsTap!,
        ),
      );
    }
    if (onReportSettingsTap != null) {
      entries.add(
        _MenuEntry(
          icon: Icons.view_column_rounded,
          color: AppTheme.toneBlue,
          label: localizations.reportSettings,
          onTap: onReportSettingsTap!,
        ),
      );
    }
    if (onLanguageTap != null) {
      entries.add(
        _MenuEntry(
          icon: Icons.language_rounded,
          color: AppTheme.toneAmber,
          label: localizations.language,
          onTap: onLanguageTap!,
        ),
      );
    }
    if (onBugReportTap != null) {
      entries.add(
        _MenuEntry(
          icon: Icons.bug_report_outlined,
          color: AppTheme.toneRose,
          label: localizations.reportIssue,
          onTap: onBugReportTap!,
        ),
      );
    }
    if (onHelpTap != null) {
      entries.add(
        _MenuEntry(
          icon: Icons.help_outline_rounded,
          color: AppColors.action(context),
          label: TourWords.help.of(LanguageService.instance.currentLanguage),
          onTap: onHelpTap!,
        ),
      );
    }
    return entries;
  }

  Future<void> _openOptionsDrawer(
    BuildContext context,
    AppLocalizations localizations,
    List<_MenuEntry> entries,
  ) async {
    final selected = await showAppFormSheet<_MenuEntry>(
      context: context,
      initialChildSize: entries.length > 4 ? 0.7 : 0.52,
      minChildSize: 0.36,
      maxChildSize: 0.78,
      builder: (sheetContext, controller) {
        return AppFormSheetScaffold(
          scrollController: controller,
          icon: Icons.more_vert_rounded,
          title: localizations.options,
          onClose: () => Navigator.pop(sheetContext),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final entry in entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => Navigator.pop(sheetContext, entry),
                      borderRadius: BorderRadius.circular(14),
                      child: Ink(
                        decoration: BoxDecoration(
                          color: AppColors.inputFill(context),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border(context)),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: entry.color.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  entry.icon,
                                  color: entry.color,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  entry.label,
                                  style: AppTextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primaryText(context),
                                    fontFamily: 'Poppins',
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: AppColors.mutedText(context),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
    selected?.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(
      LanguageService.instance.currentLanguage,
    );
    final entries = _entries(context, localizations);

    return Material(
      color: AppTheme.transparent,
      child: InkWell(
        onTap: entries.isEmpty
            ? null
            : () => _openOptionsDrawer(context, localizations, entries),
        borderRadius: BorderRadius.circular(12),
        child: AppTopBar.actionFace(context, icon: Icons.more_vert_rounded),
      ),
    );
  }
}

class _MenuEntry {
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  const _MenuEntry({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
  });
}
