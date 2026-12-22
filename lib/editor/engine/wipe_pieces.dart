import 'dart:math';
import 'dart:ui';

import 'package:steamy_draw/editor/engine/drop.dart';
import 'package:steamy_draw/editor/engine/glass_mark.dart';
import 'package:steamy_draw/editor/engine/picture_image.dart';
import 'package:steamy_draw/editor/engine/ribbon.dart';

/// Something to paint on the mask of what was wiped: white where the glass is
/// clear, going smoothly to nothing across the border. It never changes.
sealed class WipePiece {
  void paint(Canvas canvas);

  void dispose() {}
}

/// How much the border of a line of [thickness] is blurred.
///
/// Thick lines are kept from becoming blurry by [unit], the shortest side of
/// the photo.
double _softness(double thickness, double unit) =>
    min(thickness * 0.15, unit * 0.011);

/// All pieces of one mark and its drops, kept so that they are made only once.
class MarkPieces {
  MarkPieces(this.mark, {required this.photo});

  final GlassMark mark;
  final Rect photo;

  late final _StrokeLine _stroke = _StrokeLine(mark as StrokeMark, photo);
  late final _TextPiece _text = _TextPiece(mark as TextMark);
  _StrokePiece? _finished;
  final Map<Drop, _TrailPiece> _restingDrops = Map.identity();

  /// Adds the pieces that won't change any more to [settled], and those of now
  /// to [moving]. The latter are to be disposed of after use.
  ///
  /// Nothing gets thinner than [finest], the size of a pixel of the mask.
  void addTo(
    List<WipePiece> settled,
    List<WipePiece> moving, {
    required bool isFinished,
    required double finest,
  }) {
    final unit = photo.shortestSide;
    switch (mark) {
      case StrokeMark(:final width):
        final shape = _StrokeShape(width, unit, finest);
        if (!isFinished) {
          moving.add(_stroke.draw(shape));
        } else {
          if (_finished?.shape != shape) {
            _finished?.dispose();
            _finished = _stroke.draw(shape);
          }
          settled.add(_finished!);
        }
      case TextMark():
        (isFinished ? settled : moving).add(_text);
    }
    for (final drop in mark.drops) {
      if (drop.isRunning) {
        if (drop.isVisible) moving.add(_TrailPiece(drop, unit, finest));
      } else {
        final known = _restingDrops[drop];
        if (known != null && known.suits(finest)) {
          settled.add(known);
        } else {
          known?.dispose();
          settled.add(_restingDrops[drop] = _TrailPiece(drop, unit, finest));
        }
      }
    }
  }

  void dispose() {
    _finished?.dispose();
    for (final drop in _restingDrops.values) {
      drop.dispose();
    }
  }
}

/// The width and softness of a stroke in photo pixels, and how many pixels of
/// its picture one of them takes.
class _StrokeShape {
  factory _StrokeShape(double width, double unit, double finest) {
    final blur = _softness(width, unit);
    return _StrokeShape._(
      max(width, finest * 1.5),
      max(blur, finest * 0.5),
      1.5 / max(blur, finest),
    );
  }

  const _StrokeShape._(this.width, this.blur, this.scale);

  final double width;
  final double blur;
  final double scale;

  @override
  bool operator ==(Object other) =>
      other is _StrokeShape &&
      other.width == width &&
      other.blur == blur &&
      other.scale == scale;

  @override
  int get hashCode => Object.hash(width, blur, scale);
}

/// A small picture of a stroke. Since its border is blurred over several of its
/// pixels, it is still smooth when much enlarged.
class _StrokePiece extends WipePiece {
  _StrokePiece(this.shape, this._image, this._place);

  final _StrokeShape shape;

  /// Null for a stroke beside the photo.
  final Image? _image;
  final Rect _place;

