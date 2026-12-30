import 'package:flutter/material.dart';

import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';

import 'app_notifications.dart';
import 'notification_settings.dart';
import 'package:c_billing/core/ui/app_motion.dart';

AppLocalizations get _loc =>
    AppLocalizations.of(LanguageService.instance.currentLanguage);

/// Order reminders and low stock alerts of this phone.
class NotificationSettingsPage extends StatefulWidget {
  const NotificationSettingsPage({super.key});

  @override
  State<NotificationSettingsPage> createState() =>
      _NotificationSettingsPageState();
}

class _NotificationSettingsPageState extends State<NotificationSettingsPage>
    with WidgetsBindingObserver {
  final _service = AppNotifications.instance;
  NotificationSettings? _settings;
  bool _allowed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back from the phone settings, where the permission may have changed.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final settings = await NotificationSettings.load();
    var allowed = false;
    try {
      allowed = await _service.isAllowed();
    } catch (e) {
      debugPrint('[NotificationSettingsPage] $e');
    }
    if (!mounted) return;
    setState(() {
      _settings = settings;
      _allowed = allowed;
    });
  }

  Future<void> _turnOn() async {
    final asked = Stopwatch()..start();
    final allowed = await _service.requestPermission();
    // An instant "no" means that the phone does not show its question any more,
    // so only the phone settings can turn notifications on.
    if (!allowed && asked.elapsedMilliseconds < 500) {
      await _service.openSettings();
    }
    if (mounted) setState(() => _allowed = allowed);
  }

  Future<void> _change(NotificationSettings settings) async {
    setState(() => _settings = settings);
    await _service.saveSettings(settings);
  }

  Future<void> _pickTime(NotificationSettings settings) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _timeOf(settings),
      builder: (context, child) => Theme(
        data: Theme.of(
          context,
        ).copyWith(colorScheme: AppColors.pickerScheme(context)),
        child: child!,
      ),
    );
    if (picked == null) return;
    await _change(
      settings.copyWith(reminderMinutes: picked.hour * 60 + picked.minute),
    );
  }

  static TimeOfDay _timeOf(NotificationSettings settings) => TimeOfDay(
    hour: settings.reminderMinutes ~/ 60,
    minute: settings.reminderMinutes % 60,
  );

  @override
  Widget build(BuildContext context) {
    final settings = _settings;
    return Scaffold(
      backgroundColor: AppColors.scaffold(context),
      body: Column(
        children: [
          AppTopBar(
            title: _loc.notifications,
            subtitle: _loc.notificationsSubtitle,
          ),
          Expanded(
            child: settings == null
                ? Center(
                    child: CircularProgressIndicator(
                      color: AppColors.action(context),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                    children: [
                      if (!_allowed) ...[
                        _OffBanner(onTurnOn: _turnOn),
                        const SizedBox(height: 14),
                      ],
                      if (_service.canRemindOrders) ...[
                        _orderCard(settings),
                        const SizedBox(height: 14),
                      ],
                      if (_service.canAlertStock) ...[
                        AppFormSectionCard(
                          title: _loc.stock,
                          children: [
                            _Row(
                              icon: Icons.inventory_2_outlined,
                              title: _loc.lowStockAlerts,
                              hint: _loc.lowStockAlertsHint,
                              value: settings.lowStock,
                              onChanged: (value) =>
                                  _change(settings.copyWith(lowStock: value)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (_allowed)
                        OutlinedButton.icon(
                          onPressed: _service.sendTest,
                          icon: const Icon(
                            Icons.notifications_active_outlined,
                            size: 18,
                          ),
                          label: Text(_loc.sendTestNotification),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.actionBright(context),
                            side: BorderSide(color: AppColors.border(context)),
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            textStyle: const AppTextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      const SizedBox(height: 12),
                      Text(
                        _loc.notificationsThisPhone,
                        textAlign: TextAlign.center,
                        style: _hintStyle(context),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _orderCard(NotificationSettings settings) {
    final enabled = settings.dayBefore || settings.sameDay;
    return AppFormSectionCard(
      title: _loc.orderReminders,
      children: [
        _Row(
          icon: Icons.event_outlined,
          title: _loc.remindDayBefore,
          hint: _loc.remindDayBeforeHint,
          value: settings.dayBefore,
          onChanged: (value) => _change(settings.copyWith(dayBefore: value)),
        ),
        Divider(height: 22, color: AppColors.border(context)),
        _Row(
          icon: Icons.today_outlined,
          title: _loc.remindSameDay,
          hint: _loc.remindSameDayHint,
          value: settings.sameDay,
          onChanged: (value) => _change(settings.copyWith(sameDay: value)),
        ),
        Divider(height: 22, color: AppColors.border(context)),
        Opacity(
          opacity: enabled ? 1 : 0.45,
          child: InkWell(
            onTap: enabled ? () => _pickTime(settings) : null,
            borderRadius: BorderRadius.circular(12),
            child: _Row(
              icon: Icons.schedule_rounded,
              title: _loc.reminderTime,
              hint: _loc.reminderTimeHint,
              trailing: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.softFill(context, 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _timeOf(settings).format(context),
                  style: AppTextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.actionBright(context),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

TextStyle _hintStyle(BuildContext context) => AppTextStyle(
  fontFamily: 'Poppins',
  fontSize: 11.5,
  height: 1.35,
  color: AppColors.mutedText(context),
);

TextStyle _titleStyle(BuildContext context) => AppTextStyle(
  fontFamily: 'Poppins',
  fontSize: 14,
  fontWeight: FontWeight.w600,
  color: AppColors.primaryText(context),
);

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    required this.hint,
    this.value = false,
    this.onChanged,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String hint;
  final bool value;
  final ValueChanged<bool>? onChanged;

  /// Shown in place of the switch.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppColors.softFill(context, 0.12),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, size: 19, color: AppColors.actionBright(context)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: _titleStyle(context)),
              const SizedBox(height: 2),
              Text(hint, style: _hintStyle(context)),
            ],
          ),
        ),
        const SizedBox(width: 10),
        trailing ?? Switch(value: value, onChanged: onChanged),
      ],
    );
    return trailing != null ? row : MergeSemantics(child: row);
  }
}

class _OffBanner extends StatelessWidget {
  const _OffBanner({required this.onTurnOn});

  final VoidCallback onTurnOn;

  @override
  Widget build(BuildContext context) {
    const tone = AppTheme.toneAmber;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: tone.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.notifications_off_outlined, color: tone, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_loc.notificationsOff, style: _titleStyle(context)),
                const SizedBox(height: 2),
                Text(_loc.notificationsOffHint, style: _hintStyle(context)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: onTurnOn,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.actionBright(context),
              textStyle: const AppTextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: Text(_loc.turnOn),
          ),
        ],
      ),
    );
  }
}

const _promptButton = AppTextStyle(
  fontFamily: 'Poppins',
  fontSize: 13.5,
  fontWeight: FontWeight.w700,
);

/// Explains the notifications once, before the system asks for permission.
Future<void> showNotificationPrompt(BuildContext context) async {
  await NotificationSettings.markAsked();
  if (!context.mounted) return;
  final accepted = await showAppDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: CircleAvatar(
        radius: 28,
        backgroundColor: AppColors.softFill(dialogContext, 0.12),
        child: Icon(
          Icons.notifications_active_outlined,
          size: 28,
          color: AppColors.actionBright(dialogContext),
        ),
      ),
      title: Text(
        _loc.notificationPromptTitle,
        textAlign: TextAlign.center,
        style: _titleStyle(dialogContext).copyWith(fontSize: 18),
      ),
      // Long translations and large phone fonts scroll.
      scrollable: true,
      content: Text(
        _loc.notificationPromptBody,
        textAlign: TextAlign.center,
        style: AppTextStyle(
          fontFamily: 'Poppins',
          fontSize: 13.5,
          height: 1.5,
          color: AppColors.secondaryText(dialogContext),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      actions: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.actionBright(dialogContext),
                  side: BorderSide(color: AppColors.border(dialogContext)),
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  textStyle: _promptButton,
                ),
                child: Text(_loc.notNow, textAlign: TextAlign.center),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.action(dialogContext),
                  foregroundColor: AppTheme.white,
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  textStyle: _promptButton,
                ),
                child: Text(_loc.turnOn, textAlign: TextAlign.center),
              ),
            ),
          ],
        ),
      ],
    ),
  );
  if (accepted == true) await AppNotifications.instance.requestPermission();
}
