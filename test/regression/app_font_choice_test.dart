// The Theme dialog font applies to every screen. Feature: app-ui-font.
import 'dart:io';

import 'package:c_billing/core/services/theme_service.dart';
import 'package:c_billing/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppFont.current = AppFont.poppins;
  });
  tearDown(() => AppFont.current = AppFont.poppins);

  test('every offered font is bundled with its weights and licence', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    for (final font in AppFont.values.skip(1)) {
      expect(pubspec, contains('- family: ${font.family}\n'));
      final dir = 'assets/fonts/ui/${font.family}';
      expect(pubspec, contains('- $dir/OFL.txt'));
      expect(File('$dir/OFL.txt').existsSync(), isTrue);
      for (final weight in [400, 500, 600, 700, 800]) {
        final asset = '$dir/${font.family}-$weight.ttf';
        expect(pubspec, contains('asset: $asset'));
        expect(File(asset).existsSync(), isTrue, reason: asset);
      }
    }
  });

  test('app text never uses a plain TextStyle with a fixed app font', () {
    final fixed = RegExp(r"(?<!App)TextStyle\([^()]*fontFamily: 'Poppins'");
    final leftovers = [
      for (final entity in Directory('lib').listSync(recursive: true))
        if (entity is File &&
            entity.path.endsWith('.dart') &&
            !entity.path.endsWith('app_font.dart') &&
            fixed.hasMatch(entity.readAsStringSync()))
          entity.path,
    ];
    expect(leftovers, isEmpty);
  });

  test('the choice is saved and unknown values fall back to Poppins', () async {
    await ThemeService.instance.setFont(AppFont.inter);
    AppFont.current = AppFont.poppins;
    await ThemeService.instance.init();
    expect(ThemeService.instance.font, AppFont.inter);
    expect(AppTheme.light.textTheme.bodyMedium!.fontFamily, 'Inter');
    expect(AppFont.fromStorage('removed-font'), AppFont.poppins);
    expect(AppFont.fromStorage(null), AppFont.poppins);
  });

  testWidgets('an open screen changes font at once and keeps its state', (
    tester,
  ) async {
    await tester.pumpWidget(
      ListenableBuilder(
        listenable: ThemeService.instance,
        builder: (context, _) =>
            MaterialApp(theme: AppTheme.light, home: const _Screen()),
      ),
    );
    await tester.enterText(find.byType(TextField), 'typed');

    TextStyle painted(String text) {
      TextStyle? style;
      final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
      paragraph.text.visitChildren((span) {
        style = span.style;
        return false;
      });
      return style!;
    }

    for (final text in ['const text', 'on a button', 'no font set']) {
      expect(painted(text).fontFamily, 'Poppins', reason: text);
    }
    await ThemeService.instance.setFont(AppFont.inter);
    await tester.pumpAndSettle();
    for (final text in ['const text', 'on a button', 'no font set']) {
      expect(painted(text).fontFamily, 'Inter', reason: text);
      // Hindi and Marathi letters come from Poppins.
      expect(painted(text).fontFamilyFallback, contains('Poppins'));
    }
    final field = tester.widget<EditableText>(find.byType(EditableText));
    expect(field.style.fontFamily, 'Inter');
    expect(find.text('typed'), findsOneWidget);
  });
}

class _Screen extends StatefulWidget {
  const _Screen();

  @override
  State<_Screen> createState() => _ScreenState();
}

class _ScreenState extends State<_Screen> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          const Text(
            'const text',
            style: AppTextStyle(fontFamily: 'Poppins', fontSize: 14),
          ),
          FilledButton(
            onPressed: () {},
            style: FilledButton.styleFrom(
              textStyle: const AppTextStyle(fontFamily: 'Poppins'),
            ),
            child: const Text('on a button'),
          ),
          const Text('no font set'),
          TextField(
            controller: _controller,
            style: const AppTextStyle(fontFamily: 'Poppins'),
          ),
        ],
      ),
    );
  }
}
