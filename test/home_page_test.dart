import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:steamy_draw/editor/engine/glass_shaders.dart';
import 'package:steamy_draw/editor/editor_page.dart';
import 'package:steamy_draw/editor/widgets/glass_canvas.dart';
import 'package:steamy_draw/editor/widgets/steam_strip.dart';
import 'package:steamy_draw/editor/widgets/steam_tile.dart';
import 'package:steamy_draw/presentation/pages/home/photo_choices.dart';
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
        expect(find.byType(PhotoChoices), findsNothing);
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
        final next = find.byIcon(Icons.arrow_forward);
        expect(screen.expandToInclude(tester.getRect(next)), screen);
        expect(next.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(seconds: 20));
      },
    );
  }

  testWidgets('photo and steam are shown first and opened as chosen', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    muteSensors(tester);
    // Pictures only decode outside of the fake time of the test.
    Future<void> settle() => tester.runAsync(() async {
      for (var i = 0; i < 15; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump(const Duration(milliseconds: 100));
      }
    });
    await tester.pumpWidget(
      MaterialApp(theme: AppThemes.night, home: const HomePage()),
    );
    await settle();
    ui.Image photo() => tester.widget<HomeGlass>(find.byType(HomeGlass)).photo;
    final first = photo();
    await tester.tap(find.text(AppTexts.start));
    await settle();

    final sample = find.bySemanticsLabel(RegExp(AppTexts.samplePhoto)).at(1);
    expect(tester.getSemantics(sample), isSemantics(isSelected: false));
    await tester.tap(sample);
    await settle();
    expect(photo(), isNot(first));
    expect(first.debugDisposed, isTrue);
    expect(tester.getSemantics(sample), isSemantics(isSelected: true));
    expect(find.byType(EditorPage), findsNothing);

    final upright = photo();
    // Its heart is being drawn too, once the glass is steamed up.
    await settle();
    final glass = tester.widget<GlassCanvas>(find.byType(GlassCanvas)).glass;
    expect(glass.marks.isNotEmpty || glass.activeStroke != null, isTrue);

    await tester.tap(find.byTooltip(AppTexts.turnPhoto));
    await settle();
    final shown = photo();
    expect((shown.width, shown.height), (upright.height, upright.width));

    await tester.tap(find.byIcon(Icons.arrow_forward));
    await settle();
    await tester.tap(find.byType(SteamTile).at(1));
    await settle();
    final steam = tester.widget<SteamStrip>(find.byType(SteamStrip)).selected;
    expect(
      steam,
      tester.widget<SteamTile>(find.byType(SteamTile).at(1)).steam.slug,
    );
    await tester.drag(find.byType(Slider), const Offset(40, 0));
    await settle();
    final fog = tester.widget<HomeGlass>(find.byType(HomeGlass)).fog;
    expect(fog, isNot(0.6));

    await tester.tap(find.text(AppTexts.letsGo));
    await settle();
    final editor = tester.widget<EditorPage>(find.byType(EditorPage));
    expect(editor.photo.isCloneOf(shown), isTrue);
    expect(editor.look!.slug, steam);
    expect(editor.fog, fog);
    expect(find.byType(SteamStrip), findsNothing);

    // Back from the drawing, all is still there to go on with.
    await tester.binding.handlePopRoute();
    await settle();
    expect(find.byType(EditorPage), findsNothing);
    expect(find.text(AppTexts.letsGo).hitTestable(), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle();
    expect(find.byTooltip(AppTexts.turnPhoto), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await settle();
    expect(find.byType(PhotoChoices), findsNothing);
    expect(find.text(AppTexts.start).hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
