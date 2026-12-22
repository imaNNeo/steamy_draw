import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steamy_draw/data/datasource/local/bundled_data_source.dart';
import 'package:steamy_draw/editor/engine/glass_check.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/export_shape.dart';
import 'package:steamy_draw/editor/engine/finished_picture.dart';
import 'package:steamy_draw/editor/engine/glass_layers.dart';
import 'package:steamy_draw/editor/engine/glass_renderer.dart';
import 'package:steamy_draw/editor/engine/glass_shaders.dart';
import 'package:steamy_draw/editor/engine/steam_look.dart';

import 'helpers.dart';

/// What a phone shows of [glass], frame by frame.
class _Screen {
  _Screen(this.glass, {this.scale = 1}) {
    addTearDown(_layers.dispose);
  }

  final GlassController glass;

  /// Screen pixels per photo pixel.
  final double scale;
  late final GlassLayers _layers = GlassLayers(
    glass,
    onPiecePainted: () => _painted++,
  );
  int _painted = 0;

  void _paint(Canvas canvas) {
    canvas.scale(scale);
    paintGlass(
      canvas,
      glass,
      _layers,
      part: Offset.zero & glass.photoSize,
      scale: scale,
    );
  }

  Future<ui.Image> image() => drawnImage(
    (glass.photo.width * scale).round(),
    (glass.photo.height * scale).round(),
    _paint,
  );

