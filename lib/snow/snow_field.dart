import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' show Offset;

import 'package:steamy_draw/snow/snow_kind.dart';
import 'package:steamy_draw/snow/snow_letters.dart';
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
    this.tallness = 36,
    this._seed = 1,
  }) : heights = Float32List(width * height),
       pixels = Uint8List(width * height * 8),
       _depth = depth ?? _kind.depth {
    lieDown();
  }

  final int width, height;
  final Float32List heights;

  /// How many cells a height of 1 is as long as.
  final double tallness;

  /// [heights] and their slopes as a picture, and below it their light and
  /// shadow as another. See `shaders/snow.frag`.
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

  /// The field is looked after in tiles, so that a crumb that lands far away
  /// costs no more than one nearby.
  static const _tile = 16;
  late final int _across = (width + _tile - 1) ~/ _tile;
  late final int _down = (height + _tile - 1) ~/ _tile;

  /// For how many more steps the snow in each tile may slide.
  late final Uint8List _restless = Uint8List(_across * _down);

  /// Which tiles [pixels] are out of date in.
  late final Uint8List _changed = Uint8List(_across * _down);
  bool _hasChanged = false;

  /// Which tiles are not as [_saved] any more.
  late final Uint8List _unsaved = Uint8List(_across * _down);
  SavedSnow? _saved;

  /// Which tiles lie in another light because of that.
  late final Uint8List _relit = Uint8List(_across * _down);

  /// At least as high as the highest snow.
  double get most => _most;
  double _most = 0;
  bool get hasChanged => _hasChanged;

  bool isResting = true;

  /// As if nobody had ever touched it.
  void lieDown() {
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        heights[y * width + x] = _untouched(x, y);
      }
    }
    _restless.fillRange(0, _restless.length, 0);
    isResting = true;
    _unsaved.fillRange(0, _unsaved.length, 1);
    _paintAll();
  }

  double _untouched(int x, int y) {
    final drift = _noise(_drifts, x, y) - 0.5;
    final lump = _noise(_lumps, x, y) - 0.5;
    // Snow gathers on the lower edge and in the corners of a window.
    final down = y / height;
    final aside = (x / width - 0.5).abs() * 2;
    final gathered =
        0.22 * down * down * down * down * down +
        0.10 * aside * aside * aside * aside;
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
    _unsaved.fillRange(0, _unsaved.length, 1);
    _paintAll();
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

  /// Presses shapes with these [outlines] in, as if drawn with a fingertip of
  /// [radius].
  void pressIn(List<List<Offset>> outlines, double radius) {
    final wide = max(2, (radius * 0.4).round());
    final around = wide * 2 + 2;
    var left = width, top = height, right = 0, bottom = 0;
    for (final point in outlines.expand((outline) => outline)) {
      left = min(left, point.dx.floor() - around);
      top = min(top, point.dy.floor() - around);
      right = max(right, point.dx.ceil() + around);
      bottom = max(bottom, point.dy.ceil() + around);
    }
    left = max(0, left);
    top = max(0, top);
    right = min(width, right);
    bottom = min(height, bottom);
    if (left >= right || top >= bottom) return;

    final columns = right - left, rows = bottom - top;
    final corner = Offset(left + 0.0, top + 0.0);
    final pressed = fillOutlines(
      [
        for (final outline in outlines)
          [for (final point in outline) point - corner],
      ],
      columns,
      rows,
    );
    final wall = max(1, (radius * _kind.wall * 0.6).round());
    final inner = evenedOut(pressed, columns, rows, wall);
    final near = evenedOut(pressed, columns, rows, wide);
    final most = _depth + 0.16 + _depth * 0.55;
    var n = 0;
    for (var row = top; row < bottom; row++) {
      for (var column = left; column < right; column++, n++) {
        if (near[n] <= 0) continue;
        final i = row * width + column;
        final lump = _roughness(column, row);
        if (pressed[n] > 0.5 + (lump - 0.5) * 0.3 * _kind.lumps) {
          final up = ((1 - inner[n]) * 2).clamp(0.0, 1.0);
          final grain = _noise(_grains, column, row);
          final trace = _kind.left * max(0.0, grain * 2.2 - 1.25);
          heights[i] = min(heights[i], max(up * up * 0.9, trace));
        } else {
          final space = max(0.0, 1 - heights[i] / most);
          final piled =
              near[n] *
              _depth *
              1.6 *
              _kind.heaped *
              max(0.05, 1 + (lump - 0.5) * 2.2 * _kind.lumps);
          heights[i] = min(1, heights[i] + piled * space * _hold(heights[i]));
        }
      }
    }
    _stir(left, top, right, bottom);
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
    for (var y = top ~/ _tile; y <= (bottom - 1) ~/ _tile; y++) {
      for (var x = left ~/ _tile; x <= (right - 1) ~/ _tile; x++) {
        _restless[y * _across + x] = 24;
        _changed[y * _across + x] = 1;
        _unsaved[y * _across + x] = 1;
      }
    }
    isResting = false;
    _hasChanged = true;
  }

  /// Lets steep snow slide a bit, more easily down the glass than up.
  void settle() {
    if (isResting) return;
    isResting = true;
    for (var row = 0; row < _down; row++) {
      for (var column = 0; column < _across; column++) {
        final tile = row * _across + column;
        if (_restless[tile] == 0) continue;
        isResting = false;
        _moved = 0;
        _settleTile(column * _tile, row * _tile);
        if (_moved < _unseen) {
          _restless[tile] = 0;
          continue;
        }
        _restless[tile]--;
        _changed[tile] = 1;
        _hasChanged = true;
        _markUnsaved(row, column);
      }
    }
  }

  /// The most that slid anywhere in a tile, and how little nobody sees.
  double _moved = 0;
  static const _unseen = 0.0015;

  void _settleTile(int left, int top) {
    final right = min(width - 1, left + _tile);
    final bottom = min(height - 1, top + _tile);
    for (var y = top; y < bottom; y++) {
      for (var x = left; x < right; x++) {
        final i = y * width + x;
        if (_kind.wetness == 1) _melt(x, y, i);
        final steep = _kind.slope * (0.55 + 0.9 * _noise(_lumps, x, y));
        _slide(i, i + 1, steep, steep);
        _slide(i, i + width, steep * 0.75, steep * 1.35);
        // Without the corners, round holes would turn square.
        _slide(i, i + width + 1, steep * 1.1, steep * 1.8);
        if (x > 0) _slide(i, i + width - 1, steep * 1.1, steep * 1.8);
      }
    }
  }

  /// Wet snow doesn't last in thin bits with bare glass all around.
  void _melt(int x, int y, int i) {
    const near = 5;
    final height = heights[i];
    if (height <= 0 || height > 0.25) return;
    if (x < near || y < near || x >= width - near || y >= this.height - near) {
      return;
    }
    if (heights[i - near] > _bare ||
        heights[i + near] > _bare ||
        heights[i - near * width] > _bare ||
        heights[i + near * width] > _bare) {
      return;
    }
    final left = max(0.0, height * 0.88 - 0.002);
    heights[i] = left;
    if (height - left > _moved) _moved = height - left;
  }

  /// Less snow than this can't be seen.
  static const _bare = 0.01;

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
    if (amount > _moved) _moved = amount;
  }

  /// Brings [pixels] up to date.
  void paint() {
    if (!_hasChanged) return;
    _hasChanged = false;
    for (var row = 0; row < _down; row++) {
      for (var column = 0; column < _across; column++) {
        final tile = row * _across + column;
        if (_changed[tile] == 0) continue;
        _changed[tile] = 0;
        final left = column * _tile, top = row * _tile;
        // Sliding snow and the slopes reach into the tiles around.
        _paint(
          max(0, left - 2),
          max(0, top - 2),
          min(width, left + _tile + 2),
          min(height, top + _tile + 2),
        );
        _markRelit(left, top);
      }
    }
    _lightTiles();
  }

  void _lightTiles() {
    for (var row = 0; row < _down; row++) {
      for (var column = 0; column < _across; column++) {
        final tile = row * _across + column;
        if (_relit[tile] == 0) continue;
        _relit[tile] = 0;
        final left = column * _tile, top = row * _tile;
        _light(left, top, min(width, left + _tile), min(height, top + _tile));
      }
    }
  }

  /// The light comes from the upper left, so shadows fall to the lower right.
  void _markRelit(int left, int top) {
    final around = _skyFar + 2, shadow = _shadowFar + 2;
    final lastColumn = min(width - 1, left + _tile + shadow) ~/ _tile;
    final lastRow = min(height - 1, top + _tile + shadow) ~/ _tile;
    for (var y = max(0, top - around) ~/ _tile; y <= lastRow; y++) {
      for (var x = max(0, left - around) ~/ _tile; x <= lastColumn; x++) {
        _relit[y * _across + x] = 1;
      }
    }
  }

  /// Towards the light, for a height of 1. As in `shaders/snow.frag`.
  static const _lightX = -0.50 / 0.605, _lightY = -0.62 / 0.605;
  static const _shadowSteps = 7, _shadowTop = 0.5;

  /// Cells to look at on the way to the light, and how high the light is there.
  late final Int32List _stepX = Int32List(_shadowSteps);
  late final Int32List _stepY = Int32List(_shadowSteps);
  late final Float64List _stepUp = _makeSteps();
  late final int _shadowFar = (-_lightY * tallness * _shadowTop).ceil();
  late final int _skyFar = max(1, (tallness * 0.30).round());

  Float64List _makeSteps() {
    final ups = Float64List(_shadowSteps);
    for (var i = 0; i < _shadowSteps; i++) {
      final up = (i + 0.7) / _shadowSteps * _shadowTop;
      final x = _stepX[i] = (_lightX * up * tallness).round();
      final y = _stepY[i] = (_lightY * up * tallness).round();
      // How high the light really is above that whole cell.
      ups[i] = max(
        0.01,
        (x * _lightX + y * _lightY) /
            (tallness * (_lightX * _lightX + _lightY * _lightY)),
      );
    }
    return ups;
  }

  /// Works out shadows, and how much of the sky is hidden by snow around.
  void _light(int left, int top, int right, int bottom) {
    final heights = this.heights, pixels = this.pixels;
    final width = this.width, height = this.height;
    final ups = _stepUp;
    final far = _skyFar, near = (far * 0.3).round();
    final margin = max(far, _shadowFar) + 1;
    final isInside =
        left >= margin &&
        top >= margin &&
        right <= width - margin &&
        bottom <= height - margin;
    final dark = _dark..fillRange(0, _dark.length, 0);
    final walls = _walls..fillRange(0, _walls.length, 0);

    // One place to look at after the other, each for all cells: such simple
    // loops are what phones are quickest at.
    void look(int byX, int byY, double up, double soft, Float32List found) {
      final by = byY * width + byX, addsUp = soft == 0;
      var n = 0;
      for (var y = top; y < bottom; y++) {
        final end = y * width + right;
        var cell = y * width + left;
        if (isInside) {
          if (addsUp) {
            for (; cell < end; cell++, n++) {
              final over = heights[cell + by] - heights[cell];
              if (over > 0) found[n] += over;
            }
          } else {
            for (; cell < end; cell++, n++) {
              final over = (heights[cell + by] - heights[cell] - up) * soft;
              if (over > found[n]) found[n] = over;
            }
          }
          continue;
        }
        // Beyond the border, the snow goes on as it is there.
        final thereRow = (y + byY).clamp(0, height - 1) * width;
        for (var x = left; x < right; x++, cell++, n++) {
          final there = heights[thereRow + (x + byX).clamp(0, width - 1)];
          final over = there - heights[cell] - up;
          if (over <= 0) continue;
          found[n] = addsUp ? found[n] + over : max(found[n], over * soft);
        }
      }
    }

    for (var i = 0; i < _shadowSteps; i++) {
      final soft = 1 / (0.035 + ups[i] * 0.35);
      look(_stepX[i], _stepY[i], ups[i] + 0.012, soft, dark);
    }
    look(far, near, 0, 0, walls);
    look(-far, -near, 0, 0, walls);
    look(-near, far, 0, 0, walls);
    look(near, -far, 0, 0, walls);

    var n = 0;
    for (var y = top; y < bottom; y++) {
      var i = ((height + y) * width + left) * 4;
      for (var x = left; x < right; x++, i += 4, n++) {
        final shadow = dark[n];
        pixels[i] = shadow >= 1 ? 0 : (255.5 - shadow * 255).toInt();
        // Four walls of 1 are the most.
        pixels[i + 1] = (walls[n] * 63.75 + 0.5).toInt();
        pixels[i + 3] = 255;
      }
    }
  }

  /// For the cells of one tile.
  final Float32List _dark = Float32List(_tile * _tile);
  final Float32List _walls = Float32List(_tile * _tile);

  void _paint(int left, int top, int right, int bottom) {
    final heights = this.heights, pixels = this.pixels, width = this.width;
    var most = _most;
    for (var y = top; y < bottom; y++) {
      final row = y * width;
      final above = y == 0 ? row : row - width;
      final below = y == height - 1 ? row : row + width;
      var i = (row + left) * 4;
      for (var x = left; x < right; x++, i += 4) {
        final before = x == 0 ? 0 : x - 1;
        final after = x == width - 1 ? x : x + 1;
        // Heights are 0 to 1, so nothing can get out of the range of a byte.
        // Half the difference of two cells: a slope of 0.5 is the most.
        final here = heights[row + x];
        if (here > most) most = here;
        pixels[i] = (here * 255 + 0.5).toInt();
        pixels[i +
            1] = (128.5 + (heights[row + after] - heights[row + before]) * 127)
            .toInt();
        pixels[i + 2] =
            (128.5 + (heights[below + x] - heights[above + x]) * 127).toInt();
        pixels[i + 3] = 255;
      }
    }
    _most = min(1, most);
  }

  void _paintAll() {
    _most = 0;
    _paint(0, 0, width, height);
    _relit.fillRange(0, _relit.length, 1);
    _lightTiles();
    _hasChanged = true;
  }

  /// Snow that slides may leave its tile.
  void _markUnsaved(int row, int column) {
    for (var y = max(0, row - 1); y <= min(_down - 1, row + 1); y++) {
      for (var x = max(0, column - 1); x <= min(_across - 1, column + 1); x++) {
        _unsaved[y * _across + x] = 1;
      }
    }
  }

  /// All there is to bring this snow back with [restore].
  SavedSnow save() {
    final before = _saved;
    final saved = SavedSnow._(_depth, [
      for (var tile = 0; tile < _unsaved.length; tile++)
        before != null && _unsaved[tile] == 0
            ? before._tiles[tile]
            : _saveTile(tile),
    ]);
    _unsaved.fillRange(0, _unsaved.length, 0);
    return _saved = saved;
  }

  Uint16List _saveTile(int tile) {
    final saved = Uint16List(_tile * _tile);
    _forCellsOf(
      tile,
      (cell, i) => saved[i] = (heights[cell] * 65535 + 0.5).toInt(),
    );
    return saved;
  }

  void _forCellsOf(int tile, void Function(int cell, int i) visit) {
    final left = tile % _across * _tile, top = tile ~/ _across * _tile;
    final right = min(width, left + _tile), bottom = min(height, top + _tile);
    for (var y = top; y < bottom; y++) {
      var i = (y - top) * _tile;
      for (var x = left; x < right; x++) {
        visit(y * width + x, i++);
      }
    }
  }

  void restore(SavedSnow saved) {
    final before = _saved;
    final share = _depth / saved._depth;
    for (var tile = 0; tile < _unsaved.length; tile++) {
      final isSame =
          before != null &&
          _unsaved[tile] == 0 &&
          before._depth == saved._depth &&
          identical(before._tiles[tile], saved._tiles[tile]);
      if (isSame) continue;
      final values = saved._tiles[tile];
      _forCellsOf(
        tile,
        (cell, i) => heights[cell] = min(1, values[i] / 65535 * share),
      );
      _changed[tile] = 1;
      _hasChanged = true;
    }
    _restless.fillRange(0, _restless.length, 0);
    isResting = true;
    _saved = saved;
    _unsaved.fillRange(0, _unsaved.length, share == 1 ? 0 : 1);
  }
}

/// How snow lay at one moment. Two of them share all tiles that are the same,
/// so that a long drawing takes little memory.
class SavedSnow {
  SavedSnow._(this._depth, this._tiles);

  final double _depth;
  final List<Uint16List> _tiles;
}
