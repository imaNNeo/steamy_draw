import 'dart:math';
import 'dart:ui';

/// Water on the glass, as far as it takes to paint it.
abstract interface class Bead {
  Offset get head;

  /// Unit vector that the bead hangs down in.
  Offset get heading;

  /// Size of the bead when it has all its water, and its size now.
  double get radius;
  double get size;
}

/// A bead of water and the clear trail it leaves behind.
///
/// It never stops halfway: it gathers, sets off gently, wanders down at an ever
/// so slightly changing pace, and loses water to its trail until nothing is
/// left of it or it has run off the photo.
class Drop implements Bead {
  /// [phase] sets how it wanders, [delay] how many seconds from now it comes.
  Drop({
    required Offset start,
    required this.radius,
    required double distance,
    this.phase = 0,
    double delay = 0,
  }) : _head = start,
       _distance = distance,
       _left = distance,
       _age = -delay,
       trail = [start],
       _sizes = [radius * _smallest];

  /// [other] as it is on a photo where its places are [place], and [scale]
  /// times as large. It runs on from there by itself.
  Drop.moved(Drop other, Offset Function(Offset) place, double scale)
    : radius = other.radius * scale,
      phase = other.phase,
      trail = [for (final point in other.trail) place(point)],
      _sizes = [for (final size in other._sizes) size * scale],
      _distance = other._distance * scale,
      _left = other._left * scale,
      _age = other._age,
      _head = place(other._head),
      _velocity = other._velocity * scale,
      _heading = other._heading;

  /// Seconds it takes for a new bead to gather its water.
  static const _growing = 0.35;

  /// A new bead's share of its final size.
  static const _smallest = 0.2;

  /// Seconds it takes to follow a new direction or speed.
  static const _inertia = 0.22;

  /// The last share of its way, on which a drop dries up.
  static const _drying = 0.22;

  @override
  final double radius;
  final double phase;

  /// Where it was, a fraction of [radius] apart, without the [head].
  final List<Offset> trail;

  /// Size of the bead at each point of [trail].
  final List<double> _sizes;

  final double _distance;
  double _left;
  double _age;
  Offset _head;
  Offset _velocity = Offset.zero;
  Offset _heading = const Offset(0, 1);

  @override
  Offset get head => _head;

  @override
  Offset get heading => _heading;

  bool get isVisible => _age > 0 && size > 0;

  /// Whether it still changes.
  bool get isRunning => _left > 0;

  @override
  double get size {
    final gathered = _eased(_age / _growing);
    final left = _left / _distance;
    return radius *
        (_smallest + (1 - _smallest) * gathered) *
        (0.7 + 0.3 * left) *
        _eased(left / _drying);
  }

  /// Size of the bead when it was at point [i] of [trail].
  double sizeAt(int i) => _sizes[i];

  /// Moves on by [seconds] towards [down], a unit vector. [unit] is the shortest
  /// side of the photo, and past [bounds] there is nothing to see any more.
  void move(
    double seconds, {
    required Offset down,
    required double unit,
    required Rect bounds,
  }) {
    if (!isRunning) return;
    final isNew = _age <= 0;
    _age += seconds;
    if (_age <= 0) return;
    if (isNew) _heading = down;

    // Heavy drops are faster, and all slow down a little as they dry up.
    final weight = (radius / (unit * 0.014)).clamp(0.3, 1.0);
    final left = _left / _distance;
    final way = (_distance - _left) / radius;
    final pace =
        unit *
        (0.16 + 0.24 * weight) *
        _eased(_age / (_growing * 2)) *
        (0.45 + 0.55 * _eased(left / _drying)) *
        (1 +
            0.16 * sin(_age * 2.1 + phase) +
            0.1 * sin(_age * 3.7 + phase * 3));
    // The path wanders with the distance, so that its shape suits any pace.
    final lean =
        0.17 * sin(way * 0.13 + phase * 2) + 0.1 * sin(way * 0.31 + phase * 5);
    final wanted = (down + Offset(-down.dy, down.dx) * lean) * pace;
    _velocity += (wanted - _velocity) * (1 - exp(-seconds / _inertia));

    final speed = _velocity.distance;
    if (speed <= 0) return;
    final step = min(speed * seconds, _left);
    _head += _velocity * (step / speed);
    _left -= max(step, unit * 0.02 * seconds);
    // While it turns back, it is too slow to tell where it hangs.
    _heading = turnedTo(
      _velocity / speed,
      from: _heading,
      share: 1 - exp(-seconds * 12 * min(1, speed / (unit * 0.05))),
    );

    if ((_head - trail.last).distance >= radius * 0.4) {
      trail.add(_head);
      _sizes.add(size);
    }
    if (_left < radius * 0.02 || !bounds.contains(_head)) _left = 0;
  }

  /// From 0 to 1, without a jolt at either end.
  static double _eased(double t) {
    final x = t.clamp(0.0, 1.0);
    return x * x * (3 - 2 * x);
  }
}

/// The unit vector [from] turned a [share] of the way to [to].
Offset turnedTo(Offset to, {required Offset from, required double share}) {
  final angle = (to.direction - from.direction + pi) % (2 * pi) - pi;
  return Offset.fromDirection(from.direction + angle * share);
}
