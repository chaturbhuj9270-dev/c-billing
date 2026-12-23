import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Smooth scrolling for the whole app.
///
/// - Enables mouse / trackpad dragging (important on web & desktop)
/// - Uses clamping physics on Android / web / desktop
/// - Keeps iOS bouncing feel
/// - Avoids [RangeMaintainingScrollPhysics]: when short pages grow under the
///   finger that physics can relocate the offset to the new max extent
/// - Hides Material 3 stretch overscroll (it elongates bottom cards / lists)
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
    PointerDeviceKind.unknown,
  };

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return AppScrollPhysics.platform();
  }

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    // StretchingOverscrollIndicator scales scroll content and makes the last
    // cards look blown up when the user reaches the end of a short page.
    return child;
  }
}

/// Shared physics helpers for screens that set [ScrollView.physics] explicitly.
/// Prefer these over raw [BouncingScrollPhysics] so desktop/web stay smooth.
abstract final class AppScrollPhysics {
  static bool get _useClamping {
    if (kIsWeb) return true;
    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
        return false;
      case TargetPlatform.android:
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
      case TargetPlatform.linux:
      case TargetPlatform.fuchsia:
        return true;
    }
  }

  /// Default page / list scrolling.
  static ScrollPhysics platform() {
    if (_useClamping) {
      return const ClampingScrollPhysics();
    }
    return const BouncingScrollPhysics();
  }

  /// Pull-to-refresh and short lists that must always accept a drag.
  static ScrollPhysics alwaysScrollable() {
    return AlwaysScrollableScrollPhysics(parent: platform());
  }
}

/// Home dashboard scrolling: the normal Android glide after a flick, plus
/// - accepts a drag even when content fits (pull-to-refresh still works)
/// - keeps the offset stable when insight rows load
class DashboardScrollPhysics extends ClampingScrollPhysics {
  const DashboardScrollPhysics();

  @override
  DashboardScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return const DashboardScrollPhysics();
  }

  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) => true;

  @override
  double adjustPositionForNewDimensions({
    required ScrollMetrics oldPosition,
    required ScrollMetrics newPosition,
    required bool isScrolling,
    required double velocity,
  }) {
    // Not oldPosition.pixels: that is the offset at the last size change, so
    // using it made the page jump back when a card or the chart resized.
    final double next = newPosition.pixels;
    if (!next.isFinite) return newPosition.minScrollExtent;
    return next
        .clamp(newPosition.minScrollExtent, newPosition.maxScrollExtent)
        .toDouble();
  }
}
