import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

/// How far a ribbon reaches to the left and right of its middle.
typedef Reach = ({double left, double right});

/// A line of uneven width with round ends, for the mask of what was wiped.
///
/// Opacity goes evenly from 0 to 1 across its borders, [soft] to both sides of
/// them. The triangles do not overlap, or these gradients would add up, so this
/// is not for lines with bends tighter than the ribbon is wide.
///
/// No two points of [line] in a row may be the same.
Vertices ribbonAlong(
  List<Offset> line,
  Reach Function(int i) reachAt, {
  required double soft,
}) {
  final ribbon = _Ribbon(soft);
  for (var i = 0; i < line.length; i++) {
    final from = i > 0 ? (line[i] - line[i - 1]).direction : null;
    final to = i < line.length - 1 ? (line[i + 1] - line[i]).direction : null;
    ribbon.add(line[i], reachAt(i), from, to);
  }
  return ribbon.build();
}

class _Ribbon {
  _Ribbon(this.soft);

  final double soft;

  static const _clear = 0x00FFFFFF, _full = 0xFFFFFFFF;

  final List<double> _positions = [];
  final List<int> _colors = [];
  final List<int> _indices = [];
  int? _lastRow;

  void add(Offset point, Reach reach, double? from, double? to) {
    if (from == null) {
      _addCap(point, (to ?? 0) + pi / 2, reach.right, reach.left);
    }
    final way = from ?? to ?? 0;
    final turn = to == null ? 0.0 : (to - way + pi) % (2 * pi) - pi;
    _addRow(point, reach, way + turn / 2 - pi / 2);
    if (to == null) _addCap(point, way - pi / 2, reach.left, reach.right);
  }

  int _corner(Offset at, int color) {
    _positions
      ..add(at.dx)
      ..add(at.dy);
    _colors.add(color);
    return _colors.length - 1;
  }

  void _addRow(Offset point, Reach reach, double left) {
    final way = Offset.fromDirection(left);
    final row = _corner(point + way * (reach.left + soft), _clear);
    _corner(point + way * max(0, reach.left - soft), _full);
    _corner(point - way * max(0, reach.right - soft), _full);
    _corner(point - way * (reach.right + soft), _clear);
    if (_lastRow case final last?) {
      for (var strip = 0; strip < 3; strip++) {
        _join(last + strip, row + strip);
      }
    }
    _lastRow = row;
  }

  /// Fills the space between the corners [a] and [b] and the ones after them.
  void _join(int a, int b) => _indices.addAll([a, a + 1, b, a + 1, b + 1, b]);

  /// Half a disc, from the angle [start] on clockwise. It fits the end of a
  /// ribbon that reaches [first] on that side and [last] on the other.
  void _addCap(Offset point, double start, double first, double last) {
    const steps = 12;
    final middle = _corner(point, _full);
    for (var i = 0; i <= steps; i++) {
      final way = Offset.fromDirection(start + pi * i / steps);
      final radius = first + (last - first) * i / steps;
      final inner = _corner(point + way * max(0, radius - soft), _full);
      _corner(point + way * (radius + soft), _clear);
      if (i > 0) {
        _indices.addAll([middle, inner - 2, inner]);
        _join(inner - 2, inner);
      }
    }
  }

  Vertices build() => Vertices.raw(
    VertexMode.triangles,
    Float32List.fromList(_positions),
    colors: Int32List.fromList(_colors),
    indices: Uint16List.fromList(_indices),
  );
}
