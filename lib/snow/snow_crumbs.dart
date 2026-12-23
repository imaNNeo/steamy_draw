import 'dart:math';

import 'package:steamy_draw/snow/snow_field.dart';
import 'package:steamy_draw/snow/snow_kind.dart';

enum CrumbSort { dust, crumb, clump }

/// A bit of snow that came loose and falls. Lengths are in cells.
class Crumb {
  Crumb(
    this.sort, {
    required this.x,
    required this.y,
    required this.speedX,
    required this.speedY,
    required this.size,
    required this.life,
    required this.shape,
  });

  final CrumbSort sort;
  double x, y, speedX, speedY;

  /// Its radius.
  double size;

  /// Seconds until it is gone, and those it had at first.
  double life;
  late final double _lifetime = life;

  /// Which picture it gets, and how it is turned, 0 to 1.
  final double shape;
  double turned = 0;

  /// Clumps cling to the glass for a moment every now and then.
  double _held = 0;

  double get opacity => (life / _lifetime * 2.2).clamp(0.0, 1.0);
}

/// All the snow in the air and on its way down.
class SnowCrumbs {
  SnowCrumbs(this._field, this._kind, this._random);

  final SnowField _field;
  final SnowKind _kind;
  final Random _random;

  final List<Crumb> all = [];

  static const _most = 420;

  double _between(double low, double high) =>
      low + (high - low) * _random.nextDouble();

  /// [loose] snow flies off a fingertip of [radius] that moves on by
  /// [alongX], [alongY] cells a second.
  void fly(
    double x,
    double y,
    double alongX,
    double alongY,
    double radius,
    double loose,
  ) {
    final much = min(1.6, loose / (radius * radius * 0.5));
    final speed = sqrt(alongX * alongX + alongY * alongY);
    final push = speed == 0 ? 0.0 : min(speed, 420) / speed;
    final forwardX = alongX * push, forwardY = alongY * push;

    void add(CrumbSort sort, double size, double throwing, double life) {
      if (all.length >= _most) return;
      final angle = _between(0, 2 * pi);
      final off = _between(0.5, 1.15) * radius;
      all.add(
        Crumb(
          sort,
          x: x + cos(angle) * off,
          y: y + sin(angle) * off,
          speedX: forwardX * throwing * _between(0.2, 1) + _between(-26, 26),
          speedY: forwardY * throwing * _between(0.2, 1) + _between(-40, 12),
          size: size,
          life: life,
          shape: _random.nextDouble(),
        ),
      );
    }

    for (var i = _count(much * 9 * _kind.dust); i > 0; i--) {
      add(CrumbSort.dust, _between(0.4, 1.3), 0.35, _between(0.5, 1.7));
    }
    for (var i = _count(much * 2.6 * _kind.crumbs); i > 0; i--) {
      final size = pow(_random.nextDouble(), 2.2) * radius * 0.16 + 1.1;
      add(CrumbSort.crumb, size, 0.5, _between(1.4, 3));
    }
    if (_random.nextDouble() < much * 0.02 * _kind.clumps) {
      drop(x, y + radius * 1.2, radius);
    }
  }

  int _count(double expected) =>
      expected.floor() + (_random.nextDouble() < expected % 1 ? 1 : 0);

  /// A clump lets go of the pile at a place, if there is enough to it.
  void drop(double x, double y, double radius) {
    if (_kind.clumps == 0 || all.length >= _most) return;
    if (_field.at(x, y) < _field.depth * 1.02) return;
    final size = radius * _between(0.26, 0.55);
    _field.heap(x, y, size * 1.2, -_field.depth * 0.75);
    all.add(
      Crumb(
        CrumbSort.clump,
        x: x,
        y: y,
        speedX: 0,
        speedY: 4,
        size: size,
        life: 9,
        shape: _random.nextDouble(),
      ),
    );
  }

  void move(double seconds) {
    for (final crumb in all) {
      crumb.life -= seconds;
      switch (crumb.sort) {
        case CrumbSort.dust:
          _drift(crumb, seconds, fall: 60, drag: 3.2);
        case CrumbSort.crumb:
          _drift(crumb, seconds, fall: 520, drag: 1.1);
          crumb.turned += crumb.speedX * seconds * 0.02;
          _land(crumb, seconds);
        case CrumbSort.clump:
          _slide(crumb, seconds);
      }
    }
    all.removeWhere(
      (crumb) => crumb.life <= 0 || crumb.y > _field.height + crumb.size * 2,
    );
  }

  void _drift(
    Crumb crumb,
    double seconds, {
    required double fall,
    required double drag,
  }) {
    final slower = exp(-drag * seconds);
    final sway = sin(crumb.life * 5 + crumb.shape * 40) * 30;
    crumb.speedX = crumb.speedX * slower + sway * seconds;
    crumb.speedY = crumb.speedY * slower + fall * seconds;
    crumb.x += crumb.speedX * seconds;
    crumb.y += crumb.speedY * seconds;
  }

  /// Now and then a crumb is caught by the snow it falls past.
  void _land(Crumb crumb, double seconds) {
    if (_random.nextDouble() > seconds * 0.8) return;
    if (_field.at(crumb.x, crumb.y) < _field.depth * 0.5) return;
    _field.heap(crumb.x, crumb.y, crumb.size * 1.3, 0.07);
    crumb.life = 0;
  }

  /// A clump slides in fits and starts. It ploughs through the snow under it
  /// and grows, and leaves a little of itself on bare glass.
  void _slide(Crumb crumb, double seconds) {
    if (crumb._held > 0) {
      crumb._held -= seconds;
      return;
    }
    final under = _field.at(crumb.x, crumb.y + crumb.size * 0.6);
    final isBare = under < 0.06;
    final fastest = isBare ? 170.0 : 62.0;
    crumb.speedY += ((isBare ? 260 : 110) + crumb.size * 6) * seconds;
    crumb.speedY = min(crumb.speedY, fastest + crumb.size * 3);
    crumb.speedX += _between(-1, 1) * 420 * seconds;
    crumb.speedX *= exp(-3 * seconds);
    final before = crumb.y;
    crumb.y += crumb.speedY * seconds;
    crumb.x += crumb.speedX * seconds;
    crumb.turned = sin(crumb.y * 0.05 + crumb.shape * 9) * 0.35;
    if (isBare) {
      // A thin smear, and it wears off.
      if (_random.nextDouble() < 0.35) {
        _field.heap(
          crumb.x + _between(-0.5, 0.5) * crumb.size,
          before,
          crumb.size * 0.4,
          0.012,
        );
      }
      crumb.size -= seconds * 0.5;
    } else {
      if (under > _field.depth * 0.8) {
        _field.heap(crumb.x, crumb.y, crumb.size * 0.95, -0.012);
        crumb.size = min(crumb.size + seconds * 1.4, 17);
      }
      if (_random.nextDouble() < seconds * 0.9) {
        crumb._held = _between(0.1, 0.7);
        crumb.speedY *= 0.2;
      }
    }
    if (crumb.size < 2) crumb.life = 0;
  }
}
