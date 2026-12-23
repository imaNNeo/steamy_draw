import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:steamy_draw/editor/editor_page.dart';
import 'package:steamy_draw/editor/engine/glass_shaders.dart';
import 'package:steamy_draw/editor/widgets/editor_top_bar.dart';
import 'package:steamy_draw/editor/widgets/glass_canvas.dart';
import 'package:steamy_draw/editor/widgets/settings_card.dart';
import 'package:steamy_draw/editor/widgets/turn_hint.dart';
import 'package:steamy_draw/resources.dart';

import 'helpers.dart';

void main() {
  setUpAll(GlassShaders.load);
  setUpAll(() => loadFont('Vazirmatn', 'assets/fonts/vazirmatn-bold.ttf'));
  setUp(() {
    rootBundle.clear();
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> openEditor(
    WidgetTester tester, {
    Size size = const Size(360, 720),
    double textScale = 1,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final photo = await tester.runAsync(
      () => solidImage(300, 400, const Color(0xFF336699)),
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fa'),
        supportedLocales: const [Locale('fa')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: EditorPage(photo: photo!),
      ),
    );
    await settle(tester);
  }

  double hintOpacity(WidgetTester tester) => tester
      .widget<AnimatedOpacity>(
        find.descendant(
          of: find.byType(TurnHint),
          matching: find.byType(AnimatedOpacity),
        ),
      )
      .opacity;

  double shown(WidgetTester tester, [Type controls = EditorTopBar]) => tester
      .widget<AnimatedOpacity>(
        find.ancestor(
          of: find.byType(controls),
          matching: find.byType(AnimatedOpacity),
        ),
      )
      .opacity;

  testWidgets('the glass has the whole screen', (tester) async {
    await openEditor(tester);
    expect(tester.getSize(find.byType(GlassCanvas)), const Size(360, 720));
    await closeSettings(tester);
    expect(tester.getSize(find.byType(SettingsCard)), const Size(48, 48));
  });

  testWidgets('back, undo, redo and save go from left to right', (
    tester,
  ) async {
    await openEditor(tester);
    final places = [
      for (final button in [
        find.byType(BackButton),
        find.byTooltip(AppTexts.undo),
        find.byTooltip(AppTexts.redo),
        find.text(AppTexts.done),
      ])
        tester.getCenter(button).dx,
    ];
    expect(places, [...places]..sort());
    await tester.dragFrom(const Offset(120, 200), const Offset(60, 20));
    await settle(tester);
    IconButton button(String name) => tester.widget(
      find.ancestor(
        of: find.byTooltip(name),
        matching: find.byType(IconButton),
      ),
    );
    await tester.tap(find.byTooltip(AppTexts.undo));
    await tester.pump();
    expect(button(AppTexts.undo).onPressed, isNull);
    expect(button(AppTexts.redo).onPressed, isNotNull);
  });

  testWidgets('the settings shrink into their button and grow back', (
    tester,
  ) async {
    await openEditor(tester);
    final card = tester.getRect(find.byType(SettingsCard));
    expect(find.byTooltip(AppTexts.writeText), findsOneWidget);
    await closeSettings(tester);
    expect(find.byTooltip(AppTexts.writeText), findsNothing);
    final button = tester.getRect(find.byType(SettingsCard));
    expect(button.size, const Size(48, 48));
    expect(button.bottomLeft, card.bottomLeft);
    await openSettings(tester);
    expect(tester.getRect(find.byType(SettingsCard)), card);
  });

  testWidgets('the controls turn see-through while a finger draws', (
    tester,
  ) async {
    await openEditor(tester);
    final finger = await tester.startGesture(const Offset(180, 200));
    await finger.moveBy(const Offset(40, 20));
    await tester.pump(const Duration(milliseconds: 200));
    expect(shown(tester), inExclusiveRange(0.2, 0.5));
    expect(shown(tester, SettingsCard), inExclusiveRange(0.2, 0.5));
    // Even where the buttons are.
    await finger.moveTo(const Offset(180, 30));
    await finger.up();
    await settle(tester);
    expect(shown(tester), 1);
    expect(find.byTooltip(AppTexts.writeText), findsOneWidget);
  });

  testWidgets('so does the button of closed settings', (tester) async {
    await openEditor(tester);
    await closeSettings(tester);
    final finger = await tester.startGesture(const Offset(180, 200));
    await finger.moveBy(const Offset(40, 20));
    await tester.pump(const Duration(milliseconds: 200));
    expect(shown(tester, SettingsCard), inExclusiveRange(0.2, 0.5));
    await finger.up();
    await settle(tester);
    expect(shown(tester, SettingsCard), 1);
    expect(find.byTooltip(AppTexts.writeText), findsNothing);
  });

  testWidgets('a tap leaves the buttons alone', (tester) async {
    await openEditor(tester);
    await tester.tapAt(const Offset(180, 300));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(shown(tester), 1);
    }
  });

  for (final size in const [
    Size(280, 653),
    Size(320, 568),
    Size(568, 320),
    Size(640, 360),
    Size(820, 1180),
  ]) {
    testWidgets('all controls fit $size with large text', (tester) async {
      await openEditor(tester, size: size, textScale: 2);
      final screen = Offset.zero & size;
      void expectInside(Finder finder) {
        final box = tester.getRect(finder);
        expect(screen.expandToInclude(box), screen, reason: '$box');
      }

      expectInside(find.byType(BackButton));
      expectInside(find.text(AppTexts.done));
      final top = tester.getRect(find.byType(EditorTopBar)).bottom;
      expect(
        tester.getRect(find.byType(SettingsCard)).top,
        greaterThanOrEqualTo(top),
      );
      expectInside(find.byType(SettingsCard));
    });
  }

  for (final size in const [Size(568, 320), Size(640, 360), Size(852, 393)]) {
    testWidgets('on its side at $size, the settings leave the photo free', (
      tester,
    ) async {
      const notch = 44.0;
      tester.view
        ..padding = const FakeViewPadding(left: notch, right: notch)
        ..viewPadding = const FakeViewPadding(left: notch, right: notch);
      await openEditor(tester, size: size);
      Rect photo() => tester.getRect(find.byType(GlassCanvas));
      final card = tester.getRect(find.byType(SettingsCard));
      expect(card.left, greaterThanOrEqualTo(notch));
      expect(card.top, greaterThanOrEqualTo(0));
      expect(photo().overlaps(card), isFalse);
      expect(photo().width, greaterThan(100));
      expect(tester.takeException(), isNull);

      await closeSettings(tester);
      await settle(tester);
      expect(photo(), Offset.zero & size);
    });
  }

  testWidgets('the drops can be turned off and on', (tester) async {
    await openEditor(tester);
    final glass = tester.widget<GlassCanvas>(find.byType(GlassCanvas)).glass;
    Finder slider() => find.byType(Slider).last;
    await tester.drag(slider(), const Offset(30, 0));
    await tester.pump();
    final chosen = glass.wetness;
    expect(chosen, greaterThan(0.5));

    await tester.tap(find.byTooltip(AppTexts.drops));
    await tester.pump();
    expect(glass.wetness, 0);
    expect(tester.widget<Slider>(slider()).value, 0);
    await tester.dragFrom(const Offset(80, 150), const Offset(200, 60));
    await settle(tester);
    expect(glass.marks.single.drops, isEmpty);

    await tester.tap(find.byTooltip(AppTexts.noDrops));
    await tester.pump();
    expect(glass.wetness, chosen);
    await settle(tester);
  });

  group('the hint to turn the phone', () {
    const wide = Size(400, 300), tall = Size(300, 400);
    test('is there when that makes the photo clearly larger', () {
      const upright = Size(390, 844);
      bool helps(Size photo, Size screen) =>
          TurnHint.helps(photo: photo, screen: screen);
      expect(helps(wide, upright), isTrue);
      expect(helps(tall, upright), isFalse);
      expect(helps(const Size(300, 300), upright), isFalse);
      expect(helps(tall, upright.flipped), isTrue);
      expect(helps(wide, upright.flipped), isFalse);
      expect(helps(wide, const Size(820, 1180)), isFalse);
    });

    testWidgets('turns the screen and leaves once the user draws', (
      tester,
    ) async {
      final asked = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemChrome.setPreferredOrientations') {
            asked.add(call.arguments);
          }
          return null;
        },
      );
      // An upright photo on a phone on its side.
      await openEditor(tester, size: const Size(852, 393));
      expect(hintOpacity(tester), 0);
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
      expect(hintOpacity(tester), 1);
      await tester.tap(find.text(AppTexts.turnPhone));
      expect(asked.single, ['DeviceOrientation.portraitUp']);

      await tester.drag(find.byType(GlassCanvas), const Offset(60, 20));
      await settle(tester);
      expect(hintOpacity(tester), 0);
      await tester.pumpWidget(const SizedBox());
      expect(asked.last, isEmpty);
    });
  });
}
