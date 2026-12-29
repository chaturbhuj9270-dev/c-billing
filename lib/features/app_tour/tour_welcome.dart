import 'package:flutter/material.dart';

import '../../core/services/language_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/desktop_canvas.dart';
import 'tour_models.dart';
import 'tour_scene.dart';
import 'tour_words.dart';

TextStyle _style(double size, FontWeight weight, Color color) => AppTextStyle(
  fontFamily: 'Poppins',
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: 1.4,
  decoration: TextDecoration.none,
);

/// First question of the app: language, and whether to show the tour.
Future<bool?> showTourWelcome(BuildContext context) => showGeneralDialog<bool>(
  context: context,
  barrierDismissible: true,
  barrierLabel: TourWords.later.en,
  barrierColor: AppTheme.black.withValues(alpha: 0.6),
  transitionDuration: Duration(
    milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 420,
  ),
  pageBuilder: (_, _, _) => const TourWelcome(),
  transitionBuilder: (_, animation, _, child) {
    final t = CurvedAnimation(parent: animation, curve: Curves.easeOutBack);
    return FadeTransition(
      opacity: animation,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.86, end: 1).animate(t),
        child: child,
      ),
    );
  },
);

class TourWelcome extends StatelessWidget {
  const TourWelcome({super.key});

  static const _languages = [
    ('English', 'English'),
    ('Hindi', 'हिंदी'),
    ('Marathi', 'मराठी'),
  ];

  static const List<TourNode> _flow = [
    (Icons.inventory_2_rounded, TourText('Products', 'उत्पाद', 'उत्पादने')),
    (Icons.receipt_long_rounded, TourText('Bill', 'बिल', 'बिल')),
    (Icons.currency_rupee_rounded, TourText('Money', 'पैसे', 'पैसे')),
  ];

  @override
  Widget build(BuildContext context) => SafeArea(
    minimum: const EdgeInsets.all(18),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Material(
          color: AppColors.card(context),
          borderRadius: BorderRadius.circular(26),
          clipBehavior: Clip.antiAlias,
          child: ListenableBuilder(
            listenable: LanguageService.instance,
            builder: (context, _) => _content(context),
          ),
        ),
      ),
    ),
  );

  Widget _content(BuildContext context) {
    final language = LanguageService.instance.currentLanguage;
    final accent = AppColors.actionBright(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TourFlow(
            nodes: _flow,
            language: language,
            animate: !MediaQuery.disableAnimationsOf(context),
          ),
          const SizedBox(height: 18),
          Text(
            TourWords.welcomeTitle.of(language),
            textAlign: TextAlign.center,
            style: _style(21, FontWeight.w700, AppColors.primaryText(context)),
          ),
          const SizedBox(height: 8),
          Text(
            TourWords.welcomeBody.of(language),
            textAlign: TextAlign.center,
            style: _style(
              14,
              FontWeight.w500,
              AppColors.secondaryText(context),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (id, label) in _languages)
                ChoiceChip(
                  key: ValueKey('app-tour-language-$id'),
                  selected: language == id,
                  onSelected: (_) => LanguageService.instance.setLanguage(id),
                  showCheckmark: false,
                  selectedColor: accent.withValues(alpha: 0.18),
                  backgroundColor: AppColors.card(context),
                  side: BorderSide(
                    color: language == id ? accent : AppColors.border(context),
                  ),
                  label: Text(
                    label,
                    style: _style(
                      13.5,
                      FontWeight.w600,
                      AppColors.primaryText(context),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            key: const ValueKey('app-tour-welcome-start'),
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              backgroundColor: AppColors.action(context),
              foregroundColor: AppTheme.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              textStyle: _style(15.5, FontWeight.w700, AppTheme.white),
            ),
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(TourWords.start.of(language)),
          ),
          const SizedBox(height: 4),
          TextButton(
            key: const ValueKey('app-tour-welcome-later'),
            onPressed: () => Navigator.of(context).pop(false),
            style: TextButton.styleFrom(minimumSize: const Size.fromHeight(44)),
            child: Text(
              TourWords.later.of(language),
              style: _style(
                14,
                FontWeight.w600,
                AppColors.secondaryText(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Small hint on the first visit of a module. The page stays usable.
class TourOffer extends StatelessWidget {
  final TourModule tour;
  final VoidCallback onShow;
  final VoidCallback onClose;

  const TourOffer({
    super.key,
    required this.tour,
    required this.onShow,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final language = LanguageService.instance.currentLanguage;
    final accent = AppColors.actionBright(context);
    final still = MediaQuery.disableAnimationsOf(context);
    return Positioned(
      top: MediaQuery.paddingOf(context).top + 8,
      left: 12,
      right: 12,
      child: Align(
        alignment: Alignment.topCenter,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: still ? 1 : 0, end: 1),
          duration: Duration(milliseconds: still ? 0 : 480),
          curve: Curves.easeOutBack,
          builder: (_, t, child) => Opacity(
            opacity: t.clamp(0, 1),
            child: Transform.translate(
              offset: Offset(0, -40 * (1 - t)),
              child: child,
            ),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: DesktopCanvas.isDesktopPlatform ? 420 : 460,
            ),
            child: Material(
              key: const ValueKey('app-tour-offer'),
              color: AppColors.card(context),
              elevation: 12,
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                child: Row(
                  children: [
                    Icon(tour.icon, color: accent, size: 24),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            TourWords.offer.of(language),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _style(
                              14,
                              FontWeight.w700,
                              AppColors.primaryText(context),
                            ),
                          ),
                          Text(
                            tour.name.of(language),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _style(
                              12,
                              FontWeight.w500,
                              AppColors.secondaryText(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const ValueKey('app-tour-offer-show'),
                      onPressed: onShow,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(44, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        backgroundColor: AppColors.action(context),
                        foregroundColor: AppTheme.white,
                        textStyle: _style(13, FontWeight.w700, AppTheme.white),
                      ),
                      child: Text(TourWords.showMe.of(language)),
                    ),
                    IconButton(
                      key: const ValueKey('app-tour-offer-close'),
                      onPressed: onClose,
                      tooltip: TourWords.later.of(language),
                      color: AppColors.secondaryText(context),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
