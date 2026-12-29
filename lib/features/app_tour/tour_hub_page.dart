import 'package:flutter/material.dart';

import '../../common_widgets/app_top_bar.dart';
import '../../core/services/language_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/desktop_canvas.dart';
import 'app_tour.dart';
import 'tour_models.dart';
import 'tour_words.dart';

/// List of all tours with the ones already seen.
class TourHubPage extends StatefulWidget {
  const TourHubPage({super.key});

  @override
  State<TourHubPage> createState() => _TourHubPageState();
}

class _TourHubPageState extends State<TourHubPage> {
  @override
  void initState() {
    super.initState();
    AppTour.instance.load();
  }

  Future<void> _start(TourModule tour) async {
    Navigator.of(context).pop();
    // The list slides away before the tour looks for its page.
    await Future<void>.delayed(const Duration(milliseconds: 340));
    await AppTour.instance.start(tour.id);
  }

  TextStyle _style(double size, FontWeight weight, Color color) => AppTextStyle(
    fontFamily: 'Poppins',
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: 1.35,
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.scaffold(context),
    body: ListenableBuilder(
      listenable: Listenable.merge([
        AppTour.instance,
        LanguageService.instance,
      ]),
      builder: (context, _) {
        final language = LanguageService.instance.currentLanguage;
        final tours = AppTour.instance.tours;
        final seen = tours.where((t) => AppTour.instance.isSeen(t.id)).length;
        return Column(
          children: [
            AppTopBar(
              title: TourWords.appTour.of(language),
              subtitle: TourWords.subtitle.of(language),
            ),
            Expanded(
              child: ListView.separated(
                padding: EdgeInsets.fromLTRB(
                  16,
                  DesktopCanvas.isDesktopPlatform ? 16 : 4,
                  16,
                  MediaQuery.paddingOf(context).bottom + 20,
                ),
                itemCount: tours.length + 1,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) => i == 0
                    ? _progress(context, language, seen, tours.length)
                    : _tile(context, language, tours[i - 1]),
              ),
            ),
          ],
        );
      },
    ),
  );

  Widget _progress(BuildContext context, String language, int seen, int all) {
    final accent = AppColors.actionBright(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$seen / $all ${TourWords.toursDone.of(language)}',
            style: _style(14, FontWeight.w600, AppColors.primaryText(context)),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: all == 0 ? 0 : seen / all,
              minHeight: 8,
              color: accent,
              backgroundColor: accent.withValues(alpha: 0.16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, String language, TourModule tour) {
    final accent = AppColors.actionBright(context);
    final seen = AppTour.instance.isSeen(tour.id);
    final count = tour
        .stepsFor(desktop: DesktopCanvas.isDesktopPlatform)
        .length;
    return Material(
      color: AppColors.card(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: AppColors.border(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('app-tour-open-${tour.id}'),
        onTap: () => _start(tour),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(tour.icon, color: accent, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tour.name.of(language),
                      style: _style(
                        15,
                        FontWeight.w700,
                        AppColors.primaryText(context),
                      ),
                    ),
                    Text(
                      tour.about.of(language),
                      style: _style(
                        12.5,
                        FontWeight.w500,
                        AppColors.secondaryText(context),
                      ),
                    ),
                    Text(
                      '$count ${TourWords.steps.of(language)}'
                      '${seen ? '  ·  ${TourWords.seen.of(language)}' : ''}',
                      style: _style(12, FontWeight.w600, accent),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                seen ? Icons.check_circle_rounded : Icons.play_circle_rounded,
                color: accent,
                size: 32,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
