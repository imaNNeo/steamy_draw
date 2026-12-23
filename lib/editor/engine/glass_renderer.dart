import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:steamy_draw/editor/engine/bead_painter.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_layers.dart';
import 'package:steamy_draw/editor/engine/glass_noise.dart';
import 'package:steamy_draw/editor/engine/picture_image.dart';
import 'package:steamy_draw/snow/snow_painter.dart';

/// Paints [part] of the steamy glass in photo pixels, for both the screen and
/// the saved picture: the photo, the steam or snow that is left over it, and the beads.
///
/// [scale] is how many real pixels one photo pixel takes.
void paintGlass(
  Canvas canvas,
  GlassController glass,
  GlassLayers layers, {
  required Rect part,
  required double scale,
  bool forSaving = false,
}) {
  canvas.save();
  canvas.clipRect(part);
  if (glass.snow case final snow?) {
    paintSnow(
      canvas,
      snow,
      photo: glass.photo,
      beadView: () => layers.beadView,
      part: part,
      scale: scale,
      forSaving: forSaving,
    );
    return canvas.restore();
  }
  canvas.drawImage(
    glass.photo,
    Offset.zero,
    Paint()..filterQuality = FilterQuality.medium,
  );
  if (glass.backdrop case final backdrop?) {
    final steam = layers.steamOn(
      backdrop,
      part,
      scale: scale,
      forSaving: forSaving,
    );
    if (glass.marks.isEmpty) {
      _paintImage(canvas, steam, part);
    } else {
      final mask = layers.maskOn(part, scale: scale, forSaving: forSaving);
      if (layers.shaders case final shaders?) {
        _paintSteam(canvas, shaders.glass, part, glass, steam, mask);
      } else {
        _paintPlainSteam(canvas, part, steam, mask);
      }
    }
  }
  paintBeads(
    canvas,
    [
      for (final mark in glass.marks)
        ...mark.drops.where((drop) => drop.isVisible),
    ],
    photo: glass.photoSize,
    view: layers.beadView,
    scale: scale,
  );
  canvas.restore();
}

void _paintSteam(
  Canvas canvas,
  ui.FragmentShader shader,
  Rect part,
  GlassController glass,
  ui.Image steam,
  ui.Image mask,
) {
  final unit = glass.photoSize.shortestSide;
  // At least a pixel of the mask, and more where it is much enlarged and rises
  // too slowly to tell which way.
  final aside = max(part.width / mask.width, unit * 0.0015);
  for (final (i, value) in [
    ...[part.left, part.top, part.width, part.height],
    ...[aside / part.width, aside / part.height],
    unit * 0.2,
  ].indexed) {
    shader.setFloat(i, value);
  }
  for (final (i, image) in [steam, mask, clouds].indexed) {
    shader.setImageSampler(i, image, filterQuality: FilterQuality.low);
  }
  canvas.drawRect(part, Paint()..shader = shader);
}

void _paintImage(Canvas canvas, ui.Image image, Rect place) =>
    canvas.drawImageRect(
      image,
      wholeOf(image),
      place,
      Paint()..filterQuality = FilterQuality.low,
    );

/// The same without shaders, water rims and ragged edges.
void _paintPlainSteam(Canvas canvas, Rect part, ui.Image steam, ui.Image mask) {
  canvas.saveLayer(part, Paint());
  _paintImage(canvas, steam, part);
  // The mask gets a layer of its own. On an image, Impeller ignores the colour
  // filter once there is a blend mode as well.
  canvas.saveLayer(
    part,
    Paint()
      ..blendMode = BlendMode.dstOut
      // The mask is white on black, and soft.
      ..colorFilter = const ColorFilter.matrix([
        ...[0, 0, 0, 0, 0],
        ...[0, 0, 0, 0, 0],
        ...[0, 0, 0, 0, 0],
        ...[2.6, 0, 0, 0, -0.8 * 255],
      ]),
  );
  _paintImage(canvas, mask, part);
  canvas.restore();
  canvas.restore();
}
