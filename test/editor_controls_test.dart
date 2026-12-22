import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:steamy_draw/editor/editor_page.dart';
import 'package:steamy_draw/editor/engine/glass_shaders.dart';
import 'package:steamy_draw/editor/widgets/editor_top_bar.dart';
import 'package:steamy_draw/editor/widgets/glass_canvas.dart';
import 'package:steamy_draw/editor/widgets/settings_card.dart';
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

  /// Waits until the textures that never decode here are given up on.
  Future<void> giveUpLoading(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(seconds: 20));
    }
  }

  double shown(WidgetTester tester) => tester
      .widget<AnimatedOpacity>(
        find.ancestor(
          of: find.byType(EditorTopBar),
          matching: find.byType(AnimatedOpacity),
        ),
      )
      .opacity;

  testWidgets('the glass has the whole screen', (tester) async {
    await openEditor(tester);
    expect(tester.getSize(find.byType(GlassCanvas)), const Size(360, 720));
    expect(tester.getSize(find.byType(SettingsCard)), const Size(48, 48));
    await giveUpLoading(tester);
  });

  testWidgets('the settings grow out of their button and shrink back', (
    tester,
  ) async {
    await openEditor(tester);
    final button = tester.getRect(find.byType(SettingsCard));
    await openSettings(tester);
    expect(find.text(AppTexts.fog), findsOneWidget);
    final card = tester.getRect(find.byType(SettingsCard));
    expect(card.bottomRight, button.bottomRight);
    await tester.tap(find.byTooltip(AppTexts.closeSettings));
    await settle(tester);
    expect(find.text(AppTexts.fog), findsNothing);
    expect(tester.getRect(find.byType(SettingsCard)), button);
    await giveUpLoading(tester);
  });

  testWidgets('everything makes way for a finger that draws', (tester) async {
    await openEditor(tester);
    await openSettings(tester);
    final finger = await tester.startGesture(const Offset(180, 200));
    await finger.moveBy(const Offset(40, 20));
    await tester.pump(const Duration(milliseconds: 200));
    expect(shown(tester), 0);
    // Even where the buttons are.
    await finger.moveTo(const Offset(180, 30));
    await finger.up();
    await settle(tester);
    expect(shown(tester), 1);
    expect(find.text(AppTexts.fog), findsNothing);
    await giveUpLoading(tester);
  });

  testWidgets('a tap leaves the buttons alone', (tester) async {
    await openEditor(tester);
    await tester.tapAt(const Offset(180, 300));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(shown(tester), 1);
    }
    await giveUpLoading(tester);
  });

  testWidgets('the photo turns and the drawing stays', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    for (final channel in ['method', 'accelerometer']) {
      messenger.setMockMethodCallHandler(
        MethodChannel('dev.fluttercommunity.plus/sensors/$channel'),
        (_) async => null,
      );
    }
    await openEditor(tester);
    await tester.drag(find.byType(GlassCanvas), const Offset(60, 20));
    await settle(tester);
    GlassCanvas canvas() => tester.widget(find.byType(GlassCanvas));
    final glass = canvas().glass;
    expect(glass.photoSize, const Size(300, 400));

    await openSettings(tester);
    await tester.tap(find.byTooltip(AppTexts.photo));
    await settle(tester);
    for (final turned in const [Size(400, 300), Size(300, 400)]) {
      await tester.tap(find.text(AppTexts.turnPhoto));
      for (var i = 0; i < 20 && glass.photoSize != turned; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        // Textures never decode here, so the steam is given up on.
        await tester.pump(const Duration(seconds: 1));
      }
      await settle(tester);
      expect(glass.photoSize, turned);
      expect(glass.marks, hasLength(1));
    }
    expect(tester.takeException(), isNull);
    await giveUpLoading(tester);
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
      await openSettings(tester);
      final top = tester.getRect(find.byType(EditorTopBar)).bottom;
      expect(
        tester.getRect(find.byType(SettingsCard)).top,
        greaterThanOrEqualTo(top),
      );
      expectInside(find.byType(SettingsCard));
      await giveUpLoading(tester);
    });
  }
}
