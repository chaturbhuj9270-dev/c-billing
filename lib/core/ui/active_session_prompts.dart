import 'package:c_billing/common_widgets/app_form_sheet.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../localization/app_localizations.dart';
import '../services/active_session_policy.dart';
import '../services/active_session_service.dart';
import '../theme/app_theme.dart';
import 'glassy_toast.dart';

/// Shared UI for the two-device login gate.
///
/// Default: when two other devices already hold slots, block and let the user
/// pick which listed device to sign out (including a lost / uninstalled phone)
/// via [claimReplacingOtherDevice]. Cancel aborts this login. No background
/// remote kick listener.
abstract final class ActiveSessionPrompts {
  /// Handle a failed session gate.
  ///
  /// Returns `true` when the user chose a device to sign out and login may
  /// continue. Returns `false` when login was cancelled (Firebase signed out).
  static Future<bool> handleGateFailure({
    required BuildContext context,
    required AppLocalizations localizations,
    required ActiveSessionGateResult gate,
    required String uid,
  }) async {
    if (!context.mounted) return false;

    if (gate.status == ActiveSessionGateStatus.sessionRevoked) {
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {}
      if (!context.mounted) return false;
      GlassyToast.show(
        context,
        localizations.sessionRevokedOnThisDevice,
        isError: true,
      );
      return false;
    }

    if (gate.status == ActiveSessionGateStatus.blockedOtherDevice) {
      final devices = gate.otherDevices;
      final name = gate.otherDeviceName?.trim().isNotEmpty == true
          ? gate.otherDeviceName!.trim()
          : 'another device';
      final replaced = await showBlockedDialog(
        context: context,
        localizations: localizations,
        deviceName: name,
        uid: uid,
        devices: devices,
      );
      if (replaced) return true;
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {}
      return false;
    }

    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
    if (!context.mounted) return false;
    GlassyToast.show(
      context,
      localizations.unableToVerifyDeviceSession,
      isError: true,
    );
    return false;
  }

  /// Legacy name kept for call sites; prefers [handleGateFailure].
  static Future<void> abortLogin({
    required BuildContext context,
    required AppLocalizations localizations,
    required ActiveSessionGateResult gate,
  }) async {
    await handleGateFailure(
      context: context,
      localizations: localizations,
      gate: gate,
      uid: FirebaseAuth.instance.currentUser?.uid ?? '',
    );
  }

  /// Returns `true` if the user signed out a chosen device and claimed this one.
  static Future<bool> showBlockedDialog({
    required BuildContext context,
    required AppLocalizations localizations,
    required String deviceName,
    required String uid,
    List<ActiveSessionSnapshot> devices = const [],
  }) async {
    final listed = devices.isNotEmpty
        ? devices
        : [
            ActiveSessionSnapshot(
              deviceId: '',
              deviceName: deviceName,
              platform: '',
            ),
          ];
    final result = await showAppFormSheet<bool>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      useRootNavigator: true,
      initialChildSize: listed.length > 1 ? 0.62 : 0.5,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (sheetContext, controller) => _SessionLimitSheet(
        scrollController: controller,
        localizations: localizations,
        devices: listed,
        uid: uid,
      ),
    );
    return result == true;
  }
}

class _SessionLimitSheet extends StatefulWidget {
  final ScrollController scrollController;
  final AppLocalizations localizations;
  final List<ActiveSessionSnapshot> devices;
  final String uid;

  const _SessionLimitSheet({
    required this.scrollController,
    required this.localizations,
    required this.devices,
    required this.uid,
  });

  @override
  State<_SessionLimitSheet> createState() => _SessionLimitSheetState();
}

class _SessionLimitSheetState extends State<_SessionLimitSheet> {
  String? _selectedDeviceId;
  bool _claiming = false;

  @override
  void initState() {
    super.initState();
    if (widget.devices.length == 1 && widget.devices.first.hasDeviceId) {
      _selectedDeviceId = widget.devices.first.deviceId.trim();
    }
  }

