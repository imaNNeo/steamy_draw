import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_exporter.dart';
import 'package:steamy_draw/editor/engine/glass_mark.dart';
import 'package:steamy_draw/editor/engine/glass_viewport.dart';
import 'package:steamy_draw/editor/widgets/gravity_listener.dart';

import 'helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late GlassController glass;

  setUp(() async {
    glass = GlassController(
      photo: await solidImage(200, 100, const Color(0xFFFF0000)),
      random: Random(1),
    );
  });

  void stroke(Offset from, Offset to) {
    glass.startStroke(from);
    glass.extendStroke(to);
    glass.endStroke();
  }

  test('undo and redo move one stroke at a time', () {
    stroke(const Offset(10, 10), const Offset(50, 10));
    stroke(const Offset(10, 30), const Offset(50, 30));
    glass.undo();
    expect(glass.marks, hasLength(1));
    glass.redo();
    expect(glass.marks, hasLength(2));
    glass.undo();
    stroke(const Offset(10, 60), const Offset(50, 60));
    expect(glass.canRedo, isFalse);
  });

  test('water runs down and comes to rest', () {
    stroke(const Offset(10, 10), const Offset(150, 10));
    final drop = glass.marks.single.drops.first;
    final startY = drop.head.dy;
    for (var i = 0; i < 60 * 60 && glass.hasRunningDrops; i++) {
      glass.tick(1 / 60);
    }
    expect(glass.hasRunningDrops, isFalse);
    expect(drop.head.dy, greaterThan(startY));
  });

  test('wiping reveals the photo and leaves the rest steamed', () async {
    glass.look = await whiteLook();
    glass.fog = 1;
    glass.addMark(
      StrokeMark(width: 40, start: const Offset(50, 50))
        ..points.add(const Offset(60, 50)),
    );
    final png = await const GlassExporter().export(glass);
    final codec = await ui.instantiateImageCodec(png);
    final image = (await codec.getNextFrame()).image;
    expect((image.width, image.height), (200, 100));
    final wiped = await pixelAt(image, 55, 50);
    final steamed = await pixelAt(image, 170, 20);
    expect(wiped.g, lessThan(0.05));
    expect(steamed.g, greaterThan(0.5));
  });

  test('viewport shows the whole photo and maps back and forth', () {
    final viewport = GlassViewport.fit(
      photo: const Size(1000, 2000),
      view: const Size(400, 400),
    );
    expect(viewport.toView(Offset.zero), const Offset(100, 0));
    expect(viewport.toView(const Offset(1000, 2000)), const Offset(300, 400));
    expect(viewport.toPhoto(const Offset(200, 200)), const Offset(500, 1000));
  });

  test('down on screen follows the phone, not the interface', () {
    expect(screenGravity(0, 9.8, landscape: false).dy, greaterThan(9));
    expect(screenGravity(9.8, 0, landscape: true).dy, greaterThan(9));
    expect(screenGravity(-9.8, 0, landscape: true).dy, greaterThan(9));
    expect(screenGravity(0, 0.1, landscape: false), const Offset(0, 1));
  });
}
