import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:steamy_draw/editor/engine/drop_painter.dart';
import 'package:steamy_draw/editor/engine/glass_cache.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_mark.dart';
import 'package:steamy_draw/editor/engine/glass_noise.dart';
import 'package:steamy_draw/editor/engine/visible_blur.dart';

/// Paints the steamy glass in photo pixels, for both the screen and the export.
class GlassRenderer {
  const GlassRenderer();

  /// Widest rim of water beside a line, as a share of its thickness.
  static const _rimShare = 0.1;

  /// [scale] is how many real pixels one photo pixel takes.
  ///
  /// The screen passes a [cache] to stay fast. The export does without, and
  /// gets every detail at full resolution.
  void paint(
    Canvas canvas,
    GlassController glass, {
    required double scale,
    GlassCache? cache,
  }) {
    cache?.update(this);
    final bounds = Offset.zero & glass.photoSize;
    canvas.save();
    canvas.clipRect(bounds);
    canvas.drawImage(
      glass.photo,
      Offset.zero,
      Paint()..filterQuality = FilterQuality.medium,
    );
    if (glass.backdrop != null) {
      canvas.saveLayer(bounds, Paint());
      _paintSteam(canvas, bounds, glass, cache);
      _wipe(canvas, bounds, glass, scale, cache);
      canvas.restore();
    }
    _paintSaved(canvas, bounds, cache?.beads);
    paintBeads(canvas, glass, scale: scale, only: _notIn(cache));
    canvas.restore();
  }

  void _paintSteam(
    Canvas canvas,
    Rect bounds,
    GlassController glass,
    GlassCache? cache,
  ) {
    if (cache?.steam case final steam?) {
      _paintSaved(canvas, bounds, steam);
    } else {
      glass.backdrop?.paint(canvas, glass.fog);
    }
  }

  /// Takes the steam away under the marks.
  ///
  /// The water that was there gathers at the border. It is painted as the same
  /// wiped areas moved a little, before those areas themselves go, so only a
  /// thin rim around all marks together is left and none where they cross.
  void _wipe(
    Canvas canvas,
    Rect bounds,
    GlassController glass,
    double scale,
    GlassCache? cache,
  ) {
    final masks = cache?.masks;
    final isLive = _notIn(cache);
    final live = glass.marks.any((m) => isLive(m) || m.drops.any(isLive));
    if (masks == null && !live) return;
    for (final mask in WipeMask.values) {
      final paint = Paint()
        ..colorFilter = mask.extract
        ..blendMode = mask.blendMode;
      if (live) {
        canvas.saveLayer(bounds, paint);
        canvas.drawRect(bounds, Paint());
        _paintSaved(canvas, bounds, masks);
        paintMasks(canvas, glass, [mask], scale: scale, only: isLive);
        canvas.restore();
      } else {
        _paintSaved(canvas, bounds, masks, paint);
      }
    }
  }

  bool Function(Object piece) _notIn(GlassCache? cache) =>
      (piece) => cache == null || !cache.holds(piece);

