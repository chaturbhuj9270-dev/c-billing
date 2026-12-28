import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Page title with its buttons on the right. Web and desktop only.
class WebPageHeading extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> actions;

  const WebPageHeading({
    super.key,
    required this.title,
    this.subtitle = '',
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    // Grows when the chosen font is taller.
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 46),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle(
                    color: AppColors.primaryText(context),
                    fontSize: 28,
                    height: 1.15,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Poppins',
                    letterSpacing: -0.4,
                  ),
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle(
                      color: AppColors.secondaryText(context),
                      fontSize: 14,
                      height: 1.35,
                      fontFamily: 'Poppins',
                    ),
                  ),
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}
