import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:c_billing/common_widgets/app_tab_bar.dart';
import 'package:c_billing/common_widgets/app_top_bar.dart';
import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:c_billing/core/localization/app_localizations.dart';
import 'package:c_billing/core/services/language_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/glassy_toast.dart';
import 'package:c_billing/features/customer/data/services/customer_pending_report_service.dart';
import 'package:c_billing/features/customer/data/services/whatsapp_reminder_service.dart';
import 'package:c_billing/features/shop/data/repositories/shop_repository.dart';

AppLocalizations get _loc =>
    AppLocalizations.of(LanguageService.instance.currentLanguage);

String _money(double amount) =>
    '₹${CustomerPendingReportService.formatAmountGrouped(amount)}';

String _date(DateTime at) => CustomerPendingReportService.formatDate(at);

TextStyle _style(
  BuildContext context,
  double size, {
  FontWeight weight = FontWeight.w400,
  Color? color,
}) => AppTextStyle(
  fontFamily: 'Poppins',
  fontSize: size,
  fontWeight: weight,
  height: 1.35,
  color: color ?? AppColors.primaryText(context),
);

TextStyle _title(BuildContext context) =>
    _style(context, 14, weight: FontWeight.w600);

TextStyle _hint(BuildContext context) =>
    _style(context, 11.5, color: AppColors.mutedText(context));

/// A customer who owes money, from a row of the Customers page.
class _Debtor {
  _Debtor(Map<String, dynamic> row)
    : id = '${row['serverId'] ?? ''}',
      name = '${row['firstName'] ?? ''} ${row['lastName'] ?? ''}'.trim(),
      contact = '${row['contact'] ?? ''}'.trim(),
      mobile = WhatsAppReminderService.mobile('${row['contact'] ?? ''}'),
      amount = (row['currentPendingAmount'] as num?)?.toDouble() ?? 0,
      synced = row['isSynced'] == true && '${row['serverId'] ?? ''}'.isNotEmpty;

  final String id;
  final String name;
  final String contact;
  final String mobile;
  final double amount;
  final bool synced;

  bool get canSend => synced && mobile.isNotEmpty;

  bool matches(String query) =>
      name.toLowerCase().contains(query) || contact.contains(query);
}

/// Sends pending-amount reminders on WhatsApp, now or on a schedule.
class WhatsAppRemindersPage extends StatefulWidget {
  const WhatsAppRemindersPage({
    super.key,
    required this.customers,
    this.service,
    this.loadShop,
  });

  /// Rows of the Customers page as they are at the moment of the call.
  final List<Map<String, dynamic>> Function() customers;
  final WhatsAppReminderService? service;

  /// Shop name and phone for the message preview.
  final Future<(String, String)> Function()? loadShop;

  @override
  State<WhatsAppRemindersPage> createState() => _WhatsAppRemindersPageState();
}

