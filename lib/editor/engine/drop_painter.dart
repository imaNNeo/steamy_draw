import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:steamy_draw/editor/engine/glass_mark.dart';
import 'package:steamy_draw/editor/engine/visible_blur.dart';

/// Draws a bead of water: the world upside down in a dark-edged lens.
///
/// [scale] is how many real pixels one photo pixel takes.
void paintBead(
  Canvas canvas,
  Drop drop,
  ui.Image photo, {
  required double scale,
}) {
  final r = drop.radius;
  canvas.save();
  canvas.translate(drop.head.dx, drop.head.dy);
  canvas.rotate(drop.heading.direction - pi / 2);

  final shape = _beadShape(r);
  canvas.drawPath(
    shape.shift(Offset(0, r * 0.28)),
    Paint()
      ..color = const Color(0x59000000)
      ..maskFilter = visibleBlur(r * 0.22, scale: scale),
  );

  canvas.save();
  canvas.clipPath(shape);
  final reach = Rect.fromLTRB(-r * 1.1, -r * 1.7, r * 1.1, r * 1.3);
  canvas.save();
  canvas.rotate(pi);
  canvas.drawImageRect(
    photo,
    _seenThrough(drop, photo),
    Rect.fromLTRB(-reach.right, -reach.bottom, -reach.left, -reach.top),
    Paint()..filterQuality = FilterQuality.medium,
  );
  canvas.restore();
  // Light from above leaves a bead at the bottom, so its top is the dark side.
  canvas.drawRect(
    reach,
    Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, reach.top),
        Offset(0, reach.bottom),
        const [Color(0x8C000000), Color(0x1A000000), Color(0x73FFFFFF)],
        const [0, 0.55, 1],
      ),
  );
  canvas.drawRect(
    reach,
    Paint()
      ..shader = ui.Gradient.radial(
        Offset(0, r * 0.05),
        r * 1.35,
        const [Color(0x00000000), Color(0x00000000), Color(0x80000000)],
        const [0, 0.55, 1],
      ),
  );
  canvas.restore();

  canvas.drawOval(
    Rect.fromCenter(
      center: Offset(-r * 0.32, -r * 0.42),
      width: r * 0.42,
      height: r * 0.62,
    ),
    Paint()
      ..color = const Color(0xE6FFFFFF)
      ..maskFilter = visibleBlur(r * 0.08, scale: scale),
  );
  canvas.restore();
}

/// A bead sags: narrow at the top, full at the bottom.
Path _beadShape(double r) => Path()
  ..moveTo(0, -r * 1.5)
  ..cubicTo(r * 0.55, -r * 1.45, r, -r * 0.6, r, r * 0.12)
  ..cubicTo(r, r * 0.78, r * 0.55, r * 1.1, 0, r * 1.1)
  ..cubicTo(-r * 0.55, r * 1.1, -r, r * 0.78, -r, r * 0.12)
  ..cubicTo(-r, -r * 0.6, -r * 0.55, -r * 1.45, 0, -r * 1.5)
  ..close();

/// The wide piece of the photo that shows, tiny, inside the bead.
Rect _seenThrough(Drop drop, ui.Image photo) {
  final width = min(drop.radius * 11, photo.width.toDouble());
  final height = min(drop.radius * 15, photo.height.toDouble());
  return Rect.fromLTWH(
    (drop.head.dx - width / 2).clamp(0, photo.width - width),
    (drop.head.dy - height / 2).clamp(0, photo.height - height),
    width,
    height,
  );
}

/// The clear path behind [drop]: fullest at the bead, thinner and uneven above.
Path trailShape(Drop drop) {
  final r = drop.radius;
  final spine = [drop.trail.first];
  for (final point in drop.trail) {
    if ((point - spine.last).distance >= r * 0.8) spine.add(point);
  }
  if (spine.last != drop.head) spine.add(drop.head);
  if (spine.length == 1) {
    return Path()..addOval(Rect.fromCircle(center: drop.head, radius: r * 0.8));
  }

  final phase = (drop.trail.first.dx + drop.trail.first.dy * 1.7) / r;
  final left = <Offset>[];
  final right = <Offset>[];
  for (var i = 0; i < spine.length; i++) {
    final along = spine[min(i + 1, spine.length - 1)] - spine[max(i - 1, 0)];
    final across = Offset(-along.dy, along.dx) / max(along.distance, 1e-6);
    final fromHead = (spine.length - 1 - i) * 0.8;
    final base = 0.46 + 0.42 * exp(-fromHead / 9);
    double wave(double shift) =>
        0.1 * sin(i * 0.71 + phase + shift) +
        0.07 * sin(i * 0.29 + phase * 2 + shift * 3);
    left.add(spine[i] + across * (r * (base + wave(0))));
    right.add(spine[i] - across * (r * (base + wave(2))));
  }
  return _smooth([...left, ...right.reversed]);
}

Path _smooth(List<Offset> points) {
  final start = (points.last + points.first) / 2;
  final path = Path()..moveTo(start.dx, start.dy);
  for (var i = 0; i < points.length; i++) {
    final mid = (points[i] + points[(i + 1) % points.length]) / 2;
    path.quadraticBezierTo(points[i].dx, points[i].dy, mid.dx, mid.dy);
  }
  return path..close();
}
