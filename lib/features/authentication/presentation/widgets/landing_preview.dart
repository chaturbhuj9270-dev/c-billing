import 'package:c_billing/core/theme/app_theme.dart';
import 'package:c_billing/features/dashboard/presentation/widgets/shimmer_widgets.dart';
import 'package:flutter/material.dart';

/// The landing screen's shape, shown from the tap on Sign In until the checks
/// have opened the real one. It holds no shop data and nothing can be tapped.
class LandingPreview extends StatelessWidget {
  const LandingPreview({super.key, required this.label});

  /// What a screen reader says while this is shown.
  final String label;

  @override
  Widget build(BuildContext context) {
    Widget bar(double width, double height, double radius) =>
        ShimmerWidget.rectangular(width: width, height: height, radius: radius);
    return Semantics(
      label: label,
      liveRegion: true,
      child: ExcludeSemantics(
        child: AbsorbPointer(
          child: Material(
            color: AppColors.scaffold(context),
            child: Column(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppColors.action(context),
                        AppColors.headerEnd(context),
                      ],
                    ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                      child: Row(
                        children: [
                          const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              color: AppTheme.white,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const AppTextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const Expanded(child: DashboardShimmerLoading()),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [for (var i = 0; i < 5; i++) bar(36, 36, 12)],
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
