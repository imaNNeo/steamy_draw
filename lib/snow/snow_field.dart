import 'dart:math';
import 'dart:typed_data';

import 'package:steamy_draw/snow/snow_kind.dart';
import 'package:steamy_draw/snow/snow_noise.dart';

/// Snow as a field of heights, 0 (bare glass) to 1.
///
/// A finger pushes it aside, where it piles up, and piles that are too steep
/// slide until they rest. All lengths are in cells.
class SnowField {
  SnowField(
    this.width,
    this.height,
    this._kind, {
    double? depth,
    this._seed = 1,
  }) : heights = Float32List(width * height),
       pixels = Uint8List(width * height * 4),
       _depth = depth ?? _kind.depth {
    _lieDown();
  }

  final int width, height;
  final Float32List heights;

  /// [heights] and their slopes as a picture, see `shaders/snow.frag`.
  final Uint8List pixels;

  final int _seed;
  final SnowKind _kind;
  double _depth;

  /// How thick untouched snow lies.
  double get depth => _depth;

  static const _noiseSize = 256;

  /// Shared by all fields: drifts, lumps and grains.
  static final Float32List _drifts = softNoise(_noiseSize, const [
    (3, 1),
    (7, 0.5),
    (17, 0.22),
    (43, 0.12),
  ], 5);
  static final Float32List _lumps = softNoise(_noiseSize, const [
    (23, 1),
    (51, 0.7),
    (111, 0.3),
  ], 11);
  static final Float32List _grains = softNoise(_noiseSize, const [
    (61, 0.7),
    (128, 1),
  ], 23);

  double _noise(Float32List noise, int x, int y) =>
      noise[((y + _seed * 37) & 255) * _noiseSize + ((x + _seed * 91) & 255)];

  /// The cells that may still slide: left, top, right and bottom, and for how
  /// many more steps.
  int _left = 0, _top = 0, _right = 0, _bottom = 0, _restless = 0;

  /// Whether [pixels] are out of date.
  bool hasChanged = true;

  bool get isResting => _restless <= 0;

