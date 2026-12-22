import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:steamy_draw/editor/engine/drop_painter.dart';
import 'package:steamy_draw/editor/engine/glass_cache.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_mark.dart';
import 'package:steamy_draw/editor/engine/glass_noise.dart';

/// Paints the steamy glass in photo pixels, for both the screen and the export.
class GlassRenderer {
  const GlassRenderer();

  static const _rimShade = Color(0x59203038);
  static const _rimLight = Color(0x78FFFFFF);

  /// The screen passes a [cache] to stay fast. The export does without, and
  /// gets every detail at full resolution.
  void paint(Canvas canvas, GlassController glass, {GlassCache? cache}) {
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
      _wipe(canvas, bounds, glass, cache);
      canvas.restore();
    }
    _paintSaved(canvas, bounds, cache?.beads);
    paintBeads(canvas, glass, only: _notIn(cache));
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
  /// wiped area moved a little, before that area itself goes, so only a thin
  /// rim around all marks together is left and none where they cross.
  void _wipe(
    Canvas canvas,
    Rect bounds,
    GlassController glass,
    GlassCache? cache,
  ) {
    final rim = glass.photoSize.shortestSide * 0.0035;
    final isLive = _notIn(cache);
    final live = glass.marks.any((m) => isLive(m) || m.drops.any(isLive));
    void wiped(Offset shift, Paint paint) {
      canvas.save();
      canvas.translate(shift.dx, shift.dy);
      if (live) {
        canvas.saveLayer(null, paint);
        _paintSaved(canvas, bounds, cache?.cleared);
        paintAllCleared(canvas, glass, only: isLive);
        canvas.restore();
      } else {
        _paintSaved(canvas, bounds, cache?.cleared, paint);
      }
      canvas.restore();
    }

    wiped(
      Offset(-rim * 0.4, -rim),
      Paint()
        ..colorFilter = const ColorFilter.mode(_rimShade, BlendMode.srcIn)
        ..blendMode = BlendMode.srcATop,
    );
    wiped(
      Offset(rim * 0.4, rim),
      Paint()
        ..colorFilter = const ColorFilter.mode(_rimLight, BlendMode.srcIn)
        ..blendMode = BlendMode.srcATop,
    );
    wiped(Offset.zero, Paint()..blendMode = BlendMode.dstOut);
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

  /// Paints the areas cleared by those marks and drops that pass [only].
  void paintAllCleared(
    Canvas canvas,
    GlassController glass, {
    required bool Function(Object piece) only,
  }) {
    final unit = glass.photoSize.shortestSide;
    void wet(
      Rect area,
      double thickness,
      void Function(Canvas canvas, Paint paint) draw,
    ) => _paintWetEdged(
      canvas,
      area,
      min(thickness * 0.15, unit * 0.011),
      unit * 0.2,
      draw,
    );

    for (final mark in glass.marks) {
      if (only(mark)) {
        wet(
          mark.bounds,
          mark.thickness,
          (canvas, paint) => paintCleared(canvas, mark, paint),
        );
      }
      for (final drop in mark.drops.where(only)) {
        wet(
          drop.bounds,
          drop.radius,
          (canvas, paint) => canvas.drawPath(trailShape(drop), paint),
        );
      }
    }
  }

  /// Paints what [draw] draws with a soft, slightly eaten away edge.
  ///
  /// The shape is blurred, thinned by clouds and then sharpened again: inside
  /// it stays solid, while the border moves with the clouds.
  void _paintWetEdged(
    Canvas canvas,
    Rect area,
    double softness,
    double cloudSize,
    void Function(Canvas canvas, Paint paint) draw,
  ) {
    final reach = area.inflate(softness * 3);
    canvas.saveLayer(
      reach,
      Paint()
        ..colorFilter = const ColorFilter.matrix([
          ...[0, 0, 0, 0, 255],
          ...[0, 0, 0, 0, 255],
          ...[0, 0, 0, 0, 255],
          ...[0, 0, 0, 3.2, -0.8 * 255],
        ]),
    );
    draw(
      canvas,
      Paint()..maskFilter = MaskFilter.blur(BlurStyle.normal, softness),
    );
    canvas.drawRect(
      reach,
      Paint()
        ..shader = cloudShader(cloudSize)
        ..colorFilter = const ColorFilter.matrix([
          ...[0, 0, 0, 0, 0],
          ...[0, 0, 0, 0, 0],
          ...[0, 0, 0, 0, 0],
          ...[0.42, 0, 0, 0, 0],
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
    required bool Function(Object piece) only,
  }) {
    for (final mark in glass.marks) {
      for (final drop in mark.drops.where(only)) {
        paintBead(canvas, drop, glass.photo);
      }
    }
  }
}
