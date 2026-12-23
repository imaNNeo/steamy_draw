import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_shaders.dart';
import 'package:steamy_draw/editor/editor_page.dart';
import 'package:steamy_draw/editor/widgets/glass_canvas.dart';
import 'package:steamy_draw/editor/widgets/steam_strip.dart';
import 'package:steamy_draw/editor/widgets/steam_tile.dart';
import 'package:steamy_draw/presentation/pages/home/photo_choices.dart';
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

  testWidgets('the glass moves up as one picture, in step with the card', (
    tester,
  ) async {
    const size = Size(390, 844);
    muteSensors(tester);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemes.night,
        locale: const Locale('fa'),
        supportedLocales: const [Locale('fa')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const HomePage(),
      ),
    );
    await tester.runAsync(() async {
      for (var i = 0; i < 15; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump(const Duration(milliseconds: 100));
      }
    });
    final glass = find.byType(HomeGlass);
    expect(tester.getRect(glass), Offset.zero & size);

    // How far the glass and the card are, in every frame.
    Future<List<(double, double)>> film() async {
      final frames = <(double, double)>[];
      await tester.pump();
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        final card = find.byType(StartCard);
        if (card.evaluate().isEmpty) continue;
        expect(tester.getSize(glass), size);
        final cardTop = tester.getTopLeft(card).dy;
        final glassBottom = tester.getBottomLeft(glass).dy;
        // Nothing shows through behind the round corners of the card. In the
        // first moments the dark shade still covers the lower edge.
        if (size.height - cardTop > 2 * StartCard.corner) {
          expect(glassBottom, greaterThan(cardTop + StartCard.corner));
        }
        frames.add((size.height - glassBottom, size.height - cardTop));
      }
      return frames;
    }

    await tester.tap(find.text(AppTexts.start));
    final opening = await film();
    final (rise, height) = opening.last;
    expect(rise, greaterThan(20));
    for (final (glassRise, cardRise) in opening) {
      expect(glassRise / rise, closeTo(cardRise / height, 0.01));
    }
    await tester.tap(find.byIcon(Icons.arrow_back));
    for (final (glassRise, cardRise) in await film()) {
      expect(glassRise / rise, closeTo(cardRise / height, 0.01));
    }
    expect(tester.getRect(glass), Offset.zero & size);
    expect(find.byType(StartCard), findsNothing);
    await tester.pump(const Duration(seconds: 20));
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
    GlassController glass() =>
        tester.widget<GlassCanvas>(find.byType(GlassCanvas)).glass;
    Rect heart() {
      final bounds = glass().marks.single.bounds;
      final corner = glass().visibleArea.topLeft;
      return bounds.shift(-corner).topLeft * glass().viewScale &
          bounds.size * glass().viewScale;
    }

    for (var i = 0; i < 3; i++) {
      await settle();
    }
    expect(glass().activeStroke, isNull);
    await tester.tap(find.text(AppTexts.start));
    await settle();

    final glassBefore = glass(), heartBefore = heart();
    final drops = glass().marks.single.drops.length;
    final sample = find.bySemanticsLabel(RegExp(AppTexts.samplePhoto)).at(1);
    expect(tester.getSemantics(sample), isSemantics(isSelected: false));
    // What is in the corner of the window, away from the heart.
    Future<int> corner() async {
      final window = tester.renderObject<RenderRepaintBoundary>(
        find
            .ancestor(
              of: find.byType(HomeGlass),
              matching: find.byType(RepaintBoundary),
            )
            .first,
      );
      final picture = await tester.runAsync(() async {
        final image = await window.toImage(pixelRatio: 0.1);
        final bytes = await image.toByteData();
        image.dispose();
        return bytes!;
      });
      return picture!.getUint8(2);
    }

    final cornerBefore = await corner();
    await tester.tap(sample);
    await tester.pump();
    // The tap is answered at once.
    expect(tester.getSemantics(sample), isSemantics(isSelected: true));
    final corners = <int>[];
    await tester.runAsync(() async {
      for (
        var i = 0;
        i < 100 && find.byType(RawImage).evaluate().isEmpty;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await tester.pump();
      }
    });
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      corners.add(await corner());
    }
    await settle();
    // The new photo comes through from the start, not only in the end.
    final change = await corner() - cornerBefore;
    expect(change.abs(), greaterThan(15));
    for (final (i, seen) in corners.indexed) {
      expect((seen - cornerBefore) / change, greaterThan(0.2 + 0.15 * i));
    }
    expect(photo(), isNot(first));
    expect(first.debugDisposed, isTrue);
    // The heart is still there, drops and all.
    expect(glass(), glassBefore);
    expect(heart().center, within(distance: 1, from: heartBefore.center));
    expect(heart().width, within(distance: 1, from: heartBefore.width));
    expect(glass().marks.single.drops, hasLength(drops));
    expect(tester.getSemantics(sample), isSemantics(isSelected: true));
    expect(find.byType(EditorPage), findsNothing);

    final shown = photo();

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
    expect(fog, isNot(0.4));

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
    expect(find.text(AppTexts.gallery).hitTestable(), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await settle();
    expect(find.byType(PhotoChoices), findsNothing);
    expect(find.text(AppTexts.start).hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
