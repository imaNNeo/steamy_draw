import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:steamy_draw/editor/engine/drop.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_mark.dart';

import 'helpers.dart';

void main() {
  const unit = 720.0;

  Future<GlassController> glassWith(int seed) async {
    final glass = GlassController(
      photo: await solidImage(unit.toInt(), 1280, const Color(0xFF204060)),
      random: Random(seed),
    )..viewScale = 0.5;
    addTearDown(glass.dispose);
    return glass;
  }

  /// Draws [line] with 60 points and frames a second, and [onFrame] after each.
  void draw(
    GlassController glass,
    Offset Function(double t) line, {
    double seconds = 1.5,
    void Function()? onFrame,
  }) {
    final frames = (seconds * 60).round();
    glass.startStroke(line(0));
    for (var i = 1; i <= frames; i++) {
      glass.extendStroke(line(i / frames));
      glass.tick(1 / 60);
      onFrame?.call();
    }
  }

  Offset across(double t) => Offset(100 + 520 * t, 300);

  test('water runs down while the finger is still drawing', () async {
    for (var seed = 0; seed < 20; seed++) {
      final glass = await glassWith(seed);
      draw(glass, across);
      final stroke = glass.activeStroke!;
      expect(stroke.drops, isNotEmpty, reason: 'seed $seed');
      final furthest = stroke.drops
          .map((drop) => (drop.head - drop.trail.first).dy)
          .reduce(max);
      expect(furthest, greaterThan(30), reason: 'seed $seed');
    }
  });

  test('each drop starts right where the finger is', () async {
    final lines = <Offset Function(double)>[
      across,
      (t) => Offset(620 - 520 * t, 300 + 200 * t),
      (t) => Offset(360, 200 + 700 * t),
      (t) => Offset(360, 900 - 700 * t),
      (t) => Offset(360 + 200 * cos(t * 6), 500 + 200 * sin(t * 6)),
    ];
    for (final (i, line) in lines.indexed) {
      for (var seed = 0; seed < 10; seed++) {
        final glass = await glassWith(seed);
        var known = 1;
        draw(
          glass,
          line,
          onFrame: () {
            final StrokeMark(:drops, :points) = glass.activeStroke!;
            expect(drops.first.trail.first, line(0));
            for (final drop in drops.skip(known)) {
              expect(drop.trail.first, points.last, reason: 'line $i');
            }
            known = drops.length;
          },
        );
        expect(known, greaterThan(1), reason: 'line $i');
      }
    }
  });

  test('a finger that only rests on the glass lets a drop run', () async {
    final glass = await glassWith(1);
    glass.startStroke(const Offset(300, 300));
    for (var i = 0; i < 60; i++) {
      glass.tick(1 / 60);
    }
    final drop = glass.marks.single.drops.single;
    expect(drop.trail.first, const Offset(300, 300));
    expect(drop.head.dy, greaterThan(300 + glass.strokeWidth / 2));
  });

  test('drops neither stop on their way nor jolt', () async {
    for (var seed = 0; seed < 30; seed++) {
      final glass = await glassWith(seed);
      draw(glass, across);
      glass.endStroke();
      final before = Map<Drop, (Offset, double?)>.identity();
      for (var frame = 0; frame < 60 * 30 && glass.hasRunningDrops; frame++) {
        for (final drop in glass.marks.single.drops) {
          if (drop.isRunning) {
            before[drop] = (drop.head, before[drop]?.$2);
          } else {
            before.remove(drop);
          }
        }
        final age = {for (final drop in before.keys) drop: drop.trail.length};
        glass.tick(1 / 60);
        for (final MapEntry(key: drop, value: (from, speed))
            in before.entries.toList()) {
          if (!drop.isRunning) continue;
          final now = (drop.head - from).distance * 60;
          // Well on its way, it keeps going.
          if (age[drop]! > 12) expect(now, greaterThan(unit * 0.05));
          if (speed != null) {
            expect((now - speed).abs(), lessThan(unit * 0.03));
          }
          before[drop] = (from, now);
        }
      }
      expect(glass.hasRunningDrops, isFalse);
      // Those that did not make it off the photo have dried up.
      for (final drop in glass.marks.single.drops) {
        final isOff = !(Offset.zero & glass.photoSize).contains(drop.head);
        expect(isOff || drop.size < drop.radius * 0.1, isTrue);
      }
    }
  });

  test('water follows the phone round, in a curve', () async {
    for (final to in const [Offset(1, 0), Offset(-1, 0), Offset(0, -1)]) {
      final glass = await glassWith(3);
      draw(glass, across);
      // The youngest has enough water left for the whole turn.
      final drop = glass.activeStroke!.drops.lastWhere(
        (drop) => drop.trail.length > 5 && drop.isRunning,
      );
      glass.gravity = to;
      var last = drop.head, way = Offset.zero;
      for (var i = 0; i < 45 && drop.isRunning; i++) {
        glass.tick(1 / 60);
        final step = drop.head - last;
        // All that is left of the water is less than a step.
        if (!drop.isRunning) break;
        if (i > 0) {
          expect((step - way).distance * 60, lessThan(unit * 0.05));
        }
        (last, way) = (drop.head, step);
      }
      final along = way.dx * to.dx + way.dy * to.dy;
      expect(along / way.distance, greaterThan(0.85), reason: '$to');
      final hangs = drop.heading.dx * to.dx + drop.heading.dy * to.dy;
      expect(hangs, greaterThan(0.85), reason: '$to');
    }
  });

  test('it runs alike on fast and slow screens', () {
    Drop run(int rate) {
      final drop = Drop(
        start: const Offset(300, 100),
        radius: 8,
        distance: 700,
        phase: 1,
      );
      for (var i = 0; i < rate * 2; i++) {
        drop.move(
          1 / rate,
          down: const Offset(0, 1),
          unit: unit,
          bounds: const Rect.fromLTWH(0, 0, 720, 1280),
        );
      }
      return drop;
    }

    expect((run(30).head - run(120).head).distance, lessThan(unit * 0.02));
  });

  test('the wetness sets how many drops there are', () async {
    Future<int> dropsAt(double wetness) async {
      var drops = 0;
      for (var seed = 0; seed < 20; seed++) {
        final glass = GlassController(
          photo: await solidImage(300, 400, const Color(0xFF000000)),
          random: Random(seed),
        )..wetness = wetness;
        glass.startStroke(const Offset(20, 100));
        for (var x = 30.0; x < 280; x += 10) {
          glass
            ..extendStroke(Offset(x, 100))
            ..tick(0.02);
        }
        glass.endStroke();
        glass.addMark(StrokeMark(width: 20, start: const Offset(150, 200)));
        drops += glass.marks.expand((mark) => mark.drops).length;
        glass.dispose();
      }
      return drops;
    }

    final [none, few, usual, many] = [
      for (final wetness in [0.0, 0.2, 0.5, 1.0]) await dropsAt(wetness),
    ];
    expect(none, 0);
    expect(few, inExclusiveRange(usual * 0.2, usual * 0.7));
    expect(many, greaterThan(usual * 2));
  });

  test('a long scribble does not flood the glass', () async {
    final glass = await glassWith(5);
    var most = 0;
    draw(
      glass,
      (t) => Offset(360 + 250 * sin(t * 200), 100 + 300 * t),
      seconds: 20,
      onFrame: () => most = max(
        most,
        glass.marks.single.drops.where((drop) => drop.isRunning).length,
      ),
    );
    expect(most, inInclusiveRange(2, 16));
  });
}
