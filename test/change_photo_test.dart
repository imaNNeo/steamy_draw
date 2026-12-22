import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:steamy_draw/editor/engine/finger_text.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_mark.dart';
import 'package:steamy_draw/editor/engine/photo_loader.dart';

import 'helpers.dart';

const red = Color(0xFFFF0000), blue = Color(0xFF0000FF);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadHandwriting);

  Future<GlassController> glassOf(int width, int height) async =>
      GlassController(photo: await solidImage(width, height, red));

  void draw(GlassController glass, List<Offset> points) {
    glass.startStroke(points.first);
    points.skip(1).forEach(glass.extendStroke);
    glass.endStroke();
  }

  test('a photo turns clockwise, pixel by pixel', () async {
    final photo = await drawnImage(30, 20, (canvas) {
      canvas.drawPaint(Paint()..color = red);
      canvas.drawRect(const Rect.fromLTWH(0, 0, 1, 20), Paint()..color = blue);
    });
    final turned = await turnPhoto(photo);
    expect((turned.width, turned.height), (20, 30));
    for (final x in [0, 19]) {
      expect(await pixelAt(turned, x, 0), blue);
      expect(await pixelAt(turned, x, 1), red);
      expect(await pixelAt(turned, x, 29), red);
    }
  });

  test('a small drawing keeps its size, in the middle', () async {
    final glass = await glassOf(300, 400);
    draw(glass, const [Offset(140, 190), Offset(180, 230)]);
    final before = glass.marks.single.bounds;
    glass.changePhoto(await solidImage(400, 300, red));
    final after = glass.marks.single.bounds;
    expect(after.size, within(distance: 0.01, from: before.size));
    expect(
      after.center - const Offset(200, 150),
      within(distance: 0.01, from: before.center - const Offset(150, 200)),
    );
  });

  test('a large drawing fits the other way and gets its size back', () async {
    final glass = await glassOf(300, 400);
    draw(glass, const [Offset(40, 30), Offset(150, 200), Offset(260, 370)]);
    final before = glass.marks.single.bounds;
    for (var i = 0; i < 3; i++) {
      glass.changePhoto(await solidImage(400, 300, red));
      final wide = glass.marks.single.bounds;
      expect(wide.top, greaterThanOrEqualTo(-0.01));
      expect(wide.bottom, lessThanOrEqualTo(300.01));
      glass.changePhoto(await solidImage(300, 400, red));
      expect(glass.marks.single.bounds, within(distance: 0.01, from: before));
    }
  });

  test('undo, redo and starting over still work after a turn', () async {
    final glass = await glassOf(300, 400);
    draw(glass, const [Offset(100, 20), Offset(200, 380)]);
    glass.clear();
    draw(glass, const [Offset(20, 200), Offset(280, 200)]);
    draw(glass, const [Offset(50, 100), Offset(90, 100)]);
    glass.undo();
    glass.changePhoto(await solidImage(400, 300, red));
    final photo = (Offset.zero & glass.photoSize).inflate(0.01);
    glass.redo();
    expect(glass.marks, hasLength(2));
    glass
      ..undo()
      ..undo()
      ..undo();
    final first = glass.marks.single.bounds;
    expect(photo.expandToInclude(first), photo);
    expect(glass.canUndo, isTrue);
  });

  test('text stays upright and the water runs on', () async {
    final glass = await glassOf(300, 400);
    final shape = await TextShape.write(
      'Love',
      FingerFont.mikhak,
      screen: const Size(300, 400),
    );
    glass
      ..draftText(shape!)
      ..confirmText();
    for (var i = 0; i < 40; i++) {
      glass.tick(0.02);
    }
    final drops = glass.marks.single.drops.length;
    glass.changePhoto(await solidImage(400, 300, red));
    final text = glass.marks.single as TextMark;
    expect(text.angle, 0);
    expect(text.drops, hasLength(drops));
    expect(glass.hasRunningDrops, isTrue);
    for (var i = 0; i < 3000 && glass.hasRunningDrops; i++) {
      glass.tick(0.02);
    }
    expect(glass.hasRunningDrops, isFalse);
  });

  test('another photo of another size takes the drawing along', () async {
    final glass = await glassOf(300, 400);
    draw(glass, const [Offset(75, 100), Offset(225, 300)]);
    glass.changePhoto(await solidImage(3000, 4000, red));
    final stroke = glass.marks.single as StrokeMark;
    expect(
      stroke.points.first,
      within(distance: 0.1, from: const Offset(750, 1000)),
    );
    expect(
      stroke.points.last,
      within(distance: 0.1, from: const Offset(2250, 3000)),
    );
  });
}
