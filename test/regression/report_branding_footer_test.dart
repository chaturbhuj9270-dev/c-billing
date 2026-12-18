import 'dart:convert';
import 'dart:typed_data';

import 'package:c_billing/core/printing/report_branding_footer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

void main() {
  tearDown(ReportBrandingFooter.debugReset);

  group('ReportBrandingFooter copy + helper', () {
    test('visit line and asset path are stable brand copy', () {
      expect(ReportBrandingFooter.visitLine, 'Visit www.cbillings.com');
      expect(
        ReportBrandingFooter.logoAssetPath,
        'assets/images/app_logo.png',
      );
      expect(ReportBrandingFooter.thermalVisitLine, ReportBrandingFooter.visitLine);
    });

    test('default logo height stays in compact 16–24pt band', () {
      expect(ReportBrandingFooter.defaultLogoHeight, inInclusiveRange(16, 24));
    });

    test('header logo height stays small for top-right report mark', () {
      expect(ReportBrandingFooter.headerLogoHeight, lessThanOrEqualTo(16));
      expect(ReportBrandingFooter.headerLogoHeight, greaterThanOrEqualTo(10));
    });

    test('build returns a widget with and without logo bytes', () {
      ReportBrandingFooter.debugSetLogoBytes(Uint8List(0));
      expect(ReportBrandingFooter.build(), isA<pw.Widget>());

      // 1×1 PNG so pw.MemoryImage can decode in tests.
      ReportBrandingFooter.debugSetLogoBytes(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
        ),
      );
      expect(ReportBrandingFooter.build(logoHeight: 16), isA<pw.Widget>());
      expect(
        ReportBrandingFooter.below(pw.SizedBox()),
        isA<pw.Widget>(),
      );
    });

    test('topRightMark and withTopRightMark return widgets', () {
      ReportBrandingFooter.debugSetLogoBytes(Uint8List(0));
      expect(ReportBrandingFooter.topRightMark(), isA<pw.Widget>());
      expect(
        ReportBrandingFooter.withTopRightMark(pw.SizedBox()),
        isA<pw.Widget>(),
      );

      ReportBrandingFooter.debugSetLogoBytes(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
        ),
      );
      expect(
        ReportBrandingFooter.topRightMark(
          logoHeight: ReportBrandingFooter.headerLogoHeight,
        ),
        isA<pw.Widget>(),
      );
      expect(
        ReportBrandingFooter.withTopRightMark(
          pw.Text('Report'),
          logoHeight: ReportBrandingFooter.headerLogoHeight,
        ),
        isA<pw.Widget>(),
      );
    });
  });
}
