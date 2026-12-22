import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:steamy_draw/editor/engine/glass_mark.dart';
import 'package:steamy_draw/editor/engine/picture_image.dart';

/// Draws beads of water: the world upside down in a dark-edged lens.
///
/// All of them take only two steps, however many there are: first what is seen
/// through each, then the light and shade on it. [view] is that of
/// [makeBeadView], [photo] the size of the photo itself. [scale] is how many
/// real pixels one photo pixel takes.
void paintBeads(
  Canvas canvas,
  List<Drop> drops, {
  required Size photo,
  required ui.Image view,
  required double scale,
}) {
  if (drops.isEmpty) return;
  final outline = _outline;
  final corners = outline.length;
  final positions = Float32List(drops.length * corners * 2);
  final seen = Float32List(positions.length);
  final shrunk = view.width / photo.width;
  final light = <RSTransform>[];
  final largest = drops.fold(0.0, (most, drop) => max(most, drop.radius));
  final shine = _shineFor(largest * scale);
  final shineRadius = shine.width / _shineBox.width;

  var at = 0;
  for (final drop in drops) {
    final r = drop.size;
    final heading = drop.heading;
    // A bead hangs down in the direction that it runs in.
    final right = Offset(heading.dy, -heading.dx) * r, down = heading * r;
    final window = _seenThrough(drop, photo);
    for (final edge in outline) {
      // Not quite to the edge, which the shade makes smooth.
      final point = edge * 0.97;
      final corner = drop.head + right * point.dx + down * point.dy;
      positions[at] = corner.dx;
      positions[at + 1] = corner.dy;
      final x = 0.5 - point.dx / 2.2, y = (1.3 - point.dy) / 3;
      seen[at] = (window.left + window.width * x) * shrunk;
      seen[at + 1] = (window.top + window.height * y) * shrunk;
      at += 2;
    }
    light.add(
      RSTransform.fromComponents(
        rotation: right.direction,
        scale: r / shineRadius,
        anchorX: -_shineBox.left * shineRadius,
        anchorY: -_shineBox.top * shineRadius,
        translateX: drop.head.dx,
        translateY: drop.head.dy,
      ),
    );
  }

  // Enough for any number of drops that fits on a photo.
  final perPart = 0xFFFF ~/ corners;
  for (var from = 0; from < drops.length; from += perPart) {
    final count = min(perPart, drops.length - from);
    final vertices = ui.Vertices.raw(
      VertexMode.triangles,
      Float32List.sublistView(
        positions,
        from * corners * 2,
        (from + count) * corners * 2,
      ),
      textureCoordinates: Float32List.sublistView(
        seen,
        from * corners * 2,
        (from + count) * corners * 2,
      ),
      indices: Uint16List.fromList([
        for (var bead = 0; bead < count; bead++)
          for (var i = 1; i < corners - 1; i++) ...[
            bead * corners,
            bead * corners + i,
            bead * corners + i + 1,
          ],
      ]),
    );
    canvas.drawVertices(
      vertices,
      BlendMode.srcOver,
      Paint()
        ..shader = ui.ImageShader(
          view,
          TileMode.clamp,
          TileMode.clamp,
          Matrix4.identity().storage,
          filterQuality: FilterQuality.low,
        ),
    );
    vertices.dispose();
  }
  canvas.drawAtlas(
    shine,
    light,
    List.filled(drops.length, wholeOf(shine)),
    null,
    null,
    null,
    Paint()..filterQuality = FilterQuality.medium,
  );
}

/// The [photo] small enough to be looked at through beads.
ui.Image makeBeadView(ui.Image photo) {
  final scale = min(1.0, 1024 / max(photo.width, photo.height));
  final width = max(1, (photo.width * scale).round());
  final height = max(1, (photo.height * scale).round());
  return drawImageSync(
    width,
    height,
    (canvas) => canvas.drawImageRect(
      photo,
      wholeOf(photo),
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Paint()..filterQuality = FilterQuality.medium,
    ),
  );
}

/// The wide piece of the photo that shows, tiny, inside the bead.
Rect _seenThrough(Drop drop, Size photo) {
  final width = min(drop.radius * 11, photo.width);
  final height = min(drop.radius * 15, photo.height);
  return Rect.fromLTWH(
    (drop.head.dx - width / 2).clamp(0, photo.width - width),
    (drop.head.dy - height / 2).clamp(0, photo.height - height),
    width,
    height,
  );
}

/// A bead sags: narrow at the top, full at the bottom. Its radius is 1. The
/// curves all start where the last one ended, the first at the top.
const _curves = [
  (Offset(0.55, -1.45), Offset(1, -0.6), Offset(1, 0.12)),
  (Offset(1, 0.78), Offset(0.55, 1.1), Offset(0, 1.1)),
  (Offset(-0.55, 1.1), Offset(-1, 0.78), Offset(-1, 0.12)),
  (Offset(-1, -0.6), Offset(-0.55, -1.45), Offset(0, -1.5)),
];

final List<Offset> _outline = [
  for (final (i, (b, c, d)) in _curves.indexed)
    for (var step = 0; step < 6; step++)
      _onCurve(_curves[(i + 3) % 4].$3, b, c, d, step / 6),
];

Offset _onCurve(Offset a, Offset b, Offset c, Offset d, double t) {
  final s = 1 - t;
  return a * (s * s * s) +
      b * (3 * s * s * t) +
      c * (3 * s * t * t) +
      d * (t * t * t);
}

/// Where a bead of radius 1 and its shadow are.
const _shineBox = Rect.fromLTRB(-1.7, -2.2, 1.7, 2.3);

final Map<int, ui.Image> _shines = {};

/// Light, shade and shadow of a bead, a little larger than its [radius] in
/// real pixels asks for. They are few and small, and kept.
ui.Image _shineFor(double radius) {
  final size = [12, 24, 48].firstWhere((s) => s >= radius, orElse: () => 96);
  return _shines[size] ??= drawImageSync(
    (_shineBox.width * size).round(),
    (_shineBox.height * size).round(),
    (canvas) {
      canvas.scale(size.toDouble());
      canvas.translate(-_shineBox.left, -_shineBox.top);
      _paintShine(canvas);
    },
  );
}

void _paintShine(Canvas canvas) {
  final shape = Path()..addPolygon(_outline, true);
  Paint blurred(double sigma) =>
      Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma);

  canvas.saveLayer(null, blurred(0.22));
  canvas.drawPath(
    shape.shift(const Offset(0, 0.28)),
    Paint()..color = const Color(0x59000000),
  );
  canvas.restore();
  // No shadow in front of the bead.
  canvas.drawPath(shape, Paint()..blendMode = BlendMode.clear);

  // Light from above leaves a bead at the bottom, so its top is the dark side.
  canvas.drawPath(
    shape,
    Paint()
      ..shader = ui.Gradient.linear(
        const Offset(0, -1.7),
        const Offset(0, 1.3),
        const [Color(0x8C000000), Color(0x1A000000), Color(0x73FFFFFF)],
        const [0, 0.55, 1],
      ),
  );
  canvas.drawPath(
    shape,
    Paint()
      ..shader = ui.Gradient.radial(
        const Offset(0, 0.05),
        1.35,
        const [Color(0x00000000), Color(0x00000000), Color(0x80000000)],
        const [0, 0.55, 1],
      ),
  );

  canvas.saveLayer(null, blurred(0.08));
  canvas.drawOval(
    Rect.fromCenter(
      center: const Offset(-0.32, -0.42),
      width: 0.42,
      height: 0.62,
    ),
    Paint()..color = const Color(0xE6FFFFFF),
  );
  canvas.restore();
}
