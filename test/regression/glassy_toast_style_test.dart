import 'package:c_billing/core/ui/glassy_toast_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GlassyToastStyle.resolveKind', () {
    test('kind wins over isError', () {
      expect(
        GlassyToastStyle.resolveKind(
          isError: true,
          kind: GlassyToastKind.warning,
        ),
        GlassyToastKind.warning,
      );
      expect(
        GlassyToastStyle.resolveKind(
          isError: false,
          kind: GlassyToastKind.primary,
        ),
        GlassyToastKind.primary,
      );
    });

    test('isError true → error; false → success (backward compat)', () {
      expect(
        GlassyToastStyle.resolveKind(isError: true, kind: null),
        GlassyToastKind.error,
      );
      expect(
        GlassyToastStyle.resolveKind(isError: false, kind: null),
        GlassyToastKind.success,
      );
    });
  });

  group('GlassyToastStyle.fixedAccent', () {
    test('maps success / error / warning; primary is theme-deferred', () {
      expect(
        GlassyToastStyle.fixedAccent(GlassyToastKind.success),
        GlassyToastStyle.successAccent,
      );
      expect(
        GlassyToastStyle.fixedAccent(GlassyToastKind.error),
        GlassyToastStyle.errorAccent,
      );
      expect(
        GlassyToastStyle.fixedAccent(GlassyToastKind.warning),
        GlassyToastStyle.warningAccent,
      );
      expect(GlassyToastStyle.fixedAccent(GlassyToastKind.primary), isNull);
    });

    test('accents match AppTheme tokens used by the plan', () {
      expect(GlassyToastStyle.successAccent, const Color(0xFF17694A));
      expect(GlassyToastStyle.errorAccent, const Color(0xFFE57373));
      expect(GlassyToastStyle.warningAccent, const Color(0xFFE0A85C));
    });
  });

  group('GlassyToastStyle.defaultIcon', () {
    test('returns severity icons', () {
      expect(
        GlassyToastStyle.defaultIcon(GlassyToastKind.success),
        Icons.check_rounded,
      );
      expect(
        GlassyToastStyle.defaultIcon(GlassyToastKind.error),
        Icons.error_outline_rounded,
      );
      expect(
        GlassyToastStyle.defaultIcon(GlassyToastKind.warning),
        Icons.warning_amber_rounded,
      );
      expect(
        GlassyToastStyle.defaultIcon(GlassyToastKind.primary),
        Icons.info_outline_rounded,
      );
    });
  });
}
