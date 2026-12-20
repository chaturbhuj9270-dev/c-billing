import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/active_session_service.dart';
import '../services/logout_service.dart';

/// Cheap one-shot session check when the app returns to the foreground.
///
/// Uses a single server read on resume. If this device was signed out because
/// a third device replaced its slot, logout locally.
class ActiveSessionResumeGuard extends StatefulWidget {
  final Widget child;
  final GlobalKey<NavigatorState> navigatorKey;

  const ActiveSessionResumeGuard({
    super.key,
    required this.child,
    required this.navigatorKey,
  });

  @override
  State<ActiveSessionResumeGuard> createState() =>
      _ActiveSessionResumeGuardState();
}

class _ActiveSessionResumeGuardState extends State<ActiveSessionResumeGuard>
    with WidgetsBindingObserver {
  bool _leftForeground = false;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _leftForeground = true;
      return;
    }
    if (state == AppLifecycleState.resumed && _leftForeground) {
      _leftForeground = false;
      _checkIfRevoked();
    }
  }

  Future<void> _checkIfRevoked() async {
    if (_checking) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) return;
    _checking = true;
    try {
      final revoked =
          await ActiveSessionService.instance.isCurrentDeviceRevoked(uid);
      if (!revoked) return;
      final navContext = widget.navigatorKey.currentContext;
      if (navContext == null || !navContext.mounted) {
        try {
          await FirebaseAuth.instance.signOut();
        } catch (_) {}
        return;
      }
      await LogoutService.instance.logout(navContext);
    } catch (e) {
      debugPrint('[ActiveSession] resume check failed: $e');
    } finally {
      _checking = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
