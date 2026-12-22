import 'dart:typed_data';
import 'dart:ui';

/// The outlines of what [paint] draws on a picture of [size], as closed rings.
///
/// The drawn side is on the right of each ring, so rings around holes turn the
/// other way. Flutter tells nothing about the shape of letters. As outlines
/// they can be drawn sharply at any size and water knows where to leave them.
Future<List<List<Offset>>> traceOutlines(
  Size size,
  void Function(Canvas canvas) paint,
) async {
  final width = size.width.ceil(), height = size.height.ceil();
  final recorder = PictureRecorder();
  paint(Canvas(recorder));
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  picture.dispose();
  final ByteData pixels;
  try {
    pixels = (await image.toByteData())!;
  } finally {
    image.dispose();
  }
  return _follow(pixels.buffer.asUint8List(pixels.offsetInBytes), width);
}

/// Marching squares: an outline crosses the line between two neighbouring
/// pixels wherever one is more and the other less than half covered.
///
/// A crossing is named after the pixel left of or above it: twice its index,
/// plus one if the other pixel is below instead of to the right.
List<List<Offset>> _follow(Uint8List rgba, int width) {
  int cover(int pixel) => rgba[pixel * 4 + 3];
  const half = 127.5;

  final next = <int, int>{};
  final pixels = rgba.length ~/ 4;
  for (var i = 0; i < pixels - width; i++) {
    if (i % width == width - 1) continue;
    final corners =
        (cover(i) > half ? 1 : 0) |
        (cover(i + 1) > half ? 2 : 0) |
        (cover(i + width + 1) > half ? 4 : 0) |
        (cover(i + width) > half ? 8 : 0);
    if (corners == 0 || corners == 15) continue;
    final top = i * 2, bottom = (i + width) * 2;
    final left = i * 2 + 1, right = (i + 1) * 2 + 1;
    switch (corners) {
      case 1:
        next[top] = left;
      case 2:
        next[right] = top;
      case 3:
        next[right] = left;
      case 4:
        next[bottom] = right;
      case 5:
        next[top] = left;
        next[bottom] = right;
      case 6:
        next[bottom] = top;
      case 7:
        next[bottom] = left;
      case 8:
        next[left] = bottom;
      case 9:
        next[top] = bottom;
      case 10:
        next[right] = top;
        next[left] = bottom;
      case 11:
        next[right] = bottom;
      case 12:
        next[left] = right;
      case 13:
        next[top] = right;
      case 14:
        next[left] = top;
    }
  }

  Offset pointAt(int crossing) {
    final pixel = crossing ~/ 2;
    final x = pixel % width + 0.5, y = pixel ~/ width + 0.5;
    final below = crossing.isOdd;
    final from = cover(pixel), to = cover(pixel + (below ? width : 1));
    final part = (half - from) / (to - from);
    return below ? Offset(x, y + part) : Offset(x + part, y);
  }

  final rings = <List<Offset>>[];
  while (next.isNotEmpty) {
    final start = next.keys.first;
    final ring = [pointAt(start)];
    for (
      var at = next.remove(start);
      at != null && at != start;
      at = next.remove(at)
    ) {
      final point = pointAt(at);
      if ((point - ring.last).distance > 1.2) ring.add(point);
    }
    if (ring.length > 4) rings.add(ring);
  }
  return rings;
}

/// Closed curves along the points of [rings].
Path smoothPath(List<List<Offset>> rings) {
  final path = Path()..fillType = PathFillType.evenOdd;
  for (final ring in rings) {
    final start = (ring.last + ring.first) / 2;
    path.moveTo(start.dx, start.dy);
    for (var i = 0; i < ring.length; i++) {
      final mid = (ring[i] + ring[(i + 1) % ring.length]) / 2;
      path.quadraticBezierTo(ring[i].dx, ring[i].dy, mid.dx, mid.dy);
    }
    path.close();
  }
  return path;
}