  @override
  void paint(Canvas canvas) {
    final image = _image;
    if (image == null) return;
    canvas.drawImageRect(
      image,
      wholeOf(image),
      _place,
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  @override
  void dispose() => _image?.dispose();
}

/// Draws a stroke, also while the finger still moves on.
class _StrokeLine {
  _StrokeLine(this._mark, this._photo);

  /// More points than this go into the next of [_paths].
  static const _pathLength = 64;

  /// The most pixels that a picture gets.
  static const _mostPixels = 1.5e6;

  final StrokeMark _mark;
  final Rect _photo;

  /// The line up to where it is final, in parts, so that a long one need not be
  /// put together again for every frame.
  final List<Path> _paths = [];
  int _drawn = 0;

  _StrokePiece draw(_StrokeShape shape) {
    final settled = _mark.line.settled;
    while (settled.length - _drawn > _pathLength) {
      _paths.add(_through(settled.sublist(_drawn, _drawn + _pathLength + 1)));
      _drawn += _pathLength;
    }
    final end = [...settled.skip(_drawn), ..._mark.line.end];

    final margin = (shape.width - _mark.width) / 2 + shape.blur * 3;
    final area = _mark.bounds.inflate(margin).intersect(_photo.inflate(margin));
    if (area.isEmpty) return _StrokePiece(shape, null, Rect.zero);
    var scale = shape.scale;
    while (area.width * area.height * scale * scale > _mostPixels) {
      scale /= 2;
    }
    // Always the same grid, or the border would tremble as the stroke grows.
    final left = (area.left * scale).floor(), top = (area.top * scale).floor();
    final width = (area.right * scale).ceil() - left;
    final height = (area.bottom * scale).ceil() - top;
    final sharp = drawImageSync(width, height, (canvas) {
      canvas.translate(-left.toDouble(), -top.toDouble());
      canvas.scale(scale);
      final brush = Paint()
        ..color = const Color(0xFFFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = shape.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      for (final path in _paths) {
        canvas.drawPath(path, brush);
      }
      if (end.length > 1) {
        canvas.drawPath(_through(end), brush);
      } else if (_paths.isEmpty) {
        // A tap still clears a fingertip-sized spot.
        canvas.drawCircle(
          end.single,
          shape.width / 2,
          Paint()..color = brush.color,
        );
      }
    });
    final image = drawImageSync(
      width,
      height,
      (canvas) => drawBlurred(canvas, sharp, shape.blur * scale),
    );
    sharp.dispose();
    return _StrokePiece(
      shape,
      image,
      Rect.fromLTWH(left / scale, top / scale, width / scale, height / scale),
    );
  }

  /// Straight pieces only, and never of no length: curves that happen to be
  /// straight have made Impeller draw nothing at all.
  static Path _through(List<Offset> line) {
    final path = Path()..moveTo(line.first.dx, line.first.dy);
    for (final point in line.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    return path;
  }
}

class _TextPiece extends WipePiece {
  _TextPiece(this._mark);

  final TextMark _mark;

  @override
  void paint(Canvas canvas) {
    canvas.save();
    canvas.translate(_mark.center.dx, _mark.center.dy);
    canvas.rotate(_mark.angle);
    canvas.scale(_mark.width);
    _mark.shape.stamp.paint(canvas);
    canvas.restore();
  }
}

/// The clear path behind a drop: fullest at the bead, thinner and uneven above.
class _TrailPiece extends WipePiece {
  factory _TrailPiece(Drop drop, double unit, double finest) {
    // Even where a trail is thinnest, it covers this much to both sides.
    final thinnest = finest * 0.75;
    final isFine = drop.radius * _finestTrail < thinnest;
    return _TrailPiece._(
      _trailOf(drop, unit, isFine ? thinnest : 0),
      drop.radius,
      isFine ? finest : null,
    );
  }

  _TrailPiece._(this._vertices, this._radius, this._finest);

  /// Half the width of a trail where it is thinnest, for a drop of radius 1.
  static const _finestTrail = 0.2;

  final Vertices _vertices;
  final double _radius;

  /// The size of a mask pixel that it was made for, if that made a difference.
  final double? _finest;

  bool suits(double finest) =>
      (_radius * _finestTrail < finest * 0.75 ? finest : null) == _finest;

  @override
  void paint(Canvas canvas) =>
      canvas.drawVertices(_vertices, BlendMode.dst, Paint());

  @override
  void dispose() => _vertices.dispose();

  static Vertices _trailOf(Drop drop, double unit, double thinnest) {
    final r = drop.radius;
    // Every other point, but always the same ones, or the trail would tremble.
    final spine = <Offset>[], sizes = <double>[];
    for (var i = 0; i < drop.trail.length; i += 2) {
      spine.add(drop.trail[i]);
      sizes.add(drop.sizeAt(i));
    }
    final last = (drop.head - spine.last).distance / r;
    if (last > 0.01) {
      spine.add(drop.head);
      sizes.add(drop.size);
    }

    final phase = (drop.trail.first.dx + drop.trail.first.dy * 1.7) / r;
    return ribbonAlong(spine, (i) {
      final fromHead = i == spine.length - 1
          ? 0.0
          : (spine.length - 2 - i) * 0.8 + min(last, 0.8);
      final base = 0.46 + 0.42 * exp(-fromHead / 9);
      // The waves start flat at the head, where they would seem to wriggle.
      final calm = 1 - exp(-fromHead / 2);
      double side(double shift) {
        final wave =
            0.1 * sin(i * 0.71 + phase + shift) +
            0.07 * sin(i * 0.29 + phase * 2 + shift * 3);
        // Where the drop dried up, a fine line is left.
        return max(
          max(sizes[i] * (base + wave * calm), r * _finestTrail),
          thinnest,
        );
      }

      return (left: side(0), right: side(2));
    }, soft: max(_softness(r, unit) * 1.4, thinnest));
  }
}
