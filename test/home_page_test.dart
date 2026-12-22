import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:steamy_draw/editor/engine/glass_shaders.dart';
import 'package:steamy_draw/presentation/pages/home/home_glass.dart';
import 'package:steamy_draw/presentation/pages/home/home_page.dart';
import 'package:steamy_draw/presentation/pages/home/start_card.dart';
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
    testWidgets('all ways to start are in reach on $size, text x$textScale', (
      tester,
    ) async {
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
      final card = tester.getRect(find.byType(StartCard));
      expect((Offset.zero & size).expandToInclude(card), Offset.zero & size);
      expect(find.bySemanticsLabel(RegExp(AppTexts.samplePhoto)), findsWidgets);
      for (final button in [
        find.text(AppTexts.choosePhoto),
        find.byTooltip(AppTexts.camera),
      ]) {
        await tester.ensureVisible(button);
        await tester.pump();
        expect(button.hitTestable(), findsOneWidget);
      }
      await tester.pump(const Duration(seconds: 20));
    });
  }
}
