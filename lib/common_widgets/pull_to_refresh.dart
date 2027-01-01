import 'package:flutter/material.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/core/ui/app_scroll_behavior.dart';
import 'package:c_billing/core/services/live_sync_service.dart';

/// Standard pull-to-refresh wrapper used across list screens.
///
/// Pass a [ScrollView] (ListView / CustomScrollView) as [child] when possible.
/// For non-scrollable empty/error bodies, wrap with [scrollableEmpty] so pull
/// still works when the list is empty.
class PullToRefresh extends StatelessWidget {
  final Future<void> Function() onRefresh;
  final Widget child;
  final Color? color;

  const PullToRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
    this.color,
  });

  /// Empty / centered content that must still accept a pull gesture.
  static Widget scrollableEmpty({required Widget child}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: AppScrollPhysics.alwaysScrollable(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: child,
          ),
        );
      },
    );
  }

  /// Dashboard-style pull: one light LiveSync pull (no min-gap), then reload
  /// local UI data. Prefer this over full-collection Firestore `.get()` or
  /// bare `*SyncService.syncNow()` on list screens.
  static Future<void> syncAndReload({
    required Set<String> entities,
    required Future<void> Function() reload,
  }) async {
    try {
      await LiveSyncService.instance.refreshNow(
        entities,
        minGap: Duration.zero,
        force: true,
      );
    } catch (_) {}
    await reload();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: color ?? AppColors.accent(context),
      onRefresh: onRefresh,
      child: child,
    );
  }
}
