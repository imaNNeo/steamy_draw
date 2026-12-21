import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_mark.dart';

/// Paints the steamy glass in photo pixels, for both the screen and the export.
class GlassRenderer {
  const GlassRenderer();

  void paint(Canvas canvas, GlassController glass) {
    final bounds = Offset.zero & glass.photoSize;
    canvas.save();
    canvas.clipRect(bounds);
    canvas.drawImage(
      glass.photo,
      Offset.zero,
      Paint()..filterQuality = FilterQuality.medium,
    );

    canvas.saveLayer(bounds, Paint());
    _paintSteam(canvas, bounds, glass);
    for (final mark in glass.marks) {
      paintCleared(canvas, mark, Paint()..blendMode = BlendMode.dstOut);
    }
    canvas.restore();

    for (final mark in glass.marks) {
      for (final drop in mark.drops) {
        _paintBead(canvas, drop);
      }
    }
    canvas.restore();
  }

  void _paintSteam(Canvas canvas, Rect bounds, GlassController glass) {
    final texture = glass.look?.texture;
    if (texture == null) return;
    paintImage(
      canvas: canvas,
      rect: bounds,
      image: texture,
      fit: BoxFit.cover,
      opacity: ui.lerpDouble(0.35, 0.95, glass.fog)!,
      filterQuality: FilterQuality.medium,
    );
  }

  /// Draws the area [mark] and its drops cleared, using [paint].
  void paintCleared(Canvas canvas, GlassMark mark, Paint paint) {
    paint
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    switch (mark) {
      case StrokeMark():
        canvas.drawPath(
          mark.toPath(),
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = mark.width,
        );
    }
    for (final drop in mark.drops) {
      canvas.drawPoints(
        ui.PointMode.polygon,
        drop.trail,
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = drop.radius * 1.3,
      );
    }
  }

  void _paintBead(Canvas canvas, Drop drop) {
    final rect = Rect.fromCenter(
      center: drop.head,
      width: drop.radius * 2,
      height: drop.radius * 2.6,
    );
    canvas.drawOval(
      rect,
      Paint()
        ..shader = ui.Gradient.radial(
          rect.center + Offset(-drop.radius * 0.3, -drop.radius * 0.5),
          drop.radius * 1.8,
          const [Color(0xCCFFFFFF), Color(0x33FFFFFF), Color(0x66000000)],
          const [0, 0.4, 1],
        ),
    );
  }
}
