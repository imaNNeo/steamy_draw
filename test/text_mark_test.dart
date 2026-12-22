import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steamy_draw/editor/engine/export_shape.dart';
import 'package:steamy_draw/editor/engine/finger_text.dart';
import 'package:steamy_draw/editor/engine/finished_picture.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_mark.dart';
import 'package:steamy_draw/editor/engine/glass_layers.dart';
import 'package:steamy_draw/editor/engine/glass_renderer.dart';
import 'package:steamy_draw/editor/engine/glass_shaders.dart';
import 'package:steamy_draw/editor/engine/writable_text.dart';

import 'helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(GlassShaders.load);
  setUpAll(loadHandwriting);

  const down = Offset(0, 1);
  const screen = Size(360, 480);
  late GlassController glass;

  setUp(() async {
    glass = GlassController(
      photo: await drawnImage(
        900,
        1200,
        (canvas) => canvas.drawPaint(
          Paint()
            ..shader = ui.Gradient.linear(
              Offset.zero,
              const Offset(900, 1200),
              const [Color(0xFFFF2000), Color(0xFF103050)],
            ),
        ),
      ),
      random: Random(1),
    )..viewScale = 0.4;
    addTearDown(() => glass.dispose());
  });

  Future<TextShape> write(
    String text, {
    FingerFont font = FingerFont.mikhak,
  }) async => (await TextShape.write(text, font, screen: screen))!;

  test('placed text is on the glass, and one undo step once kept', () async {
    glass.startStroke(const Offset(100, 100));
    glass.endStroke();
    glass.undo();
    glass.draftText(await write('سارا'));
    glass.moveText(glass.textDraft!.copyWith(angle: 0.3));
    glass.moveText(glass.textDraft!.copyWith(width: 20));
    expect(glass.marks, [glass.textDraft]);
    expect(glass.hasRunningDrops, isFalse);
    expect(glass.canRedo, isFalse);
    glass.cancelText();
    expect(glass.marks, isEmpty);
    expect(glass.canRedo, isTrue);

    glass.draftText(await write('سارا'));
    glass.confirmText();
    expect(glass.textDraft, isNull);
    expect(glass.canRedo, isFalse);
    expect(glass.hasRunningDrops, isTrue);
    glass.undo();
    expect(glass.marks, isEmpty);
    glass.redo();
    expect(glass.marks.single, isA<TextMark>());
  });

  test('changing the words keeps their place, turn and finger', () async {
    glass.draftText(await write('سارا'));
    glass.moveText(
      glass.textDraft!.copyWith(
        center: const Offset(400, 300),
        angle: 0.5,
        width: 21,
      ),
    );
    glass.draftText(await write('Love'));
    final draft = glass.textDraft!;
    expect(glass.marks, hasLength(1));
    expect(draft.shape.text, 'Love');
    expect(
      (draft.center, draft.angle, draft.width),
      (const Offset(400, 300), 0.5, 21),
    );
  });

  for (final font in FingerFont.values) {
    test('water leaves ${font.family} from inside its letters', () async {
      final shape = await write('دوستت دارم پژمان Love you', font: font);
      for (final (angle, way) in [
        (0.0, down),
        (0.7, down),
        (-2.0, down),
        (0.0, const Offset(1, 0)),
      ]) {
        final mark = TextMark(
          shape: shape,
          center: const Offset(450, 600),
          width: 14,
          angle: angle,
        );
        final path = mark.toPath();
        final sources = mark.dripSources(way);
        expect(sources.length, greaterThan(10));
        for (final source in sources) {
          expect(path.contains(source), isTrue, reason: '$angle $source');
          // Half a finger further down, the letter ends.
          expect(path.contains(source + way * 8), isFalse);
        }
      }
    });
  }

  test('water leaves the feet of letters, not their hollows', () async {
    final mark = TextMark(
      shape: await write('U'),
      center: const Offset(100, 100),
      width: 10,
    );
    final low = mark.dripSources(down).single;
    expect(low.dy, closeTo(mark.bounds.bottom - 5, 1));
    expect(mark.dripSources(-down), hasLength(2));
  });

  test('text stays on the photo, however far it is dragged', () async {
    final photo = Offset.zero & glass.photoSize;
    glass.draftText(await write('دوستت دارم'));
    for (final (center, width, angle) in [
      (const Offset(-5000, 9000), 10.0, 0.0),
      (const Offset(5000, -9000), 30.0, 1.2),
      (const Offset(450, 600), 4000.0, 0.4),
    ]) {
      glass.moveText(
        glass.textDraft!.copyWith(center: center, width: width, angle: angle),
      );
      final bounds = glass.textDraft!.bounds;
      expect(photo.inflate(0.01).contains(bounds.topLeft), isTrue);
      expect(photo.inflate(0.01).contains(bounds.bottomRight), isTrue);
    }
  });

  test('zoomed in, text can not be dragged out of sight', () async {
    glass
      ..viewScale = 1.2
      ..visibleArea = const Rect.fromLTWH(300, 500, 300, 400)
      ..draftText(await write('سارا'));
    final photo = Offset.zero & glass.photoSize;
    for (final angle in [0.0, 0.8]) {
      for (final far in const [
        Offset(5000, 0),
        Offset(-5000, 0),
        Offset(0, 5000),
        Offset(-5000, -5000),
      ]) {
        final draft = glass.textDraft!;
        glass.moveText(
          draft.copyWith(center: draft.center + far, angle: angle),
        );
        final TextMark(:center, :bounds) = glass.textDraft!;
        expect(glass.visibleArea.deflate(19).contains(center), isTrue);
        expect(photo.intersect(bounds), bounds);
      }
    }
  });

  test('long text wraps to a readable size inside the photo', () async {
    for (final text in ['خیلی دوستت دارم ' * 12, 'a' * 200, 'خ' * 200]) {
      glass.draftText(await write(text.trim()));
      final draft = glass.textDraft!;
      expect(draft.width * glass.viewScale, greaterThan(2.5));
      expect(draft.bounds.width, lessThan(900 * 0.87));
      expect(draft.bounds.height, lessThan(1200 * 0.61));
      glass.cancelText();
    }
    final short = await write('سارا');
    final bounds = short.path.getBounds();
    expect(bounds.width, greaterThan(bounds.height));
  });

  test('words are only broken when one alone is too long', () {
    double heightOf(String text, Size room) {
      final written = FingerText.fitted(text, FingerFont.playpen, room: room);
      addTearDown(written.dispose);
      return written.size.height;
    }

    const line = 145;
    expect(heightOf('دوستت دارم', const Size(200, 400)), closeTo(2 * line, 5));
    expect(heightOf('خوشبختانه', const Size(100, 400)), closeTo(line, 5));
    expect(heightOf('خ' * 200, const Size(300, 300)), greaterThan(4 * line));
  });

  test('hearts are drawn, and nothing at all gives no shape', () async {
    final alone = await write(heart);
    final bounds = alone.path.getBounds();
    // Only the line of the heart is wiped, not its middle.
    expect(bounds.width, inInclusiveRange(6, 9));
    expect(alone.path.contains(Offset.zero), isFalse);
    expect(await TextShape.write(' ', FingerFont.mikhak, screen: screen), null);
  });

  test('starting over drops a text being placed, and undo keeps out', () async {
    glass.addMark(StrokeMark(width: 40, start: const Offset(50, 50)));
    final drawn = glass.marks;
    glass.draftText(await write('سارا'));
    glass.clear();
    expect(glass.textDraft, isNull);
    expect(glass.marks, isEmpty);
    glass.draftText(await write('سارا'));
    glass.undo();
    expect(glass.marks, isEmpty);
    glass.undo();
    expect(glass.marks, drawn);
  });

  test('the screen shows what gets exported', () async {
    glass
      ..look = await beadedLook()
      ..fog = 1
      ..draftText(await write('دوستت دارم\nLove $heart'));
    var painted = 0;
    final layers = GlassLayers(glass, onPiecePainted: () => painted++);
    addTearDown(layers.dispose);

    Future<void> expectSame(String when) async {
      final exported = await FinishedPicture.of(glass)
          .render(ExportShape.original);
      final a = await bytesOf(exported);
      final b = await bytesOf(
        await drawnImage(
          900,
          1200,
          (canvas) => paintGlass(
            canvas,
            glass,
            layers,
            part: Offset.zero & glass.photoSize,
            scale: 1,
          ),
        ),
      );
      var sum = 0;
      for (var i = 0; i < a.length; i++) {
        sum += (a[i] - b[i]).abs();
      }
      expect(sum / a.length, lessThan(1), reason: when);
    }

    await expectSame('while placing');
    glass.confirmText();
    for (var i = 0; i < 60 * 60 && glass.hasRunningDrops; i++) {
      glass.tick(1 / 60);
    }
    await expectSame('kept');
    painted = 0;
    await expectSame('again');
    expect(painted, 0);

    // Inside a letter the photo is untouched.
    final mark = glass.marks.single;
    final spot = mark.dripSources(down).first;
    final exported = await FinishedPicture.of(glass)
        .render(ExportShape.original);
    final (x, y) = (spot.dx.round(), spot.dy.round());
    expect(await pixelAt(exported, x, y), await pixelAt(glass.photo, x, y));
  });
}
