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

  Offset get head => trail.last;

  bool get isRunning => distanceLeft > 0;
}
