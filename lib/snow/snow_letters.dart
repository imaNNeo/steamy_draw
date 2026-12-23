import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

/// How much of each cell of a [width] by [height] grid lies inside of
/// [outlines], 0 to 1. Holes are outlines of their own.
Float32List fillOutlines(List<List<Offset>> outlines, int width, int height) {
  const lines = 3;
  final filled = Float32List(width * height);
  final crossings = List.generate(height * lines, (_) => <double>[]);
  for (final outline in outlines) {
    for (var i = 0; i < outline.length; i++) {
      var from = outline[i], to = outline[(i + 1) % outline.length];
      if (from.dy > to.dy) (from, to) = (to, from);
      // Each line goes through the middle of its share of a cell.
      final first = max(0, (from.dy * lines - 0.5).ceil());
      final last = min(crossings.length, (to.dy * lines - 0.5).ceil());
      final lean = (to.dx - from.dx) / (to.dy - from.dy);
      for (var line = first; line < last; line++) {
        final y = (line + 0.5) / lines;
        crossings[line].add(from.dx + (y - from.dy) * lean);
      }
    }
  }
  for (final (line, found) in crossings.indexed) {
    found.sort();
    final row = line ~/ lines * width;
    for (var i = 0; i + 1 < found.length; i += 2) {
      final from = found[i].clamp(0.0, width + 0.0);
      final to = found[i + 1].clamp(0.0, width + 0.0);
      for (var x = from.floor(); x < to; x++) {
        filled[row + x] += (min(to, x + 1.0) - max(from, x + 0.0)) / lines;
      }
    }
  }
  return filled;
}

/// [values] of a grid evened out over [radius] cells, twice.
Float32List evenedOut(Float32List values, int width, int height, int radius) {
  var from = values, to = Float32List(values.length);
  void along(int lines, int length, int nextLine, int next) {
    final share = 1 / (radius * 2 + 1);
    for (var line = 0; line < lines; line++) {
      final start = line * nextLine;
      var sum = 0.0;
      for (var i = 0; i < min(radius, length); i++) {
        sum += from[start + i * next];
      }
      for (var i = 0; i < length; i++) {
        if (i + radius < length) sum += from[start + (i + radius) * next];
        to[start + i * next] = sum * share;
        if (i >= radius) sum -= from[start + (i - radius) * next];
      }
    }
    final last = from;
    from = to;
    to = identical(last, values) ? Float32List(values.length) : last;
  }

  for (var time = 0; time < 2; time++) {
    along(height, width, width, 1);
    along(width, height, 1, width);
  }
  return from;
}
