import 'dart:math';
import 'dart:ui';

import 'package:steamy_draw/editor/engine/drop.dart';

/// A drop of melted snow on clean glass. Lengths are in pixels of the snow.
class MeltDrop implements Bead {
  MeltDrop(this._head, this._full, {required this.wait, required this.heading});

  Offset _head;
  double _full;

  /// Seconds until it shows up.
  double wait;

  /// Seconds that it holds on before it runs down, if it is heavy enough.
  double holds = double.infinity;

  double _age = 0;
  double _speed = 0;

  /// How it wanders, and how far it still goes until it leaves a bead behind.
  double _phase = 0, _untilBead = 0;

  /// Goes down to 0 where snow or a finger takes it away.
  double _fades = 1;
  bool _isGoing = false;

  /// How much of it the snow in front of it lets through, 0 to 1.
  double _seen = 1;
  bool _isHidden = false;

  @override
  Offset get head => _head;
  @override
  Offset heading;
  @override
  double get radius => _full;
  @override
  double get size {
    final grown = min(1.0, _age / 0.9);
    return _full * grown * (2 - grown) * _fades * _seen;
  }

  bool get isRunning => _speed > 0;
}

/// Water that comes out of wet snow where it was wiped. It gathers near the
/// snow, and the heaviest drops run down.
class SnowWater {
  SnowWater({
    required this._random,
    required this._heightAt,
    required this._size,
    required this._wetness,
  });

  final Random _random;

  /// How high the snow is at a place.
  final double Function(Offset place) _heightAt;
  final Size _size;
  final double _wetness;

  /// How many times the usual water there is.
  double flow = 1;

  final List<MeltDrop> _drops = [];

  Iterable<MeltDrop> get drops => _drops.where((drop) => drop.size > 0.3);

  /// More than this many would be rain.
  static const _most = 110;

  /// Snow lower than this counts as clean glass.
  static const _clean = 0.03;

  /// Whether anything will still change.
  bool get isMoving => _drops.any(
    (drop) =>
        drop._age < 0.9 ||
        drop._isGoing ||
        drop._seen != (drop._isHidden ? 0 : 1) ||
        drop.isRunning ||
        drop.holds.isFinite,
  );

  double _between(double low, double high) =>
      low + (high - low) * _random.nextDouble();

  /// Snow was wiped away at [place] with a fingertip of [radius].
  void melt(Offset place, double radius) {
    if (_wetness == 0) return;
    for (final drop in _drops) {
      if ((drop._head - place).distance < radius + drop._full * 0.5) {
        drop._isGoing = true;
      }
    }
    if (_drops.length >= _most ||
        _random.nextDouble() > 0.9 * _wetness * flow) {
      return;
    }
    // Around the line, where it will be known later what is left of the snow.
    final off = Offset.fromDirection(
      _between(0, 2 * pi),
      radius * sqrt(_random.nextDouble()) * 1.05,
    );
    _add(place + off, _anySize(), wait: _between(0.5, 3));
  }

  /// The finger is lifted after it was at the places of [way]. Now and then a
  /// heavy drop gathers under the snow above them, and runs down.
  void drip(List<Offset> way) {
    if (_wetness * flow == 0 || way.isEmpty) return;
    final count = (way.length / 7 * _wetness * flow).ceil().clamp(1, 7);
    for (var i = 0; i < count; i++) {
      final heavy = _drops.where((drop) => drop._full > 3.6 && !drop._isGoing);
      if (heavy.length >= 7 * max(1, flow * 0.6)) return;
      final place = way[_random.nextInt(way.length)];
      for (var y = place.dy; y > 0; y -= 4) {
        if (_heightAt(Offset(place.dx, y)) <= 0.1) continue;
        final radius = _between(3.8, 5.8);
        _add(
          Offset(place.dx, y + 6 + radius),
          radius,
          wait: _between(0.2, 3.5),
        );
        break;
      }
    }
  }

  /// The snow has changed all at once.
  void coverUp() =>
      _drops.removeWhere((drop) => _heightAt(drop._head) > _clean);

  /// Many fine ones and few large ones.
  double _anySize() => 0.9 + 5.4 * pow(_random.nextDouble(), 3.4);

  MeltDrop _add(Offset place, double radius, {double wait = 0}) {
    final drop = MeltDrop(
      place,
      radius,
      wait: wait,
      heading: Offset.fromDirection(pi / 2 + _between(-0.22, 0.22)),
    );
    drop._phase = _between(0, 40);
    _drops.add(drop);
    return drop;
  }

