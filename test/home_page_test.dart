import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:steamy_draw/editor/engine/glass_shaders.dart';
import 'package:steamy_draw/editor/widgets/photo_sheet.dart';
import 'package:steamy_draw/presentation/pages/home/home_glass.dart';
import 'package:steamy_draw/presentation/pages/home/home_page.dart';
import 'package:steamy_draw/resources.dart';

import 'helpers.dart';

void main() {
  setUpAll(GlassShaders.load);
  setUpAll(() => loadFont('Vazirmatn', 'assets/fonts/vazirmatn-bold.ttf'));
  setUp(() {
    rootBundle.clear();
    SharedPreferences.setMockInitialValues({});
  });

  test('the heart stays in its area and ends where it began', () {
    const area = Rect.fromLTWH(20, 100, 200, 180);
    final heart = heartIn(area);
    expect((heart.first - heart.last).distance, lessThan(0.01));
    for (final point in heart) {
      expect(area.inflate(1).contains(point), isTrue, reason: '$point');
    }
  });

  for (final (size, textScale) in const [
    (Size(280, 653), 1.0),
    (Size(320, 568), 1.0),
    (Size(320, 568), 2.0),
    (Size(568, 320), 2.0),
    (Size(640, 360), 1.0),
    (Size(390, 844), 1.0),
    (Size(820, 1180), 1.0),
  ]) {
    testWidgets(
      'the start and all photos are in reach on $size, text x$textScale',
      (tester) async {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = size;
        tester.platformDispatcher.textScaleFactorTestValue = textScale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppThemes.night,
            locale: const Locale('fa'),
            supportedLocales: const [Locale('fa')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: const HomePage(),
          ),
        );
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        final screen = Offset.zero & size;
        final start = find.text(AppTexts.start);
        expect(screen.expandToInclude(tester.getRect(start)), screen);
        expect(find.byType(PhotoSheet), findsNothing);
        await tester.tap(start);
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        for (final choice in [
          find.text(AppTexts.gallery),
          find.text(AppTexts.camera),
          find.bySemanticsLabel(RegExp(AppTexts.samplePhoto)).last,
        ]) {
          await tester.ensureVisible(choice);
          await tester.pump();
          expect(screen.expandToInclude(tester.getRect(choice)), screen);
          expect(choice.hitTestable(), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(seconds: 20));
      },
    );
  }
}