  /// Shows one frame and returns how many strokes, texts and trails it had to
  /// paint, rather than take them from an earlier picture.
  int cost() {
    _painted = 0;
    final recorder = ui.PictureRecorder();
    _paint(Canvas(recorder));
    recorder.endRecording().dispose();
    return _painted;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(GlassShaders.load);

  Future<GlassController> glassOver(
    void Function(Canvas canvas) photo, {
    SteamLook? look,
    int scale = 1,
    int seed = 1,
  }) async {
    final glass = GlassController(
      photo: await drawnImage(400 * scale, 300 * scale, (canvas) {
        canvas.scale(scale.toDouble());
        photo(canvas);
      }),
      random: Random(seed),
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

  test('gathered steam leaves only a haze on the rest of the glass', () async {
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
    void expectHaze(Color thin, Color thick) {
      expect(thin.r, greaterThan(photo.r + 0.08));
      expect(thin.r, lessThan(photo.r + (thick.r - photo.r) * 0.45));
    }

    final (breath, thinCorner) = await middleAndCorner(-1);
    expect(breath.r, greaterThan(photo.r + 0.3));
    expectHaze(thinCorner, breath);
    final (thinMiddle, ice) = await middleAndCorner(1);
    expect(ice.r, greaterThan(photo.r + 0.3));
    expectHaze(thinMiddle, ice);
  });

  group('a wiped line shows with every bundled steam on', () {
    for (final shade in [0x00, 0x40, 0x80, 0xFF]) {
      test('a photo of shade $shade', () async {
        final steams = (await BundledDataSource().getAppData()).steams;
        for (final steam in steams) {
          final texture = steam.landscape;
          final glass = await glassOver(
            (canvas) => canvas.drawColor(
              Color.fromARGB(255, shade, shade, shade),
              BlendMode.src,
            ),
            scale: 2,
            look: SteamLook(
              slug: steam.slug,
              style: steam.style,
              texture: texture == null ? null : await imageFrom(texture),
            ),
          );
          final before = await bytesOf(await export(glass));
          for (final y in [30.0, 300.0, 570.0]) {
            stroke(glass, [Offset(20, y), Offset(780, y)]);
            glass.marks.last.drops.clear();
          }
          final after = await bytesOf(await export(glass));
          for (final y in [30, 300, 570]) {
            // In pieces, so that no part of the line can go missing.
            for (var left = 40; left < 760; left += 72) {
              var inside = 0, contour = 0;
              for (var x = left; x < left + 72; x++) {
                var most = 0;
                for (var row = y - 24; row < y + 24; row++) {
                  final i = (row * 800 + x) * 4;
                  final change = [
                    for (var c = i; c < i + 3; c++)
                      (before[c] - after[c]).abs(),
                  ].reduce(max);
                  most = max(most, change);
                  if ((row - y).abs() < 10) inside += change;
                }
                contour += most;
              }
              final reason = '${steam.slug} at $left, $y';
              expect(inside / (72 * 19), greaterThan(5), reason: reason);
              expect(contour / 72, greaterThan(20), reason: reason);
            }
          }
        }
      });
    }
  });

  test('undo restores the steam exactly', () async {
    final glass = await glassOver(rainbow);
    final screen = _Screen(glass);
    stroke(glass, const [Offset(50, 60), Offset(350, 80)]);
    letWaterRest(glass);
    final before = await screen.image();
    stroke(glass, const [Offset(60, 40), Offset(200, 220), Offset(330, 30)]);
    letWaterRest(glass);
    expect(
      await biggestDifference(before, await screen.image()),
      greaterThan(50),
    );
    glass.undo();
    expect(await biggestDifference(before, await screen.image()), 0);
    glass.undo();
    final steam = await export(glass);
    glass.look = await beadedLook();
    expect(await biggestDifference(steam, await export(glass)), 0);
  });

  /// How far two pictures are apart on average, and in the worst spot of 4 by
  /// 4 pixels. Scaling the cache moves single pixels of an edge either way,
  /// which cancels out in a spot, unlike something missing or out of place.
  Future<({double mean, double worstSpot})> compare(
    ui.Image a,
    ui.Image b,
  ) async {
    final (x, y) = (await bytesOf(a), await bytesOf(b));
    expect(x.length, y.length);
    var sum = 0;
    for (var i = 0; i < x.length; i++) {
      sum += (x[i] - y[i]).abs();
    }
    var worst = 0;
    for (var top = 0; top + 4 <= a.height; top += 2) {
      for (var left = 0; left + 4 <= a.width; left += 2) {
        for (var channel = 0; channel < 3; channel++) {
          var spot = 0;
          for (var row = top; row < top + 4; row++) {
            final start = (row * a.width + left) * 4 + channel;
            for (var i = start; i < start + 16; i += 4) {
              spot += x[i] - y[i];
            }
          }
          worst = max(worst, spot.abs());
        }
      }
    }
    return (mean: sum / x.length, worstSpot: worst / 16);
  }

  Future<void> expectScreenIsExport(_Screen screen, String when) async {
    final difference = await compare(
      await screen.image(),
      await export(screen.glass),
    );
    expect(difference.worstSpot, lessThanOrEqualTo(30), reason: when);
    expect(difference.mean, lessThan(1), reason: when);
  }

  for (var seed = 1; seed <= 4; seed++) {
    test('the screen shows what gets exported, water $seed', () async {
      final glass = await glassOver(rainbow, scale: 3, seed: seed);
      final screen = _Screen(glass);
      Future<void> expectSame(String when) =>
          expectScreenIsExport(screen, when);

      await expectSame('untouched');
      stroke(glass, const [
        Offset(180, 120),
        Offset(600, 660),
        Offset(990, 90),
      ]);
      await expectSame('while water runs');
      glass.viewScale = 3;
      stroke(glass, const [Offset(200, 500), Offset(700, 450)]);
      glass.viewScale = 1;
      letWaterRest(glass);
      screen.cost();
      expect(screen.cost(), 0);
      await expectSame('saved');
      stroke(glass, const [Offset(120, 600), Offset(1080, 300)]);
      glass.startStroke(const Offset(300, 750));
      glass.extendStroke(const Offset(900, 750));
      await expectSame('saved and live together');
      glass.cancelStroke();
      glass.undo();
      await expectSame('after undo');
      glass.redo();
      glass.fog = 0.2;
      await expectSame('after redo with less fog');
      glass.clear();
      await expectSame('after clear');
      glass.undo();
      await expectSame('after undoing the clear');
      await expectSame('saved again');
    });
  }

  test('the water rim suits each line, whatever else is drawn', () async {
    // Flat grey steam over a black photo: a rim is whatever is neither.
    final glass = await glassOver(
      (canvas) => canvas.drawColor(const Color(0xFF000000), BlendMode.src),
      look: const SteamLook(slug: 'plain', style: SteamStyle(patchiness: 0)),
      scale: 4,
    );
    glass.fog = 1;
    final steam = (await pixelAt(await export(glass), 800, 900)).r;
    final widths = <double>[];
    void line(double y, double zoom, double brush) {
      glass
        ..viewScale = zoom
        ..brushSize = brush;
      widths.add(glass.strokeWidth);
      stroke(glass, [Offset(200, y), Offset(1400, y)]);
      glass.marks.last.drops.clear();
    }

    line(200, 0.25, 0.5);
    line(500, 1, 0);
    line(700, 2, 0);
    line(900, 1.5, 0.5);
    final image = await export(glass);
    for (final (i, y) in [200, 500, 700, 900].indexed) {
      var rim = 0;
      for (var row = y - 120; row < y + 120; row++) {
        final shade = (await pixelAt(image, 800, row)).r;
        if (shade > 0.02 && (shade - steam).abs() > 0.02) rim++;
      }
      // Two rims and the soft pixels at both sides of the line.
      expect(rim, lessThanOrEqualTo(widths[i] * 0.2 + 7), reason: '$widths $i');
      if (i == 0) expect(rim, greaterThanOrEqualTo(6));
    }
  });

  test('a thin line leaves no rim where it crosses a thick one', () async {
    final glass = await glassOver(rainbow, scale: 3);
    glass.fog = 1;
    void line(Offset from, Offset to) {
      stroke(glass, [from, to]);
      glass.marks.last.drops.clear();
    }

    line(const Offset(200, 450), const Offset(1000, 450));
    glass.viewScale = 4;
    line(const Offset(600, 200), const Offset(600, 700));
    line(const Offset(300, 455), const Offset(900, 445));
    final image = await export(glass);
    for (var x = 220; x <= 980; x += 4) {
      expect(
        await pixelAt(image, x, 450),
        await pixelAt(glass.photo, x, 450),
        reason: 'x $x',
      );
    }
  });

  group('undoing', () {
    late GlassController glass;
    late _Screen screen;

    /// One mark that was shown with its drops still running, then all at rest.
    setUp(() async {
      glass = await glassOver(rainbow, scale: 3);
      screen = _Screen(glass);
      stroke(glass, const [Offset(180, 120), Offset(990, 90)]);
      screen.cost();
      letWaterRest(glass);
      screen.cost();
    });

    for (final (name, change) in [
      ('undo', (GlassController glass) => glass.undo()),
      ('clear', (GlassController glass) => glass.clear()),
    ]) {
      test('$name and going on', () async {
        change(glass);
        await expectScreenIsExport(screen, name);
        for (var y = 200.0; y < 800; y += 200) {
          stroke(glass, [Offset(180, y), Offset(990, y)]);
          screen.cost();
        }
        letWaterRest(glass);
        await expectScreenIsExport(screen, 'later strokes');
        expect(screen.cost(), 0);
      });
    }

    test('and redoing keeps all beads', () async {
      final before = await screen.image();
      glass.undo();
      screen.cost();
      glass.redo();
      expect(await biggestDifference(before, await screen.image()), 0);
      await expectScreenIsExport(screen, 'redone');
    });

    test('under a new steam', () async {
      glass.fog = 0.9;
      screen.cost();
      glass.look = await beadedLook();
      await expectScreenIsExport(screen, 'new steam');
    });
  });

  test('a hundred marks cost nothing, and an undo only a few', () async {
    final glass = await glassOver(rainbow);
    final screen = _Screen(glass);
    for (var i = 0; i < 100; i++) {
      final start = Offset(20 + i % 10 * 38, 20 + i ~/ 10 * 28);
      stroke(glass, [start, start + const Offset(15, 10)]);
      glass.marks.last.drops.clear();
      if (i % 20 == 0) screen.cost();
    }
    screen.cost();
    expect(screen.cost(), 0);
    glass.undo();
    screen.cost();
    for (var i = 0; i < 7; i++) {
      glass.undo();
      expect(screen.cost(), lessThan(99 / 3), reason: 'undo $i');
    }
    await expectScreenIsExport(screen, 'after undo');
  });

  test(
    'starting over and undoing it, or many marks, costs only a few',
    () async {
      final glass = await glassOver(rainbow);
      final screen = _Screen(glass);
      for (var i = 0; i < 60; i++) {
        final start = Offset(20 + i % 10 * 38, 20 + i ~/ 10 * 28);
        stroke(glass, [start, start + const Offset(15, 10)]);
        glass.marks.last.drops.clear();
        screen.cost();
      }
      glass.clear();
      expect(screen.cost(), 0);
      glass.undo();
      expect(screen.cost(), lessThanOrEqualTo(32), reason: 'undoing the clear');
      for (var i = 0; i < 17; i++) {
        glass.undo();
        expect(screen.cost(), lessThanOrEqualTo(32), reason: 'undo $i');
      }
      await expectScreenIsExport(screen, 'after undo');
    },
  );

  test('drawing on and on costs the same in every frame', () async {
    final glass = await glassOver(rainbow);
    final screen = _Screen(glass);
    for (var i = 0; i < 40; i++) {
      final start = Offset(20 + i % 10 * 38, 20 + i ~/ 10 * 28);
      stroke(glass, [start, start + const Offset(15, 10)]);
      glass.marks.last.drops.clear();
    }
    screen
      ..cost()
      ..cost();
    glass.startStroke(const Offset(20, 200));
    for (var i = 0; i < 400; i++) {
      glass.extendStroke(Offset(200 + 180 * sin(i / 9), 200 + 60 * sin(i / 7)));
      expect(screen.cost(), 1);
    }
    // Lets the GPU catch up.
    await expectScreenIsExport(screen, 'after a long stroke');
  });

  group('every way to touch the glass clears it', () {
    const middle = Offset(200, 150);
    const still = [middle, middle, middle, middle];
    for (final (name, points) in <(String, List<Offset>)>[
      ('a tap', [middle]),
      ('a tap that lingers', still),
      ('a tap that trembles', [middle, const Offset(200.001, 150), middle]),
      ('two points', const [Offset(120, 150), Offset(280, 150)]),
      (
        'a level line',
        const [Offset(100, 150), Offset(200, 150), Offset(300, 150)],
      ),
      (
        'an uneven level line',
        const [Offset(100, 150), Offset(260, 150), Offset(300, 150)],
      ),
      (
        'an upright line',
        const [Offset(200, 50), Offset(200, 150), Offset(200, 250)],
      ),
      (
        'a slanted line',
        const [Offset(100, 50), Offset(200, 150), Offset(300, 250)],
      ),
      (
        'there and back',
        const [Offset(100, 150), Offset(300, 150), Offset(100, 150)],
      ),
      (
        'points twice',
        const [
          ...[Offset(100, 150), Offset(100, 150), Offset(200, 150)],
          ...[Offset(200, 150), Offset(300, 150), Offset(300, 150)],
        ],
      ),
      ('from far outside', const [Offset(-9000, 150), Offset(9000, 150)]),
      (
        'a place that is none',
        const [Offset(180, 150), Offset(double.nan, 1), Offset(220, 150)],
      ),
    ]) {
      test(name, () async {
        final glass = await glassOver(rainbow);
        glass.fog = 1;
        final steam = await export(glass);
        for (final zoom in [0.3, 1.0, 6.0]) {
          glass.viewScale = zoom;
          glass.startStroke(points.first);
          points.skip(1).forEach(glass.extendStroke);
          final screen = _Screen(glass);
          final drawing = await screen.image();
          glass.endStroke();
          glass.marks.single.drops.clear();
          final lifted = await screen.image();
          for (final (moment, image) in [
            ('drawing', drawing),
            ('lifted', lifted),
            ('saved', await export(glass)),
          ]) {
            final reason = '$moment at zoom $zoom';
            expect(
              await pixelAt(image, 200, 150),
              await pixelAt(glass.photo, 200, 150),
              reason: reason,
            );
            // The rest of the steam is still there.
            for (final (x, y) in [(3, 3), (396, 3), (3, 296)]) {
              if (zoom < 1) continue;
              expect(
                await pixelAt(image, x, y),
                await pixelAt(steam, x, y),
                reason: reason,
              );
            }
          }
          expect(await biggestDifference(drawing, lifted), 0);
          glass.undo();
        }
      });
    }
  });

  test('lifting the finger changes nothing in a wild stroke', () async {
    final glass = await glassOver(rainbow, scale: 2);
    final screen = _Screen(glass);
    final random = Random(4);
    glass.startStroke(const Offset(400, 300));
    for (var i = 0; i < 300; i++) {
      glass.extendStroke(
        Offset(random.nextDouble() * 800, random.nextDouble() * 600),
      );
      if (i % 50 == 0) screen.cost();
    }
    final drawing = await screen.image();
    glass.endStroke();
    glass.marks.single.drops.clear();
    expect(await biggestDifference(drawing, await screen.image()), 0);
  });

  test('a photo as large as phones take, on a small screen', () async {
    final glass = await glassOver(rainbow, scale: 10);
    glass.viewScale = 0.1;
    final screen = _Screen(glass, scale: 0.25);
    stroke(glass, const [Offset(400, 1500), Offset(3600, 1500)]);
    letWaterRest(glass);
    final shown = await screen.image();
    final saved = await export(glass);
    for (final (x, y) in [(150, 375), (500, 375), (850, 375)]) {
      final photo = await pixelAt(glass.photo, x * 4, y * 4);
      expect(await pixelAt(saved, x * 4, y * 4), photo);
      final Color(:r, :g, :b) = await pixelAt(shown, x, y);
      expect(r, closeTo(photo.r, 0.02));
      expect(g, closeTo(photo.g, 0.02));
      expect(b, closeTo(photo.b, 0.02));
    }
  });

  test('there are no seams in even fog', () async {
    final glass = await glassOver(
      (canvas) => canvas.drawColor(const Color(0xFF808080), BlendMode.src),
      look: const SteamLook(slug: 'mist', style: SteamStyle(patchiness: 1)),
      scale: 3,
    );
    final image = await export(glass);
    final bytes = await bytesOf(image);
    for (final step in [4, image.width * 4]) {
      for (var i = 0; i < bytes.length - step; i += 4) {
        final isEdge = step == 4 && i ~/ 4 % image.width == image.width - 1;
        if (!isEdge) expect((bytes[i] - bytes[i + step]).abs(), lessThan(7));
      }
    }
  });

  test('a phone without shaders still gets steam to wipe', () async {
    expect(await canPaintGlass(), isTrue);
    const blue = Color(0xFF2040A0);
    final photo = await solidImage(400, 300, blue);
    final glass = GlassController(photo: photo)..look = await beadedLook();
    addTearDown(glass.dispose);
    glass.startStroke(const Offset(100, 150));
    glass.extendStroke(const Offset(300, 150));
    final layers = GlassLayers(glass, withShaders: false);
    addTearDown(layers.dispose);
    final image = await drawnImage(
      400,
      300,
      (canvas) => paintGlass(
        canvas,
        glass,
        layers,
        part: const Rect.fromLTWH(0, 0, 400, 300),
        scale: 1,
      ),
    );
    expect(await pixelAt(image, 200, 150), blue);
    expect((await pixelAt(image, 200, 20)).g, greaterThan(0.4));
  });

  test('two lines close together leave no hard cut between them', () async {
    for (final gap in [1.0, 1.05, 1.1, 1.2]) {
      final glass = await glassOver(
        (canvas) => canvas.drawColor(const Color(0xFF808080), BlendMode.src),
        look: const SteamLook(slug: 'plain'),
        scale: 3,
      );
      final width = glass.strokeWidth;
      for (final y in [400.0, 400 + width * gap]) {
        stroke(glass, [Offset(200, y), Offset(900, y)]);
      }
      for (final mark in glass.marks) {
        mark.drops.clear();
      }
      final image = await export(glass);
      final bytes = await bytesOf(image);
      final row = image.width * 4;
      var hardest = 0;
      for (var y = 400; y < 400 + width * gap; y++) {
        for (var x = 300; x < 800; x++) {
          final i = y * row + x * 4;
          hardest = max(hardest, (bytes[i] - bytes[i + row]).abs());
        }
      }
      expect(hardest, lessThan(40), reason: '$gap');
    }
  });
}
