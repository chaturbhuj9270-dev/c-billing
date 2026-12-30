import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import 'package:c_billing/core/ui/app_motion.dart';

/// Snapshot for the report-generation progress dialog.
class ReportGenerationProgressState {
  final double value; // 0.0 – 1.0
  final String label;

  const ReportGenerationProgressState({
    required this.value,
    required this.label,
  });
}

/// Non-dismissible dialog with a determinate [LinearProgressIndicator].
///
/// Advance only at real pipeline steps (prepare → build → save → open).
/// No blind polling timers — progress jumps only when a step finishes.
class ReportGenerationProgress {
  ReportGenerationProgress._(this._notifier, this._closer);

  final ValueNotifier<ReportGenerationProgressState> _notifier;
  final VoidCallback _closer;
  bool _closed = false;

  /// Shows a blocking progress dialog and returns a handle to update/close it.
  static ReportGenerationProgress show(
    BuildContext context, {
    required String title,
    required String initialLabel,
  }) {
    final notifier = ValueNotifier(
      ReportGenerationProgressState(value: 0.08, label: initialLabel),
    );
    final nav = Navigator.of(context, rootNavigator: true);

    showAppDialog<void>(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true,
      builder: (dialogContext) {
        return PopScope(
          canPop: false,
          child: AlertDialog(
            backgroundColor: AppColors.card(dialogContext),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            title: Text(
              title,
              style: AppTextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w800,
                fontSize: 17,
                color: AppColors.primaryText(dialogContext),
              ),
            ),
            content: ValueListenableBuilder<ReportGenerationProgressState>(
              valueListenable: notifier,
              builder: (ctx, state, _) {
                final pct = (state.value.clamp(0.0, 1.0) * 100).round();
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      state.label,
                      style: AppTextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13.5,
                        color: AppColors.secondaryText(ctx),
                      ),
                    ),
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: state.value.clamp(0.05, 1.0),
                        minHeight: 8,
                        backgroundColor: AppColors.border(ctx),
                        color: AppColors.action(ctx),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        '$pct%',
                        style: AppTextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.action(ctx),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );

    return ReportGenerationProgress._(notifier, () {
      if (nav.canPop()) nav.pop();
    });
  }

  void update(double value, String label) {
    if (_closed) return;
    _notifier.value = ReportGenerationProgressState(
      value: value.clamp(0.0, 1.0),
      label: label,
    );
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _closer();
    // Dispose after the dialog route has had a chance to unmount.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _notifier.dispose();
    });
  }
}
