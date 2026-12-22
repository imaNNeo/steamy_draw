import 'dart:math';
import 'dart:ui';

/// Turns the places a finger was seen at into one flowing line, made of short
/// straight pieces.
///
/// All of it but the end is final: more points never change [settled], they
/// only add to it. No two points in a row are the same.
class SmoothLine {
  SmoothLine(this._points) : _settled = [_points.first];

  /// The largest bend between two pieces, in radians.
  static const _bend = 0.1;

  final List<Offset> _points;
  final List<Offset> _settled;

  /// The next of [_points] to bend around.
  int _next = 1;

  /// The part of the line that stays as it is.
  List<Offset> get settled {
    // The last point may still move, and the bend before it ends halfway there.
    while (_next < _points.length - 2) {
      _bendAround(_next++, _settled);
    }
    return _settled;
  }

  /// The rest of the line, from the end of [settled] to the finger.
  List<Offset> get end {
    final line = [settled.last];
    for (var i = _next; i < _points.length - 1; i++) {
      _bendAround(i, line);
    }
    _add(_points.last, line);
    return line.sublist(1);
  }

  /// Goes on in a curve towards point [i], up to halfway the next one.
  void _bendAround(int i, List<Offset> line) {
    final from = line.last, around = _points[i];
    final to = (around + _points[i + 1]) / 2;
    final a = around - from, b = to - around;
    final turn = atan2(a.dx * b.dy - a.dy * b.dx, a.dx * b.dx + a.dy * b.dy);
    final pieces = (turn.abs() / _bend).ceil().clamp(1, 32);
    for (var piece = 1; piece < pieces; piece++) {
      final t = piece / pieces;
      _add(from + a * (2 * t) + (b - a) * (t * t), line);
    }
    _add(to, line);
  }

  void _add(Offset point, List<Offset> line) {
    if ((point - line.last).distance > 0.01) line.add(point);
  }
}