  /// Whether there is snow within [reach] of [place], mostly above it, where
  /// water comes from.
  bool _isNearSnow(Offset place, double reach) {
    for (var i = 0; i < 8; i++) {
      final way = Offset.fromDirection(-pi / 2 + i * pi / 4, 1);
      final far = reach * (way.dy < 0 ? 1.3 : 0.7);
      if (_heightAt(place + way * far) > 0.1) return true;
    }
    return false;
  }

  /// Moves on by [seconds]. [lean] is where snow of height 1
  /// covers the glass at a place, seen from the eye.
  void move(double seconds, Offset Function(Offset place) lean) {
    for (final drop in _drops.toList()) {
      if (drop.wait > 0) {
        drop.wait -= seconds;
        if (drop.wait <= 0 && !_settlesDown(drop)) drop._fades = 0;
        continue;
      }
      drop._age += seconds;
      if (_heightAt(drop._head) > 0.09) drop._isGoing = true;
      if (drop._isGoing) {
        drop._fades -= seconds * 7;
        continue;
      }
      drop._isHidden = _isBehindSnow(drop, lean(drop._head));
      drop._seen = (drop._seen + seconds * (drop._isHidden ? -8 : 8)).clamp(
        0.0,
        1.0,
      );
      if (drop.isRunning) {
        _run(drop, seconds);
      } else if (drop.holds.isFinite) {
        drop.holds -= seconds;
        if (drop.holds <= 0) {
          drop.holds = double.infinity;
          drop._speed = 4;
        }
      }
    }
    _drops.removeWhere(
      (drop) =>
          drop._fades <= 0 || drop._head.dy > _size.height + drop._full * 2,
    );
  }

  /// Whether there is a place for the [drop] that is about to show up.
  bool _settlesDown(MeltDrop drop) {
    final place = drop._head;
    if (!(Offset.zero & _size).contains(place)) return false;
    if (_heightAt(place) > _clean) return false;
    // Far from the snow there are few, and only fine ones.
    if (!_isNearSnow(place, 16)) {
      if (_random.nextDouble() < 0.72) return false;
      drop._full = min(drop._full, _between(0.9, 2.6));
    }
    for (final other in _drops) {
      if (identical(other, drop) || other.wait > 0) continue;
      final apart = (other._head - place).distance;
      if (apart < (other._full + drop._full) * 1.25) {
        // Two that touch become one.
        _drink(other, drop._full);
        return false;
      }
    }
    if (drop._full > 3.4) drop.holds = _between(0.8, 6);
    return true;
  }

  void _drink(MeltDrop drop, double radius) {
    drop._full = min(7.5, pow(pow(drop._full, 3) + pow(radius, 3), 1 / 3) + 0);
    if (drop._full > 3.6 && !drop.isRunning && drop.holds.isInfinite) {
      drop.holds = _between(0.3, 2);
    }
  }

  /// Whether high snow beside it stands in front of the [drop].
  bool _isBehindSnow(MeltDrop drop, Offset lean) {
    for (final up in const [0.12, 0.26, 0.42]) {
      if (_heightAt(drop._head - lean * up) > up) return true;
    }
    return false;
  }

  void _run(MeltDrop drop, double seconds) {
    // Heavy ones are faster, and all stop and go a little.
    final way = drop._head.dy * 0.045 + drop._phase;
    final pace =
        pow(drop._full / 5, 1.5) * 62 * (0.62 + 0.38 * sin(way * 2.3)) + 3;
    drop._speed += (pace - drop._speed) * (1 - exp(-seconds / 0.25));
    final sway = 0.16 * sin(way) + 0.10 * sin(way * 2.7);
    final step = Offset(sway, 1) * (drop._speed * seconds);
    drop._head += step;
    drop.heading = turnedTo(
      Offset.fromDirection(pi / 2 - sway * 0.8),
      from: drop.heading,
      share: 1 - exp(-seconds * 6),
    );

    // It drinks what lies on its way.
    for (final other in _drops) {
      if (identical(other, drop) || other.wait > 0 || other._isGoing) continue;
      if (other._head.dy < drop._head.dy - drop._full * 0.3) continue;
      if ((other._head - drop._head).distance < drop._full + other._full) {
        _drink(drop, other._full);
        other._fades = 0;
      }
    }

    // And leaves beads behind, until there is too little of it left.
    drop._untilBead -= step.dy;
    drop._full -= step.dy * 0.0042;
    if (drop._untilBead <= 0) {
      drop._untilBead = _between(6, 34);
      if (_drops.length < _most) {
        final size = drop._full * _between(0.14, 0.34);
        if (size > 0.7) {
          _add(
            drop._head + Offset(_between(-0.35, 0.35), -1.6) * drop._full,
            size,
          )._age = 0.4;
        }
      }
    }
    if (drop._full < 2.6) drop._speed = 0;
  }
}
