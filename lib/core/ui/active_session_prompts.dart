import 'package:c_billing/common_widgets/glass_bottom_sheet.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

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
    final result = await showAppBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      useRootNavigator: true,
      builder: (sheetContext) => GlassFixedSheet(
        heightFactor: listed.length > 1 ? 0.78 : 0.68,
        child: _SessionLimitSheet(
          localizations: localizations,
          devices: listed,
          uid: uid,
        ),
      ),
    );
    return result == true;
  }
}

class _SessionLimitSheet extends StatefulWidget {
  final AppLocalizations localizations;
  final List<ActiveSessionSnapshot> devices;
  final String uid;

  const _SessionLimitSheet({
    required this.localizations,
    required this.devices,
    required this.uid,
  });

  @override
  State<_SessionLimitSheet> createState() => _SessionLimitSheetState();
}

class _SessionLimitSheetState extends State<_SessionLimitSheet> {
  static const Color _brown = Color(0xFFB85A28);
  static const Color _peach = Color(0xFFF6E4D4);
  static const Color _eyebrow = Color(0xFFB07A4A);

  String? _selectedDeviceId;
  bool _claiming = false;

  @override
  void initState() {
    super.initState();
    if (widget.devices.length == 1 && widget.devices.first.hasDeviceId) {
      _selectedDeviceId = widget.devices.first.deviceId.trim();
    }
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

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final titleColor = isDark ? AppTheme.darkTextPrimary : AppColors.primaryText(context);
    final mutedColor =
        isDark ? AppTheme.darkTextMuted : AppTheme.black.withValues(alpha: 0.58);
    final sheetBg = isDark ? AppTheme.darkCard : AppTheme.white;
    final canContinue =
        !_claiming && (_selectedDeviceId?.trim().isNotEmpty ?? false);

    return Material(
      color: sheetBg,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
        children: [
          const GlassSheetHandle(),
          const SizedBox(height: 18),
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isDark
                      ? _brown.withValues(alpha: 0.28)
                      : _peach,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Icon(
                      Icons.smartphone_rounded,
                      color: isDark ? AppTheme.amber200 : _brown,
                      size: 26,
                    ),
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: Icon(
                        Icons.check_circle_rounded,
                        color: isDark ? AppTheme.amber200 : _brown,
                        size: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.localizations.twoDevicesAtATimeEyebrow,
                  style: const TextStyle(
                    fontFamily: 'Literata',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: _eyebrow,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            widget.localizations.alreadyLoggedInTitle,
            style: TextStyle(
              fontFamily: 'Literata',
              fontSize: 26,
              fontWeight: FontWeight.w800,
              height: 1.2,
              color: titleColor,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            widget.localizations.signedInOnTwoDevicesBody,
            style: TextStyle(
              fontFamily: 'Literata',
              fontSize: 14.5,
              fontWeight: FontWeight.w500,
              height: 1.4,
              color: mutedColor,
            ),
          ),
          const SizedBox(height: 18),
          for (final device in widget.devices) ...[
            _DeviceChoiceCard(
              name: ActiveSessionPolicy.displayDeviceName(device),
              subtitle: widget.localizations.signedInToThisAccount,
              activeLabel: widget.localizations.deviceActiveLabel,
              selected: _selectedDeviceId == device.deviceId.trim() &&
                  device.hasDeviceId,
              selectable: device.hasDeviceId,
              isDark: isDark,
              onTap: !device.hasDeviceId || _claiming
                  ? null
                  : () => setState(
                        () => _selectedDeviceId = device.deviceId.trim(),
                      ),
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 8),
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: canContinue ? _claimAndContinue : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: _brown,
                disabledBackgroundColor: _brown.withValues(alpha: 0.45),
                foregroundColor: AppTheme.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: _claiming
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: AppTheme.white,
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.logout_rounded, size: 20),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            widget.localizations.signOutOtherDeviceAndContinue,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontFamily: 'Literata',
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed:
                _claiming ? null : () => Navigator.of(context).pop(false),
            child: Text(
              widget.localizations.cancel,
              style: TextStyle(
                fontFamily: 'Literata',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: _brown,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeviceChoiceCard extends StatelessWidget {
  final String name;
  final String subtitle;
  final String activeLabel;
  final bool selected;
  final bool selectable;
  final bool isDark;
  final VoidCallback? onTap;

  const _DeviceChoiceCard({
    required this.name,
    required this.subtitle,
    required this.activeLabel,
    required this.selected,
    required this.selectable,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final border = selected
        ? const Color(0xFFB85A28)
        : (isDark
            ? AppTheme.white.withValues(alpha: 0.12)
            : AppTheme.black.withValues(alpha: 0.08));
    return Material(
      color: isDark ? AppTheme.darkElevated : AppTheme.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border, width: selected ? 1.6 : 1),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isDark
                      ? AppTheme.white.withValues(alpha: 0.08)
                      : const Color(0xFFF4EFEA),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.smartphone_outlined,
                  color: isDark ? AppTheme.darkTextPrimary : AppColors.primaryText(context),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontFamily: 'Literata',
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? AppTheme.darkTextPrimary
                            : AppColors.primaryText(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontFamily: 'Literata',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: isDark
                            ? AppTheme.darkTextMuted
                            : AppTheme.black.withValues(alpha: 0.5),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFE5F6EB),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: Color(0xFF2E9B57),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      activeLabel,
                      style: const TextStyle(
                        fontFamily: 'Literata',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF2E9B57),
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
                  size: 20,
                  color: selected
                      ? const Color(0xFFB85A28)
                      : AppTheme.black.withValues(alpha: 0.28),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