  void _cancel() {
    if (_claiming) return;
    Navigator.of(context).pop(false);
  }

  Future<void> _claimAndContinue() async {
    if (_claiming) return;
    final uid = widget.uid.trim();
    final chosen = _selectedDeviceId?.trim() ?? '';
    if (uid.isEmpty || chosen.isEmpty) {
      return;
    }
    setState(() => _claiming = true);
    final ok = await ActiveSessionService.instance.claimReplacingOtherDevice(
      uid,
      replaceDeviceId: chosen,
    );
    if (!mounted) return;
    if (!ok) {
      setState(() => _claiming = false);
      GlassyToast.show(
        context,
        widget.localizations.unableToVerifyDeviceSession,
        isError: true,
      );
      Navigator.of(context).pop(false);
      return;
    }
    Navigator.of(context).pop(true);
  }

  String _deviceStatus(ActiveSessionSnapshot device) {
    final since = device.loggedInAt;
    if (since == null) return widget.localizations.signedInToThisAccount;
    return '${widget.localizations.deviceActiveLabel} · '
        '${DateFormat('d MMM, h:mm a').format(since)}';
  }

  @override
  Widget build(BuildContext context) {
    final canContinue =
        !_claiming && (_selectedDeviceId?.trim().isNotEmpty ?? false);

    return AppFormSheetScaffold(
      scrollController: widget.scrollController,
      icon: Icons.phonelink_lock_rounded,
      title: widget.localizations.alreadyLoggedInTitle,
      subtitle: widget.localizations.twoDevicesAtATimeEyebrow,
      onClose: _cancel,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.localizations.signedInOnTwoDevicesBody,
            style: AppTextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              fontWeight: FontWeight.w500,
              height: 1.4,
              color: AppColors.secondaryText(context),
            ),
          ),
          const SizedBox(height: 16),
          AppFormSectionCard(
            children: [
              for (var i = 0; i < widget.devices.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                _DeviceChoiceCard(
                  name: ActiveSessionPolicy.displayDeviceName(
                    widget.devices[i],
                  ),
                  subtitle: _deviceStatus(widget.devices[i]),
                  icon: switch (widget.devices[i].platform) {
                    'macos' || 'windows' || 'linux' || 'web' =>
                      Icons.computer_rounded,
                    _ => Icons.smartphone_rounded,
                  },
                  selected:
                      _selectedDeviceId == widget.devices[i].deviceId.trim() &&
                      widget.devices[i].hasDeviceId,
                  selectable: widget.devices[i].hasDeviceId,
                  onTap: !widget.devices[i].hasDeviceId || _claiming
                      ? null
                      : () => setState(
                          () => _selectedDeviceId = widget.devices[i].deviceId
                              .trim(),
                        ),
                ),
              ],
            ],
          ),
        ],
      ),
      footer: AppFormSheetFooter(
        cancelLabel: widget.localizations.cancel,
        onCancel: _cancel,
        primaryLabel: widget.localizations.signOutOtherDeviceAndContinue,
        // No icon: the label needs the full button width on small phones.
        primaryIcon: null,
        primaryLoading: _claiming,
        onPrimary: canContinue ? _claimAndContinue : null,
      ),
    );
  }
}

class _DeviceChoiceCard extends StatelessWidget {
  final String name;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final bool selectable;
  final VoidCallback? onTap;

  const _DeviceChoiceCard({
    required this.name,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.selectable,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final action = AppColors.action(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          decoration: BoxDecoration(
            color: selected
                ? action.withValues(alpha: 0.12)
                : AppTheme.transparent,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? action : AppTheme.transparent,
              width: 1.6,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: action.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: AppColors.actionBright(context)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryText(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.mutedText(context),
                        ),
                      ),
                    ],
                  ),
                ),
                if (selectable) ...[
                  const SizedBox(width: 8),
                  Icon(
                    selected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    size: 24,
                    color: selected ? AppColors.actionBright(context) : AppColors.mutedText(context),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