  void _paintSaved(
    Canvas canvas,
    Rect bounds,
    ui.Image? image, [
    Paint? paint,
  ]) {
    if (image == null) return;
    canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      bounds,
      (paint ?? Paint())..filterQuality = FilterQuality.medium,
    );
  }

  /// Adds those marks and drops that pass [only] to the [masks].
  ///
  /// The canvas has to be opaque black where nothing was added yet.
  void paintMasks(
    Canvas canvas,
    GlassController glass,
    List<WipeMask> masks, {
    required double scale,
    required bool Function(Object piece) only,
  }) {
    final unit = glass.photoSize.shortestSide;
    void add(
      Rect area,
      double thickness,
      void Function(Canvas canvas, Paint paint) draw,
    ) {
      final rim = min(thickness * _rimShare, unit * 0.0035);
      for (final mask in masks) {
        canvas.save();
        canvas.translate(mask.shift.dx * rim, mask.shift.dy * rim);
        _paintWetEdged(
          canvas,
          area,
          min(thickness * 0.15, unit * 0.011),
          scale,
          unit * 0.2,
          mask,
          draw,
        );
        canvas.restore();
      }
    }

    for (final mark in glass.marks) {
      if (only(mark)) {
        add(
          mark.bounds,
          mark.thickness,
          (canvas, paint) => paintCleared(canvas, mark, paint),
        );
      }
      for (final drop in mark.drops.where(only)) {
        add(
          drop.bounds,
          drop.radius,
          (canvas, paint) => canvas.drawPath(trailShape(drop), paint),
        );
      }
    }
  }

  /// Adds what [draw] draws to [mask], with a soft, slightly eaten away edge.
  ///
  /// The shape is blurred, thinned by clouds and then sharpened again: inside
  /// it stays solid, while the border moves with the clouds. A hairline that
  /// needs more blur than its [softness] is spared the clouds, or little of it
  /// would be left.
  void _paintWetEdged(
    Canvas canvas,
    Rect area,
    double softness,
    double scale,
    double cloudSize,
    WipeMask mask,
    void Function(Canvas canvas, Paint paint) draw,
  ) {
    final sigma = visibleSigma(softness, scale: scale);
    final reach = area.inflate(sigma * 3);
    canvas.saveLayer(
      reach,
      Paint()
        ..blendMode = BlendMode.plus
        ..colorFilter = mask.sharpen,
    );
    draw(
      canvas,
      Paint()..maskFilter = MaskFilter.blur(BlurStyle.normal, sigma),
    );
    canvas.drawRect(
      reach,
      Paint()
        ..shader = cloudShader(cloudSize)
        ..colorFilter = ColorFilter.matrix([
          ...[0, 0, 0, 0, 0],
          ...[0, 0, 0, 0, 0],
          ...[0, 0, 0, 0, 0],
          ...[0.42 * softness / sigma, 0, 0, 0, 0],
        ])
        ..blendMode = BlendMode.dstOut,
    );
    canvas.restore();
  }

  /// Draws the shape of [mark] with [paint]. Each kind of mark has its case.
  void paintCleared(Canvas canvas, GlassMark mark, Paint paint) {
    switch (mark) {
      case StrokeMark():
        canvas.drawPath(
          mark.toPath(),
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = mark.width
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      case TextMark():
        canvas.drawPath(mark.toPath(), paint);
    }
  }

  /// Paints the beads of those drops that pass [only].
  void paintBeads(
    Canvas canvas,
    GlassController glass, {
    required double scale,
    required bool Function(Object piece) only,
  }) {
    for (final mark in glass.marks) {
      for (final drop in mark.drops.where(only)) {
        paintBead(canvas, drop, glass.photo, scale: scale);
      }
    }
  }
}

/// The shapes that wiping the glass takes, in painting order.
///
/// Each has a colour channel of its own, so one opaque picture holds them all.
enum WipeMask {
  /// The dark side of the water rim, up and to the left of each mark.
  shade(Offset(-0.4, -1), BlendMode.srcOver),

  /// The bright side of the water rim, down and to the right of each mark.
  light(Offset(0.4, 1), BlendMode.srcOver),

  /// The marks themselves.
  cleared(Offset.zero, BlendMode.dstOut);

  const WipeMask(this.shift, this.blendMode);

  /// Where the mask lies relative to the mark, in rim widths.
  final Offset shift;

  /// How it is applied to the steam.
  final BlendMode blendMode;

  /// Turns the soft opacity of one mark into a crisp shape in this channel.
  ColorFilter get sharpen => switch (this) {
    shade => const ColorFilter.matrix([
      ...[0, 0, 0, 0, 255],
      ...[0, 0, 0, 0, 0],
      ...[0, 0, 0, 0, 0],
      ...[0, 0, 0, 3.2, -0.8 * 255],
    ]),
    light => const ColorFilter.matrix([
      ...[0, 0, 0, 0, 0],
      ...[0, 0, 0, 0, 255],
      ...[0, 0, 0, 0, 0],
      ...[0, 0, 0, 3.2, -0.8 * 255],
    ]),
    cleared => const ColorFilter.matrix([
      ...[0, 0, 0, 0, 0],
      ...[0, 0, 0, 0, 0],
      ...[0, 0, 0, 0, 255],
      ...[0, 0, 0, 3.2, -0.8 * 255],
    ]),
  };

  /// Turns this channel of the picture into the colour to paint with.
  ColorFilter get extract => switch (this) {
    shade => const ColorFilter.matrix([
      ...[0, 0, 0, 0, 0x20],
      ...[0, 0, 0, 0, 0x30],
      ...[0, 0, 0, 0, 0x38],
      ...[0.35, 0, 0, 0, 0],
    ]),
    light => const ColorFilter.matrix([
      ...[0, 0, 0, 0, 255],
      ...[0, 0, 0, 0, 255],
      ...[0, 0, 0, 0, 255],
      ...[0, 0.47, 0, 0, 0],
    ]),
    cleared => const ColorFilter.matrix([
      ...[0, 0, 0, 0, 0],
      ...[0, 0, 0, 0, 0],
      ...[0, 0, 0, 0, 0],
      ...[0, 0, 1, 0, 0],
    ]),
  };
}
