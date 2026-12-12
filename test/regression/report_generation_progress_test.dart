import 'package:flutter_test/flutter_test.dart';
import 'package:c_billing/common_widgets/report_generation_progress.dart';

void main() {
  group('ReportGenerationProgressState', () {
    test('holds value and label for the progress bar', () {
      const state = ReportGenerationProgressState(
        value: 0.55,
        label: 'Building document…',
      );
      expect(state.value, 0.55);
      expect(state.label, 'Building document…');
    });
  });
}
