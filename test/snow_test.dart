import 'dart:math';
import 'dart:ui';

import 'package:flutter/widgets.dart' hide Image;
import 'package:flutter_test/flutter_test.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/editor/engine/finger_text.dart';
import 'package:steamy_draw/editor/engine/finished_picture.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/steam_look.dart';
import 'package:steamy_draw/editor/engine/steam_previews.dart';
import 'package:steamy_draw/editor/widgets/glass_canvas.dart';
import 'package:steamy_draw/snow/snow_crumbs.dart';
import 'package:steamy_draw/snow/snow_field.dart';
import 'package:steamy_draw/snow/snow_look.dart';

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

  test('Saved snow takes no more room for what stayed the same', () {
    final field = SnowField(160, 160, SnowKind.powder);
    final all = [for (var i = 0; i < 6; i++) field.heights.toList()];
    final saved = <SavedSnow>[];
    for (var i = 0; i < 6; i++) {
      all[i] = field.heights.toList();
      saved.add(field.save());
      field.wipe(20, 20.0 + i * 20, 140, 20.0 + i * 20, 6);
      while (!field.isResting) {
        field.settle();
      }
    }
    for (final i in [5, 2, 4, 0, 3]) {
      field.restore(saved[i]);
      for (var cell = 0; cell < all[i].length; cell++) {
        expect(field.heights[cell], closeTo(all[i][cell], 1e-4));
      }
    }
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

  group('On the glass', () {
    late Image photo;
    late GlassController glass;

    /// Snow of a [kind] on a red photo of 780 by 1600.
    Future<void> snowOn(SnowKind kind) async {
      photo = await solidImage(780, 1600, const Color(0xFFC00000));
      final snow = await SnowLook.on(photo, kind);
      glass = GlassController(photo: photo, random: Random(4))
        ..look = SteamLook(slug: 'snow', snow: snow)
        ..fog = 0.4
        ..viewScale = 0.5;
    }

    void rub(double y, {double from = 120, double to = 640}) {
      glass.startStroke(Offset(from, y));
      for (var x = from + 20; x <= to; x += 20) {
        glass
          ..extendStroke(Offset(x, y))
          ..tick(0.016);
      }
      glass.endStroke();
    }

    void rest() {
      for (var i = 0; glass.isMoving; i++) {
        glass.tick(0.016);
        expect(i, lessThan(3000));
      }
    }

    double heightAt(Offset place) {
      final snow = glass.snow!;
      final at = place * (snow.scale / snow.cell);
      return snow.field.at(at.dx, at.dy);
    }

    Future<Image> picture() async {
      await glass.snow!.settled;
      final finished = FinishedPicture.of(glass);
      final image = await finished.render();
      finished.dispose();
      return image;
    }

    for (final kind in SnowKind.values) {
      testWidgets('a line in ${kind.name} shows the photo, also when saved', (
        tester,
      ) async {
        await tester.runAsync(() async {
          await snowOn(kind);
          rub(800);
          rest();
          final image = await picture();
          expect((image.width, image.height), (780, 1600));
          final white = await pixelAt(image, 390, 300);
          expect(white.g, greaterThan(0.4));
          // Not a single spot: there may be a drop of water on it.
          var red = 0.0, green = 0.0;
          for (var x = 260; x < 520; x += 13) {
            final wiped = await pixelAt(image, x, 808);
            red += wiped.r / 20;
            green += wiped.g / 20;
          }
          expect(red, greaterThan(0.25));
          expect(green, lessThan(0.2));
          glass.dispose();
        });
      });
    }

    testWidgets('undo and redo go through any number of lines', (tester) async {
      await tester.runAsync(() async {
        await snowOn(SnowKind.powder);
        for (var i = 0; i < 30; i++) {
          rub(100 + i * 48);
        }
        rest();
        for (var i = 29; i >= 0; i--) {
          expect(heightAt(Offset(390, 100 + i * 48)), lessThan(0.03));
          glass.undo();
          expect(heightAt(Offset(390, 100 + i * 48)), greaterThan(0.1));
        }
        expect(glass.canUndo, isFalse);
        glass
          ..redo()
          ..redo();
        expect(heightAt(const Offset(390, 100)), lessThan(0.03));
        expect(heightAt(const Offset(390, 148)), lessThan(0.03));
        expect(heightAt(const Offset(390, 196)), greaterThan(0.1));
        rub(600);
        expect(glass.canRedo, isFalse);
        glass.dispose();
      });
    });

    testWidgets('a pinch leaves nothing of the line it began as', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await snowOn(SnowKind.powder);
        final before = heightAt(const Offset(200, 800));
        glass
          ..startStroke(const Offset(190, 800))
          ..extendStroke(const Offset(210, 800))
          ..cancelStroke();
        expect(heightAt(const Offset(200, 800)), closeTo(before, 1e-4));
        glass.dispose();
      });
    });

    testWidgets('text is pressed in where it is placed', (tester) async {
      await tester.runAsync(() async {
        await loadHandwriting();
        await snowOn(SnowKind.wet);
        final shape = await TextShape.write(
          'سلام',
          screen: const Size(390, 800),
        );
        glass.draftText(shape!);
        int bare(double top, double bottom) {
          var count = 0;
          for (var y = top; y < bottom; y += 6) {
            for (var x = 6.0; x < 780; x += 6) {
              if (heightAt(Offset(x, y)) < 0.03) count++;
            }
          }
          return count;
        }

        expect(bare(500, 1100), greaterThan(150));
        glass.moveText(
          glass.textDraft!.copyWith(center: const Offset(390, 300)),
        );
        expect(bare(600, 1100), 0);
        expect(bare(0, 600), greaterThan(150));
        glass.confirmText();
        rest();
        expect(bare(0, 600), greaterThan(150));
        glass.undo();
        expect(bare(0, 1600), 0);
        glass.redo();
        expect(bare(0, 600), greaterThan(150));
        glass.dispose();
      });
    });

    testWidgets('what is drawn stays when steam turns into snow', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await snowOn(SnowKind.powder);
        final snow = glass.look!;
        glass.look = const SteamLook(slug: 'steam');
        rub(400);
        expect(glass.snow, isNull);
        glass.look = snow;
        expect(heightAt(const Offset(390, 400)), lessThan(0.03));
        glass.moveDrawing((point) => point + const Offset(0, 400), 1);
        expect(heightAt(const Offset(390, 400)), greaterThan(0.1));
        expect(heightAt(const Offset(390, 800)), lessThan(0.03));
        glass.undo();
        expect(heightAt(const Offset(390, 800)), greaterThan(0.1));
        glass.dispose();
      });
    });

    testWidgets('wet snow leaves drops, which come to rest', (tester) async {
      await tester.runAsync(() async {
        await snowOn(SnowKind.wet);
        for (var y = 200.0; y <= 1000; y += 40) {
          rub(y);
        }
        final snow = glass.snow!;
        var lowest = 0.0;
        while (glass.isMoving) {
          glass.tick(0.016);
          for (final drop in snow.drops) {
            if (drop.isRunning) lowest = max(lowest, drop.head.dy);
          }
        }
        expect(lowest, greaterThan(250));
        expect(snow.drops.length, inInclusiveRange(10, 110));
        final sizes = [for (final drop in snow.drops) drop.size]..sort();
        expect(sizes.last, greaterThan(sizes.first * 2));
        expect(glass.marks.expand((mark) => mark.drops), isEmpty);

        // Snow that comes back covers them.
        while (glass.canUndo) {
          glass.undo();
        }
        expect(snow.drops, isEmpty);
        glass.dispose();
      });
    });

    testWidgets('there is no water on powder, nor without drops', (
      tester,
    ) async {
      await tester.runAsync(() async {
        for (final kind in [SnowKind.powder, SnowKind.wet]) {
          await snowOn(kind);
          if (kind == SnowKind.wet) glass.wetness = 0;
          rub(400);
          while (glass.isMoving) {
            glass.tick(0.016);
            expect(glass.snow!.drops, isEmpty);
          }
          glass.dispose();
        }
      });
    });

    testWidgets('no frames are made once the snow lies still', (tester) async {
      await tester.runAsync(() => snowOn(SnowKind.wet));
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: GlassCanvas(glass: glass),
        ),
      );
      expect(tester.binding.hasScheduledFrame, isFalse);
      final finger = await tester.startGesture(const Offset(350, 300));
      for (var i = 0; i < 6; i++) {
        await finger.moveBy(const Offset(15, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(tester.binding.hasScheduledFrame, isTrue);
      await finger.up();
      // Fails if that never ends.
      await tester.pumpAndSettle(const Duration(milliseconds: 16));
      expect(glass.canUndo, isTrue);
      await tester.pumpWidget(const SizedBox());
      glass.dispose();
    });

    testWidgets('each kind has a picture to choose it by', (tester) async {
      final photo = (await tester.runAsync(
        () => solidImage(300, 400, const Color(0xFFC00000)),
      ))!;
      final previews = SteamPreviews(photo);
      for (final kind in SnowKind.values) {
        Image? image;
        previews.of(Steam.ofSnow(kind)).then((made) => image = made);
        for (var i = 0; i < 100 && image == null; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          tester.binding.scheduleFrame();
          await tester.pump();
        }
        await tester.runAsync(() async {
          final corner = await pixelAt(image!, 20, 20);
          final middle = await pixelAt(image!, 88, 88);
          expect(corner.g, greaterThan(0.4), reason: '$kind');
          expect(middle.g, lessThan(0.2), reason: '$kind');
        });
      }
      previews.dispose();
      photo.dispose();
    });
  });
}