class _WhatsAppRemindersPageState extends State<WhatsAppRemindersPage>
    with SingleTickerProviderStateMixin {
  late final _service = widget.service ?? WhatsAppReminderService();
  late final _tabs = TabController(length: 2, vsync: this);
  final _selected = <String>{};
  List<_Debtor> _debtors = [];
  String _query = '';
  ReminderStatus? _status;
  ReminderProblem? _problem;
  bool _loading = true;
  bool _busy = false;
  (String, String)? _shop;

  @override
  void initState() {
    super.initState();
    _tabs.addListener(_onTab);
    _readCustomers();
    _load();
    _loadShop();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _onTab() {
    if (mounted) setState(() {});
  }

  void _readCustomers() {
    _debtors =
        [
            for (final row in widget.customers()) _Debtor(row),
          ].where((d) => d.amount > 0.009).toList()
          ..sort((a, b) => b.amount.compareTo(a.amount));
    final possible = {
      for (final d in _debtors)
        if (d.canSend) d.id,
    };
    _selected.retainAll(possible);
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    ReminderStatus? status;
    ReminderProblem? problem;
    try {
      status = await _service.status();
    } on ReminderException catch (e) {
      problem = e.problem;
    } catch (e) {
      debugPrint('[WhatsAppReminders] $e');
      problem = ReminderProblem.other;
    }
    if (!mounted) return;
    setState(() {
      _status = status ?? _status;
      _problem = problem;
      _loading = false;
      _readCustomers();
    });
  }

  Future<void> _loadShop() async {
    try {
      final shop = await (widget.loadShop ?? _shopDetails)();
      if (mounted) setState(() => _shop = shop);
    } catch (e) {
      debugPrint('[WhatsAppReminders] shop: $e');
    }
  }

  static Future<(String, String)> _shopDetails() async {
    final shop = await ShopRepository().getShopDetails();
    return (shop.shopName.trim(), shop.phone.trim());
  }

  bool _agreed(_Debtor d) =>
      d.mobile.isNotEmpty && _status?.agreed[d.id] == d.mobile;

  List<_Debtor> get _chosen =>
      _debtors.where((d) => _selected.contains(d.id)).toList();

  // ━━━ ACTIONS ━━━

  void _toggle(_Debtor d) {
    setState(() {
      if (_selected.remove(d.id)) return;
      if (_selected.length < WhatsAppReminderService.maxPerSend) {
        _selected.add(d.id);
      }
    });
  }

  void _toggleAll(List<_Debtor> shown) {
    setState(() {
      if (shown.every((d) => _selected.contains(d.id))) {
        _selected.removeAll(shown.map((d) => d.id));
        return;
      }
      for (final d in shown) {
        if (_selected.length >= WhatsAppReminderService.maxPerSend) break;
        _selected.add(d.id);
      }
    });
  }

  /// Runs [action] once at a time and shows why it did not work.
  Future<T?> _run<T>(
    Future<T> Function() action, {
    bool sending = false,
  }) async {
    if (_busy) return null;
    setState(() => _busy = true);
    try {
      return await action();
    } on ReminderException catch (e) {
      if (mounted) _showProblem(e.problem, sending: sending);
    } catch (e) {
      debugPrint('[WhatsAppReminders] $e');
      if (mounted) _showProblem(ReminderProblem.other, sending: sending);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    return null;
  }

  void _showProblem(ReminderProblem problem, {required bool sending}) {
    final text = switch (problem) {
      ReminderProblem.notStarted => _loc.waNotStarted,
      ReminderProblem.noInternet => _loc.waNoInternet,
      ReminderProblem.noAccess => _loc.waNoAccess,
      ReminderProblem.outsideHours => _loc.waOutsideHours,
      ReminderProblem.shopDetails => _loc.waShopDetails,
      ReminderProblem.noAnswer || ReminderProblem.other =>
        sending ? _loc.waUnknownResult : _loc.waSaveFailed,
    };
    GlassyToast.show(
      context,
      text,
      isError: true,
      duration: const Duration(seconds: 6),
    );
  }

  Future<void> _confirmAndSend() async {
    final chosen = _chosen;
    if (chosen.isEmpty || _busy) return;
    final agree = [
      for (final d in chosen)
        if (!_agreed(d)) d.id,
    ];
    final confirmed = await showAppFormSheet<bool>(
      context: context,
      builder: (context, controller) => _ConfirmSheet(
        chosen: chosen,
        toAgree: agree.length,
        shop: _shop,
        controller: controller,
      ),
    );
    if (confirmed != true || !mounted) return;

    if (agree.isNotEmpty) {
      final agreed = await _run(() => _service.save(agree: agree));
      if (agreed == null || !mounted) return;
      setState(() => _status = _status?.withAgreed(agreed));
    }
    final result = await _run(
      () => _service.send(
        {for (final d in chosen) d.id: d.amount},
        language: WhatsAppReminderService.languageCode(
          LanguageService.instance.currentLanguage,
        ),
      ),
      sending: true,
    );
    if (!mounted) return;
    if (result != null) {
      setState(_selected.clear);
      if (result.reasons.isEmpty) {
        GlassyToast.show(context, _loc.waResultSent(result.sent));
      } else {
        unawaited(_showResult(result, {for (final d in chosen) d.id: d.name}));
      }
    }
    await _load();
  }

  Future<void> _showResult(ReminderResult result, Map<String, String> names) {
    final byReason = <String, List<String>>{};
    for (final e in result.reasons.entries) {
      (byReason[_reasonText(e.value)] ??= []).add(names[e.key] ?? '');
    }
    return showAppFormSheet<void>(
      context: context,
      initialChildSize: 0.6,
      builder: (sheetContext, controller) => AppFormSheetScaffold(
        icon: Icons.chat_outlined,
        title: result.sent == 0
            ? _loc.waResultNone
            : _loc.waResultSent(result.sent),
        scrollController: controller,
        body: AppFormSectionCard(
          title: _loc.waResultTitle,
          children: [
            for (final (i, e) in byReason.entries.indexed) ...[
              if (i > 0)
                Divider(height: 22, color: AppColors.border(sheetContext)),
              Text('${e.key} (${e.value.length})', style: _title(sheetContext)),
              const SizedBox(height: 2),
              Text(e.value.join(', '), style: _hint(sheetContext)),
            ],
          ],
        ),
      ),
    );
  }

  static String _reasonText(String reason) => switch (reason) {
    'not_synced' => _loc.waReasonNotSynced,
    'no_phone' => _loc.waNoMobile,
    'no_agreement' => _loc.waNeedsAgreement,
    'nothing_due' => _loc.waReasonNothingDue,
    'below_minimum' => _loc.waReasonMinimum,
    'stopped' => _loc.waReasonStopped,
    'already_today' => _loc.waReasonToday,
    'month_limit' => _loc.waReasonMonthLimit,
    'day_limit' => _loc.waReasonDayLimit,
    'failed' => _loc.waReasonFailed,
    _ => _loc.waReasonService,
  };

  Future<void> _saveAgreement() async {
    final agree = [
      for (final d in _chosen)
        if (!_agreed(d)) d.id,
    ];
    if (agree.isEmpty || _busy) return;
    final confirmed = await _ask(
      icon: Icons.verified_user_outlined,
      title: _loc.waSaveAgreement,
      body:
          '${_loc.waAgreementCheck(agree.length)}.\n\n${_loc.waAgreementRule}',
      action: _loc.waSaveAgreement,
    );
    if (confirmed) await _changeAgreement(agree: agree);
  }

  Future<void> _removeAgreement(_Debtor d) async {
    if (_busy) return;
    final confirmed = await _ask(
      icon: Icons.notifications_off_outlined,
      title: _loc.waStopFor(d.name),
      body: _loc.waStopForHint,
      action: _loc.waStop,
    );
    if (confirmed) await _changeAgreement(disagree: [d.id]);
  }

  Future<void> _changeAgreement({
    List<String> agree = const [],
    List<String> disagree = const [],
  }) async {
    final agreed = await _run(
      () => _service.save(agree: agree, disagree: disagree),
    );
    if (agreed == null || !mounted) return;
    setState(() {
      _status = _status?.withAgreed(agreed);
      _selected.removeAll(disagree);
    });
    GlassyToast.show(context, _loc.waSaved);
  }

  Future<bool> _ask({
    required IconData icon,
    required String title,
    required String body,
    required String action,
  }) async {
    final answer = await showAppFormSheet<bool>(
      context: context,
      initialChildSize: 0.45,
      minChildSize: 0.3,
      builder: (sheetContext, controller) => AppFormSheetScaffold(
        icon: icon,
        title: title,
        scrollController: controller,
        body: Text(body, style: _style(sheetContext, 13.5)),
        footer: AppFormSheetFooter(
          cancelLabel: _loc.cancel,
          onCancel: () => Navigator.of(sheetContext).pop(false),
          primaryLabel: action,
          primaryIcon: icon,
          onPrimary: () => Navigator.of(sheetContext).pop(true),
        ),
      ),
    );
    return answer == true && mounted;
  }

  Future<void> _editSchedule() async {
    if (_busy) return;
    final current =
        _status?.schedule ??
        ReminderSchedule(
          language: WhatsAppReminderService.languageCode(
            LanguageService.instance.currentLanguage,
          ),
        );
    final edited = await showAppFormSheet<ReminderSchedule>(
      context: context,
      initialChildSize: 0.85,
      builder: (context, controller) =>
          _ScheduleSheet(schedule: current, controller: controller),
    );
    if (edited != null && mounted) await _saveSchedule(edited);
  }

  Future<void> _saveSchedule(ReminderSchedule schedule) async {
    final saved = await _run(() => _service.save(schedule: schedule));
    if (saved == null || !mounted) return;
    GlassyToast.show(context, _loc.waSaved);
    await _load();
  }

  // ━━━ PAGE ━━━

  @override
  Widget build(BuildContext context) {
    final status = _status;
    return Scaffold(
      backgroundColor: AppColors.scaffold(context),
      body: Column(
        children: [
          AppTopBar(
            title: _loc.waReminders,
            subtitle: status == null
                ? _loc.waRemindersHint
                : _loc.waLeftThisMonth(status.left),
          ),
          if (status != null) ...[
            const SizedBox(height: 6),
            _centered(
              AppTabBar(
                controller: _tabs,
                tabs: [
                  Tab(height: 38, text: _loc.customers),
                  Tab(height: 38, text: _loc.waHistory),
                ],
              ),
            ),
          ],
          Expanded(
            child: status == null
                ? _withoutStatus()
                : RefreshIndicator(
                    onRefresh: _load,
                    child: _centered(
                      _tabs.index == 0
                          ? _customersTab(status)
                          : _history(status),
                    ),
                  ),
          ),
        ],
      ),
      bottomNavigationBar:
          status != null && _tabs.index == 0 && _selected.isNotEmpty
          ? _bottomBar(status)
          : null,
    );
  }

  static Widget _centered(Widget child) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 860),
      child: child,
    ),
  );

  Widget _withoutStatus() {
    final problem = _problem;
    if (_loading || problem == null) {
      return Center(
        child: CircularProgressIndicator(color: AppColors.action(context)),
      );
    }
    final (icon, title, hint) = switch (problem) {
      ReminderProblem.notStarted => (
        Icons.schedule_rounded,
        _loc.waNotStarted,
        _loc.waNotStartedHint,
      ),
      ReminderProblem.noInternet => (
        Icons.wifi_off_rounded,
        _loc.waNoInternet,
        _loc.waNoInternetHint,
      ),
      ReminderProblem.noAccess => (
        Icons.lock_outline_rounded,
        _loc.waNoAccess,
        _loc.waNoAccessHint,
      ),
      _ => (Icons.cloud_off_rounded, _loc.waLoadFailed, _loc.waLoadFailedHint),
    };
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: RepaintBoundary(child: Column(
          children: [
            Icon(icon, size: 44, color: AppColors.mutedText(context)),
            const SizedBox(height: 14),
            Text(title, textAlign: TextAlign.center, style: _title(context)),
            const SizedBox(height: 6),
            Text(hint, textAlign: TextAlign.center, style: _hint(context)),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: _load, child: Text(_loc.retry)),
          ],
        )),
      ),
    );
  }

  Widget _customersTab(ReminderStatus status) {
    final query = _query.trim().toLowerCase();
    final shown = _debtors.where((d) => d.matches(query)).toList();
    final possible = shown.where((d) => d.canSend).toList();
    final header = [
      if (!status.ready) ...[
        _Banner(
          title: status.paused ? _loc.waPaused : _loc.waNotStarted,
          hint: status.paused ? _loc.waPausedHint : _loc.waNotStartedHint,
        ),
        const SizedBox(height: 12),
      ],
      if (status.isOwner) ...[
        _scheduleCard(status),
        const SizedBox(height: 12),
      ],
      TextField(
        onChanged: (value) => setState(() => _query = value),
        style: _style(context, 13.5),
        decoration: InputDecoration(
          hintText: _loc.waSearch,
          prefixIcon: const Icon(Icons.search_rounded, size: 20),
          isDense: true,
        ),
      ),
      if (possible.isNotEmpty)
        Row(
          children: [
            Expanded(
              child: Text(
                _loc.waSelected(_selected.length),
                style: _hint(context),
              ),
            ),
            TextButton(
              onPressed: _busy ? null : () => _toggleAll(possible),
              child: Text(
                possible.every((d) => _selected.contains(d.id))
                    ? _loc.clear
                    : _loc.selectAll,
              ),
            ),
          ],
        )
      else
        const SizedBox(height: 12),
      if (shown.isEmpty)
        _Empty(_debtors.isEmpty ? _loc.waNobody : _loc.noResultsFound),
    ];
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: shown.length + 1,
      itemBuilder: (context, i) => i == 0
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: header,
            )
          : _tile(shown[i - 1]),
    );
  }

  Widget _scheduleCard(ReminderStatus status) {
    final schedule = status.schedule;
    final lastRunAt = status.lastRunAt;
    return AppFormSectionCard(
      children: [
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: _editSchedule,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_loc.waSchedule, style: _title(context)),
                    const SizedBox(height: 2),
                    Text(
                      schedule != null && schedule.enabled
                          ? _summary(schedule)
                          : _loc.waScheduleOff,
                      style: _hint(context),
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              onPressed: _editSchedule,
              tooltip: _loc.waSchedule,
              icon: Icon(
                Icons.tune_rounded,
                size: 20,
                color: AppColors.actionBright(context),
              ),
            ),
            Switch(
              value: schedule?.enabled ?? false,
              onChanged: _busy
                  ? null
                  : (on) => on
                        ? _editSchedule()
                        : _saveSchedule(schedule!.copyWith(enabled: false)),
            ),
          ],
        ),
        if (lastRunAt != null) ...[
          const SizedBox(height: 6),
          Text(
            _loc.waLastRun(
              _date(lastRunAt),
              status.lastSent,
              status.lastNotSent,
            ),
            style: _hint(context),
          ),
        ],
      ],
    );
  }

  String _summary(ReminderSchedule s) => [
    if (s.weekly)
      '${_loc.waWeekly}, ${_loc.waWeekdays[(s.day - 1).clamp(0, 6)]}'
    else
      '${_loc.waMonthly}, ${_loc.waDate} ${s.day}',
    TimeOfDay(hour: s.hour, minute: 0).format(context),
    if (s.minAmount > 0) '≥\u00A0${_money(s.minAmount)}',
  ].join(' · ');

  Widget _tile(_Debtor d) {
    final agreed = _agreed(d);
    final selected = _selected.contains(d.id);
    final note = d.mobile.isEmpty
        ? _loc.waNoMobile
        : !d.synced
        ? _loc.waNotSynced
        : agreed
        ? _loc.waAgreed
        : _loc.waNeedsAgreement;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected
            ? AppColors.softFill(context, 0.12)
            : AppColors.card(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected
                ? AppColors.action(context)
                : AppColors.border(context),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: d.canSend && !_busy ? () => _toggle(d) : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
            child: Row(
              children: [
                Checkbox(
                  value: selected,
                  onChanged: d.canSend && !_busy ? (_) => _toggle(d) : null,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        d.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _title(context),
                      ),
                      Text(
                        d.contact.isEmpty ? note : '${d.contact} · $note',
                        style: _hint(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _money(d.amount),
                  style: _style(context, 14, weight: FontWeight.w700),
                ),
                if (agreed)
                  IconButton(
                    onPressed: _busy ? null : () => _removeAgreement(d),
                    tooltip: _loc.waStop,
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.notifications_off_outlined,
                      size: 18,
                      color: AppColors.mutedText(context),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _history(ReminderStatus status) {
    if (status.history.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [_Empty(_loc.waNoHistory)],
      );
    }
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: status.history.length,
      separatorBuilder: (context, _) =>
          Divider(height: 18, color: AppColors.border(context)),
      itemBuilder: (context, i) {
        final m = status.history[i];
        final (text, color) = switch (m.status) {
          'read' => (_loc.waStatusRead, AppColors.actionBright(context)),
          'delivered' => (
            _loc.waStatusDelivered,
            AppColors.actionBright(context),
          ),
          'failed' => (_loc.waStatusFailed, AppTheme.toneRose),
          'sending' => (_loc.waStatusSending, AppColors.mutedText(context)),
          'accepted' ||
          'sent' => (_loc.waStatusSent, AppColors.secondaryText(context)),
          _ => (_loc.waStatusUnknown, AppTheme.toneAmber),
        };
        final time = TimeOfDay.fromDateTime(m.at).format(context);
        return Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(m.name, style: _title(context)),
                  Text('${_date(m.at)}, $time', style: _hint(context)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(_money(m.amount), style: _title(context)),
                Text(
                  text,
                  style: _style(
                    context,
                    11.5,
                    weight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _bottomBar(ReminderStatus status) {
    final chosen = _chosen;
    final total = chosen.fold<double>(0, (sum, d) => sum + d.amount);
    final canSend = status.ready && status.left > 0 && !_busy;
    return Material(
      color: AppColors.card(context),
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: _BarLimit(
            child: Row(
              children: [
                if (chosen.any((d) => !_agreed(d))) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _busy ? null : _saveAgreement,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      child: Text(
                        _loc.waSaveAgreement,
                        textAlign: TextAlign.center,
                        style: _style(context, 12, weight: FontWeight.w600),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: canSend ? _confirmAndSend : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.action(context),
                      foregroundColor: AppTheme.white,
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.2),
                          )
                        : Text(
                            '${_loc.waSendTo(chosen.length)} · ${_money(total)}',
                            textAlign: TextAlign.center,
                            style: const AppTextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Keeps the bottom bar as wide as the list on large screens.
class _BarLimit extends StatelessWidget {
  const _BarLimit({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 828),
      child: child,
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 40),
    child: Text(text, textAlign: TextAlign.center, style: _hint(context)),
  );
}

class _Banner extends StatelessWidget {
  const _Banner({required this.title, required this.hint});
  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) {
    const tone = AppTheme.toneAmber;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tone.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, color: tone, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: _title(context)),
                const SizedBox(height: 2),
                Text(hint, style: _hint(context)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Last question before money is spent and messages go out.
class _ConfirmSheet extends StatefulWidget {
  const _ConfirmSheet({
    required this.chosen,
    required this.toAgree,
    required this.shop,
    required this.controller,
  });

  final List<_Debtor> chosen;

  /// How many of [chosen] have no saved agreement yet.
  final int toAgree;
  final (String, String)? shop;
  final ScrollController controller;

  @override
  State<_ConfirmSheet> createState() => _ConfirmSheetState();
}

class _ConfirmSheetState extends State<_ConfirmSheet> {
  late bool _agreed = widget.toAgree == 0;

  @override
  Widget build(BuildContext context) {
    final first = widget.chosen.first;
    final total = widget.chosen.fold<double>(0, (sum, d) => sum + d.amount);
    final shop = widget.shop;
    return AppFormSheetScaffold(
      icon: Icons.chat_outlined,
      title: _loc.waConfirmTitle(widget.chosen.length),
      subtitle: _loc.waConfirmTotal(_money(total)),
      scrollController: widget.controller,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (shop != null) ...[
            AppFormSectionCard(
              title: _loc.waMessageText,
              children: [
                Text(
                  _loc.waMessagePreview(
                    first.name,
                    shop.$1,
                    CustomerPendingReportService.formatAmountGrouped(
                      first.amount,
                    ),
                    _date(DateTime.now()),
                    shop.$2,
                  ),
                  style: _style(context, 13),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          if (widget.toAgree > 0) ...[
            AppFormSectionCard(
              children: [
                Material(
                  type: MaterialType.transparency,
                  child: CheckboxListTile(
                    value: _agreed,
                    onChanged: (value) =>
                        setState(() => _agreed = value ?? false),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      _loc.waAgreementCheck(widget.toAgree),
                      style: _style(context, 13, weight: FontWeight.w600),
                    ),
                  ),
                ),
                Text(_loc.waAgreementRule, style: _hint(context)),
              ],
            ),
            const SizedBox(height: 12),
          ],
          Text(_loc.waConfirmNote, style: _hint(context)),
        ],
      ),
      footer: AppFormSheetFooter(
        cancelLabel: _loc.cancel,
        onCancel: () => Navigator.of(context).pop(false),
        primaryLabel: _loc.waSendTo(widget.chosen.length),
        primaryIcon: Icons.send_rounded,
        onPrimary: _agreed ? () => Navigator.of(context).pop(true) : null,
      ),
    );
  }
}

class _ScheduleSheet extends StatefulWidget {
  const _ScheduleSheet({required this.schedule, required this.controller});

  final ReminderSchedule schedule;
  final ScrollController controller;

  @override
  State<_ScheduleSheet> createState() => _ScheduleSheetState();
}

class _ScheduleSheetState extends State<_ScheduleSheet> {
  late ReminderSchedule _schedule = widget.schedule;
  late final _minimum = TextEditingController(
    text: _schedule.minAmount > 0
        ? CustomerPendingReportService.formatAmount(_schedule.minAmount)
        : '',
  );

  @override
  void dispose() {
    _minimum.dispose();
    super.dispose();
  }

  void _set(ReminderSchedule schedule) => setState(() => _schedule = schedule);

  void _save() => Navigator.of(context).pop(
    _schedule.copyWith(
      enabled: true,
      minAmount: double.tryParse(_minimum.text.trim()) ?? 0,
    ),
  );

  Widget _chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
    label: Text(label),
    selected: selected,
    showCheckmark: false,
    selectedColor: AppColors.selectedFill(context),
    backgroundColor: AppColors.chipFill(context),
    side: BorderSide(color: AppColors.border(context)),
    labelStyle: _style(
      context,
      12.5,
      weight: FontWeight.w600,
      color: selected ? AppColors.selectedOnFill(context) : null,
    ),
    onSelected: (_) => onTap(),
  );

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Text(text, style: _title(context)),
  );

  @override
  Widget build(BuildContext context) {
    final s = _schedule;
    return AppFormSheetScaffold(
      icon: Icons.schedule_send_outlined,
      title: _loc.waSchedule,
      scrollController: widget.controller,
      body: AppFormSectionCard(
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              _chip(
                _loc.waWeekly,
                s.weekly,
                () => _set(s.weekly ? s : s.copyWith(weekly: true, day: 1)),
              ),
              _chip(
                _loc.waMonthly,
                !s.weekly,
                () => _set(s.weekly ? s.copyWith(weekly: false, day: 1) : s),
              ),
            ],
          ),
          _label(s.weekly ? _loc.waDay : _loc.waDate),
          DropdownButtonFormField<int>(
            // A new field when the kind of day changes.
            key: ValueKey(s.weekly),
            initialValue: s.day,
            isExpanded: true,
            menuMaxHeight: 320,
            style: _style(context, 13.5),
            dropdownColor: AppColors.card(context),
            items: [
              for (var day = 1; day <= (s.weekly ? 7 : 28); day++)
                DropdownMenuItem(
                  value: day,
                  child: Text(s.weekly ? _loc.waWeekdays[day - 1] : '$day'),
                ),
            ],
            onChanged: (day) => _set(s.copyWith(day: day)),
          ),
          _label(_loc.waTime),
          DropdownButtonFormField<int>(
            initialValue: s.hour,
            isExpanded: true,
            menuMaxHeight: 320,
            style: _style(context, 13.5),
            dropdownColor: AppColors.card(context),
            items: [
              for (var hour = 9; hour < 20; hour++)
                DropdownMenuItem(
                  value: hour,
                  child: Text(TimeOfDay(hour: hour, minute: 0).format(context)),
                ),
            ],
            onChanged: (hour) => _set(s.copyWith(hour: hour)),
          ),
          _label(_loc.waMinimum),
          TextField(
            controller: _minimum,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d{0,8}\.?\d{0,2}')),
            ],
            style: _style(context, 13.5),
            decoration: InputDecoration(
              prefixText: '₹ ',
              hintText: '0',
              helperText: _loc.waMinimumHint,
              helperMaxLines: 2,
            ),
          ),
          _label(_loc.waMessageLanguage),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final (code, name) in const [
                ('en', 'English'),
                ('hi', 'हिन्दी'),
                ('mr', 'मराठी'),
              ])
                _chip(
                  name,
                  s.language == code,
                  () => _set(s.copyWith(language: code)),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(_loc.waScheduleNote, style: _hint(context)),
        ],
      ),
      footer: AppFormSheetFooter(
        cancelLabel: _loc.cancel,
        primaryLabel: _loc.waScheduleSave,
        primaryIcon: Icons.check_rounded,
        onPrimary: _save,
      ),
    );
  }
}

/// Row on the Customers page that opens the reminders.
class WhatsAppRemindersEntry extends StatelessWidget {
  const WhatsAppRemindersEntry({super.key, required this.customers});

  final List<Map<String, dynamic>> Function() customers;

  @override
  Widget build(BuildContext context) {
    const green = AppTheme.paletteFF25D366;
    return Material(
      color: AppColors.card(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppColors.border(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showAppPage<void>(
          context,
          WhatsAppRemindersPage(customers: customers),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: green.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.chat_outlined, size: 17, color: green),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _loc.waReminders,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _style(context, 13, weight: FontWeight.w600),
                    ),
                    Text(
                      _loc.waRemindersHint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _hint(context),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: AppColors.mutedText(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