  void _lieDown() {
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        heights[y * width + x] = _untouched(x, y);
      }
    }
    _paint(0, 0, width, height);
  }

  double _untouched(int x, int y) {
    final drift = _noise(_drifts, x, y) - 0.5;
    final lump = _noise(_lumps, x, y) - 0.5;
    // Snow gathers on the lower edge and in the corners of a window.
    final down = y / height;
    final aside = (x / width - 0.5).abs() * 2;
    final gathered = 0.22 * pow(down, 5) + 0.10 * pow(aside, 4);
    return (_depth *
            (0.94 + 0.5 * drift + 0.10 * _kind.lumps * lump + gathered))
        .clamp(0.0, 1.0);
  }

  /// Makes all of the snow thicker or thinner, wiped lines included.
  set depth(double value) {
    if (value == _depth) return;
    final share = value / _depth;
    _depth = value;
    for (var i = 0; i < heights.length; i++) {
      heights[i] = min(1, heights[i] * share);
    }
    _paint(0, 0, width, height);
  }

  /// How high the snow is around a point, 0 outside of the field.
  double at(double x, double y) {
    final column = x.floor(), row = y.floor();
    if (column < 0 || row < 0 || column >= width || row >= height) return 0;
    return heights[row * width + column];
  }

  /// Wipes along a line with a fingertip of [radius]. Returns how much snow
  /// came loose altogether, in cells filled to the top.
  double wipe(
    double fromX,
    double fromY,
    double toX,
    double toY,
    double radius,
  ) {
    final way = sqrt(pow(toX - fromX, 2) + pow(toY - fromY, 2));
    final steps = max(1, (way / (radius * 0.28)).ceil());
    final alongX = way == 0 ? 0.0 : (toX - fromX) / way;
    final alongY = way == 0 ? 0.0 : (toY - fromY) / way;
    var loose = 0.0;
    for (var i = 1; i <= steps; i++) {
      loose += _press(
        fromX + (toX - fromX) * i / steps,
        fromY + (toY - fromY) * i / steps,
        alongX,
        alongY,
        radius,
      );
    }
    return loose;
  }

  double _press(double x, double y, double alongX, double alongY, double r) {
    const reach = 1.55;
    final left = max(0, (x - r * reach).floor());
    final right = min(width, (x + r * reach).ceil() + 1);
    final top = max(0, (y - r * reach).floor());
    final bottom = min(height, (y + r * reach).ceil() + 1);
    if (left >= right || top >= bottom) return 0;

    final inside = 1 - _kind.wall;
    var pushed = 0.0, room = 0.0;
    for (var row = top; row < bottom; row++) {
      for (var column = left; column < right; column++) {
        final dx = (column - x) / r, dy = (row - y) / r;
        final lump = _roughness(column, row);
        // The border of the line is as uneven as the snow is lumpy.
        final far =
            sqrt(dx * dx + dy * dy) * (1 + (lump - 0.5) * 0.22 * _kind.lumps);
        final i = row * width + column;
        if (far < 1) {
          var floor = 0.0;
          if (far > inside) {
            final up = (far - inside) / _kind.wall;
            floor = up * up * 0.9;
          }
          // Traces stay in streaks along the way of the finger.
          final grain = _noise(_grains, column, row);
          final trace = _kind.left * max(0.0, grain * 2.2 - 1.25);
          // Rubbing on takes the traces away as well.
          floor = max(floor, min(trace, heights[i] * 0.93));
          final over = heights[i] - floor;
          if (over > 0) {
            pushed += over;
            heights[i] = floor;
          }
        } else if (far < reach) {
          room +=
              _heapAt(far, dx, dy, alongX, alongY, lump) * _hold(heights[i]);
        }
      }
    }
    if (pushed > 0.0001 && room > 0) {
      // Where there is little snow around, little of it stays: the rest falls.
      final around = min(1.0, room / _fullRoom(r));
      final each = pushed * _kind.heaped * around / room;
      final most = _depth + 0.16 + _depth * 0.55;
      for (var row = top; row < bottom; row++) {
        for (var column = left; column < right; column++) {
          final dx = (column - x) / r, dy = (row - y) / r;
          final lump = _roughness(column, row);
          final far =
              sqrt(dx * dx + dy * dy) * (1 + (lump - 0.5) * 0.22 * _kind.lumps);
          if (far < 1 || far >= reach) continue;
          final i = row * width + column;
          final space = max(0.0, 1 - heights[i] / most);
          final share =
              _heapAt(far, dx, dy, alongX, alongY, lump) * _hold(heights[i]);
          heights[i] = min(1, heights[i] + min(each * share * space, 0.12));
        }
      }
    }
    _stir(left, top, right, bottom);
    return pushed;
  }

  /// Snow piles up on snow. From bare glass it falls off.
  double _hold(double height) =>
      ((height - 0.06) / (_depth * 0.6)).clamp(0.0, 1.0);

  /// About what [_heapAt] adds up to around a finger with snow on all sides.
  double _fullRoom(double r) => r * r * 1.1;

  /// Lumps with grains on them.
  double _roughness(int x, int y) =>
      0.65 * _noise(_lumps, x, y) + 0.35 * _noise(_grains, x, y);

  /// How much of the pushed snow goes to a place around the finger: most of it
  /// ahead, some to the sides, and none behind.
  double _heapAt(
    double far,
    double dx,
    double dy,
    double alongX,
    double alongY,
    double lump,
  ) {
    final ahead = (dx * alongX + dy * alongY) / far;
    final direction = max(0.0, 0.45 + 0.75 * ahead);
    final ring = 1 - ((far - 1.18) / 0.37).abs();
    if (ring <= 0) return 0;
    return ring * direction * max(0.05, 1 + (lump - 0.5) * 2.2 * _kind.lumps);
  }

  /// Puts a little heap of snow down, or takes some away with a [size] below 0.
  void heap(double x, double y, double radius, double size) {
    final left = max(0, (x - radius).floor());
    final right = min(width, (x + radius).ceil() + 1);
    final top = max(0, (y - radius).floor());
    final bottom = min(height, (y + radius).ceil() + 1);
    if (left >= right || top >= bottom) return;
    for (var row = top; row < bottom; row++) {
      for (var column = left; column < right; column++) {
        final dx = (column - x) / radius, dy = (row - y) / radius;
        final round = 1 - dx * dx - dy * dy;
        if (round <= 0) continue;
        final i = row * width + column;
        final lump = 0.2 + 1.6 * _noise(_grains, column, row);
        heights[i] = (heights[i] + size * round * lump).clamp(0.0, 1.0);
      }
    }
    _stir(left, top, right, bottom);
  }

  void _stir(int left, int top, int right, int bottom) {
    if (_restless <= 0) {
      _left = left;
      _top = top;
      _right = right;
      _bottom = bottom;
    } else {
      _left = min(_left, left);
      _top = min(_top, top);
      _right = max(_right, right);
      _bottom = max(_bottom, bottom);
    }
    _restless = 36;
    hasChanged = true;
  }

  /// Lets steep snow slide a bit, more easily down the glass than up.
  void settle() {
    if (_restless <= 0) return;
    _restless--;
    final left = max(0, _left - 2), right = min(width - 1, _right + 2);
    final top = max(0, _top - 2), bottom = min(height - 1, _bottom + 2);
    for (var y = top; y < bottom; y++) {
      for (var x = left; x < right; x++) {
        final i = y * width + x;
        final steep = _kind.slope * (0.55 + 0.9 * _noise(_lumps, x, y));
        _slide(i, i + 1, steep, steep);
        _slide(i, i + width, steep * 0.75, steep * 1.35);
        // Without the corners, round holes would turn square.
        _slide(i, i + width + 1, steep * 1.1, steep * 1.8);
        if (x > 0) _slide(i, i + width - 1, steep * 1.1, steep * 1.8);
      }
    }
    hasChanged = true;
  }

  /// [steep] is what holds from [a] to [b] and [back] the other way around.
  void _slide(int a, int b, double steep, double back) {
    final rise = heights[a] - heights[b];
    if (rise > steep) {
      _move(a, b, rise - steep);
    } else if (-rise > back) {
      _move(b, a, -rise - back);
    }
  }

  void _move(int from, int to, double much) {
    // Snow holds on to the edge of bare glass, or lines would close again.
    final amount = much * (heights[to] < 0.05 ? 0.012 : 0.2);
    heights[from] -= amount;
    heights[to] += amount;
  }

  /// Brings [pixels] up to date.
  void paint() {
    if (!hasChanged) return;
    _paint(
      max(0, _left - 4),
      max(0, _top - 4),
      min(width, _right + 4),
      min(height, _bottom + 4),
    );
  }

  void _paint(int left, int top, int right, int bottom) {
    for (var y = top; y < bottom; y++) {
      final above = max(0, y - 1) * width,
          below = min(height - 1, y + 1) * width;
      for (var x = left; x < right; x++) {
        final across =
            heights[y * width + min(width - 1, x + 1)] -
            heights[y * width + max(0, x - 1)];
        final down = heights[below + x] - heights[above + x];
        final i = (y * width + x) * 4;
        pixels[i] = (heights[y * width + x] * 255).round();
        // Half the difference of two cells, so a slope of 0.5 is the most.
        pixels[i + 1] = (128 + across * 127.5).round().clamp(0, 255);
        pixels[i + 2] = (128 + down * 127.5).round().clamp(0, 255);
        pixels[i + 3] = 255;
      }
    }
    hasChanged = false;
  }

  /// All there is to bring this snow back with [restore].
  Uint16List save() {
    final saved = Uint16List(heights.length);
    for (var i = 0; i < saved.length; i++) {
      saved[i] = (heights[i] * 65535).round();
    }
    return saved;
  }

  void restore(Uint16List saved) {
    for (var i = 0; i < saved.length; i++) {
      heights[i] = saved[i] / 65535;
    }
    _restless = 0;
    _paint(0, 0, width, height);
  }
}
