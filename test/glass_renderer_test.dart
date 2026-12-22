import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steamy_draw/editor/engine/glass_cache.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/export_shape.dart';
import 'package:steamy_draw/editor/engine/finished_picture.dart';
import 'package:steamy_draw/editor/engine/glass_renderer.dart';
import 'package:steamy_draw/editor/engine/steam_look.dart';

import 'helpers.dart';

const _renderer = GlassRenderer();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<GlassController> glassOver(
    void Function(Canvas canvas) photo, {
    SteamLook? look,
    int scale = 1,
  }) async {
    final glass = GlassController(
      photo: await drawnImage(400 * scale, 300 * scale, (canvas) {
        canvas.scale(scale.toDouble());
        photo(canvas);
      }),
      random: Random(1),
    )..look = look ?? await beadedLook();
    addTearDown(glass.dispose);
    return glass;
  }

  /// Left half black, right half white.
  void halves(Canvas canvas) => canvas
    ..drawColor(const Color(0xFFFFFFFF), BlendMode.src)
    ..drawRect(const Rect.fromLTWH(0, 0, 200, 300), Paint());

  void rainbow(Canvas canvas) => canvas.drawPaint(
    Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        const Offset(400, 300),
        const [Color(0xFFFF2000), Color(0xFF103050), Color(0xFF20E040)],
        const [0, 0.5, 1],
      ),
  );

  Future<ui.Image> export(GlassController glass) =>
      FinishedPicture.of(glass).render(ExportShape.original);

  Future<ui.Image> screen(GlassController glass, GlassCache cache) =>
      drawnImage(
        glass.photo.width,
        glass.photo.height,
        (canvas) => _renderer.paint(canvas, glass, cache: cache),
      );

  void stroke(GlassController glass, List<Offset> points) {
    glass.startStroke(points.first);
    points.skip(1).forEach(glass.extendStroke);
    glass.endStroke();
  }

  void letWaterRest(GlassController glass) {
    for (var i = 0; i < 60 * 60 && glass.hasRunningDrops; i++) {
      glass.tick(1 / 60);
    }
    expect(glass.hasRunningDrops, isFalse);
  }

  Future<void> settle(GlassCache cache) async {
    // The first round only notes the steam settings, the second saves them.
    await cache.update(_renderer);
    await cache.update(_renderer);
  }

  Future<int> biggestDifference(ui.Image a, ui.Image b) async {
    final (x, y) = (await bytesOf(a), await bytesOf(b));
    expect(x.length, y.length);
    var biggest = 0;
    for (var i = 0; i < x.length; i++) {
      biggest = max(biggest, (x[i] - y[i]).abs());
    }
    return biggest;
  }

  test('a wiped spot is exactly the photo, also where strokes cross', () async {
    final glass = await glassOver(rainbow);
    glass.fog = 1;
    glass.startStroke(const Offset(100, 150));
    glass.extendStroke(const Offset(300, 150));
    // Not lifting the finger keeps drops out of the picture.
    final one = await export(glass);
    expect(await pixelAt(one, 200, 150), await pixelAt(glass.photo, 200, 150));
    glass.endStroke();
    for (final mark in glass.marks) {
      mark.drops.clear();
    }
    glass.startStroke(const Offset(200, 60));
    glass.extendStroke(const Offset(200, 240));
    final crossed = await export(glass);
    for (var x = 110; x <= 290; x += 10) {
      expect(
        await pixelAt(crossed, x, 150),
        await pixelAt(glass.photo, x, 150),
        reason: 'x $x',
      );
    }
  });

  test('steam puts the photo out of focus', () async {
    final glass = await glassOver(
      halves,
      look: const SteamLook(slug: 'plain', style: SteamStyle(patchiness: 0)),
    );
    for (final fog in [0.0, 0.5, 1.0]) {
      glass.fog = fog;
      final image = await export(glass);
      final across = [
        for (var x = 170; x <= 230; x++) (await pixelAt(image, x, 150)).r,
      ];
      final whole = across.last - across.first;
      expect(whole, greaterThan(0.05));
      for (var i = 1; i < across.length; i++) {
        expect(across[i] - across[i - 1], lessThan(whole * 0.4));
      }
    }
  });

  test('more fog is brighter everywhere on a dark photo', () async {
    final glass = await glassOver(
      (canvas) => canvas.drawColor(const Color(0xFF101010), BlendMode.src),
      look: const SteamLook(slug: 'plain'),
    );
    List<int>? before;
    for (var fog = 0.0; fog <= 1; fog += 0.1) {
      glass.fog = fog;
      final now = await bytesOf(await export(glass));
      if (before != null) {
        for (var i = 0; i < now.length; i += 4) {
          expect(now[i], greaterThanOrEqualTo(before[i]));
        }
        expect(now[0], greaterThan(before[0]));
      }
      before = now;
    }
  });

  test('colourful wet glass does not colour the photo', () async {
    final glass = await glassOver(
      (canvas) => canvas.drawColor(const Color(0xFF808080), BlendMode.src),
      look: await beadedLook(style: const SteamStyle(tint: Color(0xFFC0C0C0))),
    );
    final bytes = await bytesOf(await export(glass));
    for (var i = 0; i < bytes.length; i += 4) {
      expect((bytes[i] - bytes[i + 2]).abs(), lessThan(4));
    }
  });

  test('gathered steam leaves the rest of the glass clear', () async {
    Future<(Color, Color)> middleAndCorner(double gather) async {
      final glass = await glassOver(
        (canvas) => canvas.drawColor(const Color(0xFF101010), BlendMode.src),
        look: SteamLook(
          slug: 'x',
          style: SteamStyle(gather: gather),
        ),
      );
      final image = await export(glass);
      return (await pixelAt(image, 200, 150), await pixelAt(image, 2, 2));
    }

    const photo = Color(0xFF101010);
    final (breath, clearCorner) = await middleAndCorner(-1);
    expect(breath.r, greaterThan(photo.r + 0.3));
    expect(clearCorner, photo);
    final (clearMiddle, ice) = await middleAndCorner(1);
    expect(clearMiddle, photo);
    expect(ice.r, greaterThan(photo.r + 0.3));
  });

  test('undo restores the steam exactly', () async {
    final glass = await glassOver(rainbow);
    final cache = GlassCache(glass);
    addTearDown(cache.dispose);
    stroke(glass, const [Offset(50, 60), Offset(350, 80)]);
    letWaterRest(glass);
    await settle(cache);
    final before = await screen(glass, cache);
    stroke(glass, const [Offset(60, 40), Offset(200, 220), Offset(330, 30)]);
    letWaterRest(glass);
    await settle(cache);
    expect(
      await biggestDifference(before, await screen(glass, cache)),
      greaterThan(50),
    );
    glass.undo();
    await settle(cache);
    expect(await biggestDifference(before, await screen(glass, cache)), 0);
    glass.undo();
    final steam = await export(glass);
    glass.look = await beadedLook();
    expect(await biggestDifference(steam, await export(glass)), 0);
  });

  test('the screen shows what gets exported', () async {
    final glass = await glassOver(rainbow, scale: 3);
    final cache = GlassCache(glass);
    addTearDown(cache.dispose);

    Future<void> expectSame(String when) async {
      final difference = await biggestDifference(
        await screen(glass, cache),
        await export(glass),
      );
      expect(difference, lessThanOrEqualTo(56), reason: when);
      final a = await bytesOf(await screen(glass, cache));
      final b = await bytesOf(await export(glass));
      var sum = 0;
      for (var i = 0; i < a.length; i++) {
        sum += (a[i] - b[i]).abs();
      }
      expect(sum / a.length, lessThan(1.5), reason: when);
    }

    await expectSame('untouched');
    stroke(glass, const [Offset(180, 120), Offset(600, 660), Offset(990, 90)]);
    await expectSame('while water runs');
    letWaterRest(glass);
    await settle(cache);
    expect(glass.marks.every(cache.holds), isTrue);
    await expectSame('saved');
    stroke(glass, const [Offset(120, 600), Offset(1080, 300)]);
    glass.startStroke(const Offset(300, 750));
    glass.extendStroke(const Offset(900, 750));
    await expectSame('saved and live together');
    expect(cache.holds(glass.activeStroke!), isFalse);
    glass.cancelStroke();
    glass.undo();
    await expectSame('after undo');
    glass.redo();
    glass.fog = 0.2;
    await expectSame('after redo with less fog');
    glass.clear();
    await expectSame('after clear');
  });

  test('an undo while the cache is still saving wins', () async {
    final glass = await glassOver(rainbow);
    final cache = GlassCache(glass);
    addTearDown(cache.dispose);
    stroke(glass, const [Offset(60, 40), Offset(200, 220)]);
    letWaterRest(glass);
    final saving = cache.update(_renderer);
    glass.undo();
    await saving;
    final clean = await export(glass);
    expect(
      await biggestDifference(await screen(glass, cache), clean),
      lessThanOrEqualTo(3),
    );
  });
}
