import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/finished_picture.dart';
import 'package:steamy_draw/editor/engine/glass_mark.dart';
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
    final jpeg = await FinishedPicture.of(glass).toJpeg();
    final codec = await ui.instantiateImageCodec(jpeg);
    final image = (await codec.getNextFrame()).image;
    expect((image.width, image.height), (200, 100));
    final wiped = await pixelAt(image, 55, 50);
    final steamed = await pixelAt(image, 170, 20);
    expect(wiped.g, lessThan(0.05));
    expect(steamed.g, greaterThan(0.5));
  });

  test('a cancelled stroke leaves no trace, not even in redo', () {
    stroke(const Offset(10, 10), const Offset(50, 10));
    stroke(const Offset(10, 30), const Offset(50, 30));
    glass.undo();
    final before = glass.marks;
    glass.startStroke(const Offset(20, 20));
    glass.extendStroke(const Offset(90, 20));
    expect(glass.canRedo, isFalse);
    glass.cancelStroke();
    expect(glass.marks, before);
    expect(glass.canRedo, isTrue);
    glass.cancelStroke();
    expect(glass.marks, before);
  });

  test('starting over is one undo step', () {
    stroke(const Offset(10, 10), const Offset(50, 10));
    stroke(const Offset(10, 30), const Offset(50, 30));
    final first = glass.marks;
    final drops = [for (final mark in first) ...mark.drops];
    expect(drops, isNotEmpty);
    glass.clear();
    expect(glass.marks, isEmpty);
    expect(glass.canRedo, isFalse);
    glass.undo();
    expect(glass.marks, first);
    expect([for (final mark in glass.marks) ...mark.drops], drops);

    glass.redo();
    expect(glass.marks, isEmpty);
    expect(glass.canRedo, isFalse);
    stroke(const Offset(10, 60), const Offset(50, 60));
    final second = glass.marks;
    glass.clear();
    for (final (marks, canRedo) in [
      (second, true),
      (const <GlassMark>[], true),
      (first, true),
      (first.take(1), true),
      (const <GlassMark>[], true),
    ]) {
      glass.undo();
      expect(glass.marks, marks);
      expect(glass.canRedo, canRedo);
    }
    expect(glass.canUndo, isFalse);
    for (final marks in [
      first.take(1),
      first,
      const <GlassMark>[],
      second,
      const <GlassMark>[],
    ]) {
      glass.redo();
      expect(glass.marks, marks);
    }
    expect(glass.canRedo, isFalse);
  });

  test('starting over with nothing drawn is no step', () {
    stroke(const Offset(10, 10), const Offset(50, 10));
    glass.undo();
    glass.clear();
    expect(glass.canUndo, isFalse);
    expect(glass.canRedo, isTrue);
  });

  test('starting over in the middle of a stroke keeps it for undo', () {
    stroke(const Offset(10, 10), const Offset(50, 10));
    glass.startStroke(const Offset(20, 20));
    glass.clear();
    expect(glass.activeStroke, isNull);
    expect(glass.marks, isEmpty);
    glass.undo();
    expect(glass.marks, hasLength(2));
  });

  test('a stroke entirely beside the photo is not an undo step', () {
    stroke(const Offset(-80, 10), const Offset(-90, 50));
    expect(glass.canUndo, isFalse);
    stroke(const Offset(-80, 10), const Offset(50, 50));
    expect(glass.canUndo, isTrue);
  });

  test('undo during a stroke takes back that stroke', () {
    stroke(const Offset(10, 10), const Offset(50, 10));
    glass.startStroke(const Offset(20, 20));
    glass.undo();
    glass.extendStroke(const Offset(90, 20));
    expect(glass.marks, hasLength(1));
    expect(glass.canRedo, isTrue);
  });

  test('the brush keeps its size on screen when zoomed', () {
    glass.viewScale = 0.5;
    final fitted = glass.strokeWidth;
    glass.viewScale = 2;
    expect(glass.strokeWidth * 4, fitted);
  });

  test('down on screen follows the phone, not the interface', () {
    expect(screenGravity(0, 9.8, turned: false).dy, greaterThan(9));
    expect(screenGravity(9.8, 0, turned: true).dy, greaterThan(9));
    expect(screenGravity(-9.8, 0, turned: true).dy, greaterThan(9));
    expect(screenGravity(0, 0.1, turned: false), const Offset(0, 1));
    // A tablet upside down, and a phone that keeps its screen as it was.
    expect(
      screenGravity(0, -9.8, turned: false, anyWayUp: true).dy,
      greaterThan(9),
    );
    expect(screenGravity(0, -9.8, turned: false).dy, lessThan(-9));
  });
}
