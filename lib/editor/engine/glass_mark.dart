import 'dart:math';
import 'dart:ui';

import 'package:flutter/rendering.dart' show Matrix4;
import 'package:steamy_draw/editor/engine/drop.dart';
import 'package:steamy_draw/editor/engine/finger_text.dart';
import 'package:steamy_draw/editor/engine/smooth_line.dart';

/// Something that cleared steam off the glass. One mark is one undo step.
///
/// All geometry is in photo pixels, so the same mark can be drawn on screen at
/// any zoom and exported at full resolution.
sealed class GlassMark {
  /// Drops that ran down from this mark. They disappear with it on undo.
  final List<Drop> drops = [];

  /// Places drops may start from when the water runs towards [down].
  List<Offset> dripSources(Offset down);

  /// How far below a [dripSources] point the cleared area ends.
  double get dripOffset;

  /// Everything the mark itself covers, without its drops.
  Rect get bounds;

  /// Width of the line it is written with. Its edges are softened to suit.
  double get thickness;

  /// The mark with its drops on a photo where its places are [place], and
  /// [scale] times as large.
  GlassMark moved(Offset Function(Offset) place, double scale) {
    final mark = _movedAlone(place, scale);
    mark.drops.addAll([
      for (final drop in drops) Drop.moved(drop, place, scale),
    ]);
    return mark;
  }

  GlassMark _movedAlone(Offset Function(Offset) place, double scale);
}

/// A finger dragged over the glass.
class StrokeMark extends GlassMark {
  StrokeMark({required this.width, required Offset start}) : points = [start];

  StrokeMark._through(this.points, {required this.width});

  final double width;

  /// Where the finger was. The last of them may still move.
  final List<Offset> points;

  /// A smooth line through [points].
  late final SmoothLine line = SmoothLine(points);

  /// Moves the finger on to [point], where the line now ends.
  void extendTo(Offset point) {
    final count = points.length;
    // A slow finger trembles, so it has to get somewhere to leave a bend.
    final bend = width * 0.06;
    if (count > 2 && (points[count - 1] - points[count - 2]).distance < bend) {
      points.last = point;
    } else if (point != points.last) {
      points.add(point);
    }
  }

  @override
  StrokeMark _movedAlone(Offset Function(Offset) place, double scale) =>
      StrokeMark._through([
        for (final point in points) place(point),
      ], width: width * scale);

  @override
  List<Offset> dripSources(Offset down) => points;

  @override
  double get dripOffset => width * 0.4;

  @override
  Rect get bounds => _boundsOf(points).inflate(width / 2);

  @override
  double get thickness => width;
}

/// Typed words, written on the glass as if with a finger.
class TextMark extends GlassMark {
  TextMark({
    required this.shape,
    required this.center,
    required this.width,
    this.angle = 0,
  });

  final TextShape shape;
  final Offset center;

  /// Width of the finger that wrote it. The letters grow along with it.
  final double width;

  /// Turn around [center], clockwise in radians.
  final double angle;

  late final Path _path = shape.path.transform(
    (Matrix4.translationValues(center.dx, center.dy, 0)
          ..rotateZ(angle)
          ..scaleByDouble(width, width, 1, 1))
        .storage,
  );

  Path toPath() => _path;

  @override
  late final Rect bounds = _path.getBounds();

  @override
  double get thickness => width;

  @override
  double get dripOffset => width * 0.4;

  @override
  List<Offset> dripSources(Offset down) {
    final turn = Offset.fromDirection(-angle);
    // [down] as the letters see it.
    final local = Offset(
      down.dx * turn.dx - down.dy * turn.dy,
      down.dx * turn.dy + down.dy * turn.dx,
    );
    return [
      for (final low in shape.lowPoints(local))
        toPhoto(low) - down * (width * 0.5),
    ];
  }

  /// Where a point of [shape] is on the photo.
  Offset toPhoto(Offset point) {
    final turn = Offset.fromDirection(angle, width);
    return center +
        Offset(
          point.dx * turn.dx - point.dy * turn.dy,
          point.dx * turn.dy + point.dy * turn.dx,
        );
  }

  TextMark copyWith({
    TextShape? shape,
    Offset? center,
    double? width,
    double? angle,
  }) => TextMark(
    shape: shape ?? this.shape,
    center: center ?? this.center,
    width: width ?? this.width,
    angle: angle ?? this.angle,
  );

  @override
  TextMark _movedAlone(Offset Function(Offset) place, double scale) =>
      copyWith(center: place(center), width: width * scale);

  /// This text moved so that its middle is in [view], at least [margin] from the
  /// edge unless the text is smaller than that.
  TextMark keptIn(Rect view, {required double margin}) {
    double inside(double at, double from, double to, double length) {
      final edge = min(min(margin, length / 2), (to - from) / 2);
      return at.clamp(from + edge, to - edge);
    }

    final kept = Offset(
      inside(center.dx, view.left, view.right, bounds.width),
      inside(center.dy, view.top, view.bottom, bounds.height),
    );
    return kept == center ? this : copyWith(center: kept);
  }

  /// This text moved, and if need be made smaller, to be entirely on [photo].
  TextMark keptOn(Size photo) {
    final room = min(photo.width / bounds.width, photo.height / bounds.height);
    if (room < 1) return copyWith(width: width * room * 0.999).keptOn(photo);
    final move = Offset(
      _backInside(bounds.left, bounds.right, photo.width),
      _backInside(bounds.top, bounds.bottom, photo.height),
    );
    return move == Offset.zero ? this : copyWith(center: center + move);
  }

  static double _backInside(double from, double to, double length) =>
      from < 0 ? -from : min(0, length - to);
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
