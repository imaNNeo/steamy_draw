import 'dart:math';
import 'dart:ui';

/// Something that cleared steam off the glass. One mark is one undo step.
///
/// All geometry is in photo pixels, so the same mark can be drawn on screen at
/// any zoom and exported at full resolution.
sealed class GlassMark {
  /// Drops that ran down from this mark. They disappear with it on undo.
  final List<Drop> drops = [];

  /// Places drops may start from.
  List<Offset> get dripSources;

  /// How far below a [dripSources] point the cleared area ends.
  double get dripOffset;

  /// Everything the mark itself covers, without its drops.
  Rect get bounds;

  /// Width of the finest line in the mark. Its edges are softened to suit.
  double get thickness;
}

/// A finger dragged over the glass.
class StrokeMark extends GlassMark {
  StrokeMark({required this.width, required Offset start}) : points = [start];

  final double width;
  final List<Offset> points;

  @override
  List<Offset> get dripSources => points;

  @override
  double get dripOffset => width * 0.4;

  @override
  Rect get bounds => _boundsOf(points).inflate(width / 2);

  @override
  double get thickness => width;

  Path toPath() {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    if (points.length == 1) {
      // A tap still clears a fingertip-sized spot.
      return path..lineTo(points.first.dx + 0.01, points.first.dy);
    }
    for (var i = 1; i < points.length - 1; i++) {
      final mid = (points[i] + points[i + 1]) / 2;
      path.quadraticBezierTo(points[i].dx, points[i].dy, mid.dx, mid.dy);
    }
    return path..lineTo(points.last.dx, points.last.dy);
  }
}

Rect _boundsOf(List<Offset> points) {
  var Offset(dx: left, dy: top) = points.first;
  var (right, bottom) = (left, top);
  for (final Offset(:dx, :dy) in points) {
    left = min(left, dx);
    top = min(top, dy);
    right = max(right, dx);
    bottom = max(bottom, dy);
  }
  return Rect.fromLTRB(left, top, right, bottom);
}

/// A bead of water and the clear trail it left behind.
class Drop {
  Drop({
    required Offset start,
    required this.radius,
    required this.distanceLeft,
  }) : trail = [start];

  final double radius;
  final List<Offset> trail;

  /// How much further the drop runs, in photo pixels.
  double distanceLeft;

  /// Seconds the drop still clings to the glass before it moves again.
  double pause = 0;

  /// Current speed in photo pixels per second.
  double speed = 0;

  /// How far the path is leaning sideways, -1 to 1.
  double drift = 0;

  Offset get head => trail.last;

  /// Unit vector the drop last moved in.
  Offset get heading {
    for (final point in trail.reversed) {
      final way = head - point;
      if (way.distance > radius) return way / way.distance;
    }
    return const Offset(0, 1);
  }

  Rect get bounds => _boundsOf(trail).inflate(radius * 1.5);

  bool get isRunning => distanceLeft > 0;
}
