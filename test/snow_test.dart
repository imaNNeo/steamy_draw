import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steamy_draw/snow/snow_controller.dart';
import 'package:steamy_draw/snow/snow_crumbs.dart';
import 'package:steamy_draw/snow/snow_field.dart';
import 'package:steamy_draw/snow/snow_kind.dart';
import 'package:steamy_draw/snow/snow_painter.dart';
import 'package:steamy_draw/snow/snow_view.dart';
import 'package:steamy_draw/snow/sound/snow_crunch.dart';

import 'helpers.dart';

void main() {
  for (final kind in SnowKind.values) {
    test('A finger clears ${kind.name} and piles it up beside', () {
      final field = SnowField(120, 120, kind);
      final before = field.at(60, 42);
      expect(field.wipe(20, 60, 100, 60, 14), greaterThan(0));
      while (!field.isResting) {
        field.settle();
      }
      var bare = 0.0;
      for (var x = 30; x < 90; x++) {
        bare += field.at(x + 0.0, 60) / 60;
      }
      expect(bare, lessThan(0.03));
      expect(field.at(60, 42), greaterThan(before));
      expect(field.heights.every((h) => h >= 0 && h <= 1), isTrue);
    });
  }

  for (final kind in SnowKind.values) {
    test('Rubbing on in ${kind.name} cleans, and never adds snow', () {
      final field = SnowField(200, 200, kind);
      double all() => field.heights.fold(0, (sum, height) => sum + height);
      var before = all();
      for (var time = 0; time < 5; time++) {
        for (var y = 70.0; y <= 130; y += 15) {
          field.wipe(60, y, 140, y, 18);
          field.wipe(140, y, 60, y, 18);
          final after = all();
          expect(after, lessThanOrEqualTo(before + 0.01));
          before = after;
          field.settle();
        }
      }
      while (!field.isResting) {
        field.settle();
      }
      for (var y = 70.0; y <= 130; y += 3) {
        for (var x = 65.0; x <= 135; x += 3) {
          expect(field.at(x, y), lessThan(0.03));
        }
      }
    });
  }

  test('Wet snow leaves drops on bare glass, which come to rest', () {
    final snow = SnowController(random: Random(4))
      ..snowIn(kind: SnowKind.wet, size: const Size(390, 800));
    void rub(double y) {
      snow.touch(Offset(60, y));
      for (var x = 70.0; x <= 320; x += 10) {
        snow.wipe(Offset(x, y), 0.016);
        snow.tick(0.016);
      }
      snow.lift();
    }

    for (var y = 100.0; y <= 500; y += 20) {
      rub(y);
    }
    var lowest = 0.0;
    var frames = 0;
    while (snow.isMoving) {
      snow.tick(0.016);
      for (final drop in snow.drops) {
        if (drop.isRunning) lowest = max(lowest, drop.head.dy);
      }
      expect(++frames, lessThan(3000));
    }
    expect(lowest, greaterThan(250));
    expect(snow.drops.length, inInclusiveRange(10, 110));
    final sizes = [for (final drop in snow.drops) drop.size]..sort();
    expect(sizes.last, greaterThan(sizes.first * 2));

    // A finger takes them along, and new snow covers them.
    final before = snow.drops.toSet();
    rub(300);
    for (var i = 0; i < 20; i++) {
      snow.tick(0.016);
    }
    final after = snow.drops.toSet();
    for (final drop in before) {
      final place = drop.head;
      if ((place.dy - 300).abs() < 8 && place.dx > 70 && place.dx < 310) {
        expect(after, isNot(contains(drop)));
      }
    }
    snow.startOver();
    expect(snow.drops, isEmpty);
    snow.dispose();
  });

  test('There is no water on powder', () {
    final snow = SnowController(random: Random(4))
      ..snowIn(kind: SnowKind.powder, size: const Size(390, 800))
      ..touch(const Offset(60, 200));
    for (var x = 70.0; x <= 320; x += 10) {
      snow.wipe(Offset(x, 200), 0.016);
    }
    snow.lift();
    while (snow.isMoving) {
      snow.tick(0.016);
      expect(snow.drops, isEmpty);
    }
    snow.dispose();
  });

  test('Saved snow comes back', () {
    final field = SnowField(60, 60, SnowKind.wet);
    final before = field.heights.toList(), saved = field.save();
    field
      ..wipe(10, 10, 50, 50, 8)
      ..restore(saved);
    for (var i = 0; i < before.length; i++) {
      expect(field.heights[i], closeTo(before[i], 1e-4));
    }
  });

  test('Whatever falls is gone in the end', () {
    final random = Random(1);
    final field = SnowField(200, 300, SnowKind.wet);
    final crumbs = SnowCrumbs(field, SnowKind.wet, random);
    for (var x = 40.0; x < 160; x += 4) {
      final loose = field.wipe(x - 4, 100, x, 100, 14);
      crumbs.fly(x, 100, 300, 0, 14, loose);
    }
    expect(crumbs.all, isNotEmpty);
    for (var i = 0; i < 700; i++) {
      crumbs.move(1 / 60);
    }
    expect(crumbs.all, isEmpty);
  });

  test('Undo takes back one line', () {
    final snow = SnowController(random: Random(1))
      ..snowIn(kind: SnowKind.powder, size: const Size(300, 600));
    expect(snow.canUndo, isFalse);
    snow
      ..touch(const Offset(50, 300))
      ..wipe(const Offset(250, 300), 0.1)
      ..lift();
    expect(snow.canUndo, isTrue);
    snow.undo();
    expect(snow.canUndo, isFalse);
    snow.dispose();
  });

  test('The crunch is neither silent nor cut off', () {
    for (final kind in SnowKind.values) {
      final crunch = makeCrunch(kind, 8000);
      final loudest = crunch.map((v) => v.abs()).reduce(max);
      expect(loudest, inExclusiveRange(0.1, 1.45));
    }
  });

  testWidgets('A wiped line shows the photo, the rest is white', (
    tester,
  ) async {
    await tester.runAsync(() async {
      const size = Size(300, 600);
      final tools = await SnowTools.load();
      final photo = await SnowyPhoto.of(
        await solidImage(300, 600, const Color(0xFFC00000)),
      );
      for (final kind in [SnowKind.powder, SnowKind.wet]) {
        final snow = SnowController(random: Random(1))
          ..snowIn(kind: kind, size: size)
          ..touch(const Offset(40, 300));
        for (var x = 50.0; x <= 260; x += 10) {
          snow.wipe(Offset(x, 300), 0.016);
        }
        snow.tick(0.016);
        while (snow.picture == null) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
        await Future<void>.delayed(const Duration(milliseconds: 50));
        final image = await drawnImage(
          300,
          600,
          (canvas) => SnowPainter(
            snow: snow,
            photo: photo,
            tools: tools,
            pixelRatio: 1,
          ).paint(canvas, size),
        );
        final white = await pixelAt(image, 150, 100);
        expect(white.g, greaterThan(0.6), reason: '$kind');
        // Not a single spot: there may be a drop of water or a trace of snow.
        var red = 0.0, green = 0.0;
        for (var x = 100; x < 200; x += 5) {
          final wiped = await pixelAt(image, x, 303);
          red += wiped.r / 20;
          green += wiped.g / 20;
        }
        expect(red, greaterThan(0.25), reason: '$kind');
        expect(green, lessThan(0.2), reason: '$kind');
        snow.dispose();
      }
      photo.dispose();
      tools.dispose();
    });
  });

  testWidgets('No frames are made once the snow lies still', (tester) async {
    late final SnowTools tools;
    late final SnowyPhoto photo;
    await tester.runAsync(() async {
      tools = await SnowTools.load();
      photo = await SnowyPhoto.of(
        await solidImage(30, 60, const Color(0xFFC00000)),
      );
    });
    final snow = SnowController(random: Random(1));
    await tester.pumpWidget(SnowView(snow: snow, photo: photo, tools: tools));
    expect(tester.binding.hasScheduledFrame, isFalse);
    final finger = await tester.startGesture(const Offset(200, 300));
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(20, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(tester.binding.hasScheduledFrame, isTrue);
    await finger.up();
    // Fails if that never ends.
    await tester.pumpAndSettle(const Duration(milliseconds: 16));
    expect(snow.canUndo, isTrue);
    await tester.pumpWidget(const SizedBox());
    snow.dispose();
    photo.dispose();
    tools.dispose();
  });
}
