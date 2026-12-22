import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/finger_text.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_mark.dart';
import 'package:steamy_draw/editor/widgets/editor_settings.dart';
import 'package:steamy_draw/editor/widgets/editor_top_bar.dart';
import 'package:steamy_draw/editor/widgets/glass_canvas.dart';
import 'package:steamy_draw/editor/widgets/placing_bar.dart';
import 'package:steamy_draw/editor/widgets/text_sheet.dart';
import 'package:steamy_draw/resources.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadHandwriting);

  Widget penSettings(GlassController glass) => EditorSettings(
    glass: glass,
    tab: SettingsTab.pen,
    onTab: (_) {},
    onWrite: () {},
    steams: const SizedBox.shrink(),
  );

  group('the sheet', () {
    Writing? written;
    Writing? unfinished;

    Future<void> open(
      WidgetTester tester, {
      Size screen = const Size(320, 568),
      double keyboard = 0,
      Writing initial = (text: '', font: FingerFont.mikhak),
    }) async {
      written = unfinished = null;
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = screen
        ..viewInsets = FakeViewPadding(bottom: keyboard);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('fa'),
          supportedLocales: const [Locale('fa')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => written = await askWriting(
                context,
                initial: initial,
                onChanged: (writing) => unfinished = writing,
              ).answer,
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    Finder confirm() => find.byTooltip(AppTexts.putOnGlass);
    IconButton confirmButton(WidgetTester tester) =>
        tester.widget(find.widgetWithIcon(IconButton, Icons.check));

    testWidgets('gives the text in the chosen handwriting', (tester) async {
      await open(tester);
      expect(confirmButton(tester).onPressed, isNull);
      await tester.enterText(find.byType(TextField), ' سارا 😍❤️ ');
      await tester.pump();
      expect(find.text(AppTexts.notWritten('😍')), findsOneWidget);
      await tester.tap(find.bySemanticsLabel(AppTexts.handwritingPlaypen));
      await tester.pump();
      await tester.tap(confirm());
      await tester.pumpAndSettle();
      expect(written, (text: 'سارا \u2764', font: FingerFont.playpen));
    });

    testWidgets('has nothing to confirm for only emoji', (tester) async {
      await open(tester);
      await tester.enterText(find.byType(TextField), '😍😍');
      await tester.pump();
      expect(confirmButton(tester).onPressed, isNull);
    });

    testWidgets('says that there is no room for more', (tester) async {
      await open(tester);
      await tester.enterText(find.byType(TextField), 'ا' * 199);
      await tester.pump();
      expect(find.text(AppTexts.textIsFull), findsNothing);
      await tester.enterText(find.byType(TextField), 'ا' * 400);
      await tester.pump();
      expect(find.text(AppTexts.textIsFull), findsOneWidget);
      await tester.tap(confirm());
      await tester.pumpAndSettle();
      expect(written?.text, 'ا' * 200);
    });

    testWidgets('tells what was typed when left', (tester) async {
      await open(tester);
      await tester.enterText(find.byType(TextField), 'سا');
      await tester.tapAt(const Offset(160, 20));
      await tester.pumpAndSettle();
      expect(written, isNull);
      expect(unfinished?.text, 'سا');
    });

    testWidgets('writes English from the left', (tester) async {
      await open(tester, initial: (text: 'Love', font: FingerFont.mikhak));
      TextField field() => tester.widget(find.byType(TextField));
      expect(field().textDirection, TextDirection.ltr);
      await tester.enterText(find.byType(TextField), 'سارا Love');
      await tester.pump();
      expect(field().textDirection, TextDirection.rtl);
    });

    for (final (screen, keyboard) in const [
      (Size(320, 568), 290.0),
      (Size(280, 653), 320.0),
      (Size(640, 360), 210.0),
    ]) {
      testWidgets('stays above the keyboard on $screen', (tester) async {
        await open(
          tester,
          screen: screen,
          keyboard: keyboard,
          initial: (text: 'خیلی دوستت دارم 😍\n' * 4, font: FingerFont.playpen),
        );
        final visible =
            Offset.zero & Size(screen.width, screen.height - keyboard);
        for (final part in [find.byType(TextField), confirm()]) {
          final box = tester.getRect(part);
          expect(visible.contains(box.topLeft), isTrue, reason: '$box');
          expect(box.bottom, lessThanOrEqualTo(visible.bottom));
        }
        expect(
          tester.getSize(find.byWidget(confirmButton(tester))).height,
          greaterThanOrEqualTo(48),
        );
      });
    }
  });

  testWidgets('the finger size can be set on every width', (tester) async {
    final glass = GlassController(
      photo: (await tester.runAsync(
        () => solidImage(40, 30, const Color(0xFFFF0000)),
      ))!,
    );
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    for (final width in [280.0, 320.0, 359.0, 360.0, 640.0]) {
      tester.view.physicalSize = Size(width, 600);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              // As far from the edge as in the card.
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: penSettings(glass),
            ),
          ),
        ),
      );
      final slider = tester.getSize(find.byType(Slider).hitTestable());
      expect(slider.width, greaterThanOrEqualTo(120), reason: '$width');
      expect(slider.height, greaterThanOrEqualTo(48));
    }
  });

  testWidgets('all of the brush thumb can be dragged at both ends', (
    tester,
  ) async {
    final photo = await tester.runAsync(
      () => solidImage(400, 300, const Color(0xFFFF0000)),
    );
    final glass = GlassController(photo: photo!);
    addTearDown(glass.dispose);
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    for (final width in [280.0, 360.0, 640.0]) {
      tester.view.physicalSize = Size(width, 600);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              // As far from the edge as in the card.
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: penSettings(glass),
            ),
          ),
        ),
      );
      final slider = tester.getRect(find.byType(Slider).hitTestable());
      for (final (end, inwards) in [(0.0, 1.0), (1.0, -1.0)]) {
        final thumb = end == 0
            ? slider.centerLeft + const Offset(14, 0)
            : slider.centerRight - const Offset(14, 0);
        for (final grip in [-9.0, 0.0, 9.0]) {
          glass.brushSize = end;
          await tester.pump();
          await tester.dragFrom(
            thumb + Offset(grip, 0),
            Offset(inwards * 60, 0),
          );
          await tester.pump();
          expect(
            (glass.brushSize - end).abs(),
            greaterThan(0.1),
            reason: 'width $width, end $end, grip $grip',
          );
        }
      }
    }
  });

  testWidgets('starting over can be taken back', (tester) async {
    final photo = await tester.runAsync(
      () => solidImage(400, 300, const Color(0xFFFF0000)),
    );
    final glass = GlassController(photo: photo!);
    addTearDown(glass.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              EditorTopBar(glass: glass, onDone: () {}),
              penSettings(glass),
            ],
          ),
        ),
      ),
    );
    VoidCallback? action(IconData icon) => tester
        .widget<IconButton>(find.widgetWithIcon(IconButton, icon))
        .onPressed;
    glass.addMark(StrokeMark(width: 40, start: const Offset(50, 50)));
    await tester.pump();
    await tester.tap(find.text(AppTexts.startOver));
    await tester.pump();
    expect(glass.marks, isEmpty);
    final startOver = tester.widget<FilledButton>(
      find.ancestor(
        of: find.text(AppTexts.startOver),
        matching: find.bySubtype<FilledButton>(),
      ),
    );
    expect(startOver.onPressed, isNull);
    await tester.tap(find.byTooltip(AppTexts.undo));
    await tester.pump();
    expect(glass.marks, hasLength(1));
    expect(action(Icons.undo), isNotNull);
    expect(action(Icons.redo), isNotNull);
  });

  group('placing', () {
    late GlassController glass;

    Future<void> show(WidgetTester tester) async {
      await tester.runAsync(() async {
        glass = GlassController(
          photo: await solidImage(400, 300, const Color(0xFFFF0000)),
        );
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                Expanded(child: GlassCanvas(glass: glass)),
                PlacingBar(
                  glass: glass,
                  onEdit: () {},
                  onKeep: glass.confirmText,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.runAsync(() async {
        final shape = await TextShape.write(
          'سارا',
          FingerFont.mikhak,
          screen: const Size(800, 500),
        );
        glass.draftText(shape!);
      });
      await tester.pump();
      expect(glass.textDraft, isNotNull);
    }

    testWidgets('one finger moves the text and does not draw', (tester) async {
      await show(tester);
      final before = glass.textDraft!;
      await tester.dragFrom(const Offset(150, 100), const Offset(30, 40));
      final after = glass.textDraft!;
      expect(glass.marks, [after]);
      final moved = (after.center - before.center) * glass.viewScale;
      expect(moved.dx, closeTo(30, 0.01));
      expect(moved.dy, closeTo(40, 0.01));
      expect(after.width, before.width);
    });

    testWidgets('two fingers resize and turn the text, not the photo', (
      tester,
    ) async {
      await show(tester);
      final before = glass.textDraft!;
      final scale = glass.viewScale;
      final a = await tester.startGesture(const Offset(350, 270));
      final b = await tester.startGesture(const Offset(450, 270));
      await a.moveTo(const Offset(400, 195));
      await b.moveTo(const Offset(400, 345));
      final turned = glass.textDraft!;
      expect(turned.width, closeTo(before.width * 1.5, 0.01));
      expect(turned.angle, closeTo(1.5708, 0.001));
      expect(glass.viewScale, scale);
      // Letting one finger go leaves the text where it is.
      await b.up();
      await a.moveBy(const Offset(0, 0.01));
      expect((glass.textDraft!.center - turned.center).distance, lessThan(0.1));
      await a.up();
      expect(glass.marks, hasLength(1));
    });

    testWidgets('the bar keeps or cancels', (tester) async {
      await show(tester);
      await tester.tap(find.byTooltip(AppTexts.cancelText));
      await tester.pump();
      expect(glass.marks, isEmpty);
      await tester.runAsync(() async {
        glass.draftText(
          (await TextShape.write(
            'سارا',
            FingerFont.mikhak,
            screen: const Size(800, 500),
          ))!,
        );
      });
      await tester.pump();
      await tester.tap(find.byTooltip(AppTexts.keepText));
      expect(glass.textDraft, isNull);
      expect(glass.marks, hasLength(1));
      glass.clear();
      await tester.pump();
    });
  });
}
