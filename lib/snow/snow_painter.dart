import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:steamy_draw/editor/engine/bead_painter.dart';
import 'package:steamy_draw/editor/engine/picture_image.dart';
import 'package:steamy_draw/snow/snow_crumbs.dart';
import 'package:steamy_draw/snow/snow_layer.dart';
import 'package:steamy_draw/snow/snow_look.dart';
import 'package:steamy_draw/snow/snow_pictures.dart';

/// The shader looks many times per pixel, so on screen it gets no more than
/// this many.
const _mostPixels = 1.7e6;

/// Paints [part] of the snowy [photo], in photo pixels. [scale] is how many
/// real pixels one photo pixel takes.
void paintSnow(
  Canvas canvas,
  SnowLayer snow, {
  required ui.Image photo,
  required ui.Image Function() beadView,
  required Rect part,
  required double scale,
  required bool forSaving,
}) {
  final tools = SnowTools.ready;
  final picture = snow.picture;
  if (tools == null || picture == null) {
    // For a frame or two in browsers. The bare photo would flash.
    final color = Color.lerp(
      const Color(0xFF8A9CC4),
      const Color(0xFFE9F0FA),
      snow.look.day,
    )!;
    return canvas.drawRect(part, Paint()..color = color);
  }
  final (:field, :most) = picture;
  final area = Rect.fromPoints(
    part.topLeft * snow.scale,
    part.bottomRight * snow.scale,
  );
  // Real pixels for each of the snow's own.
  final sharpness = scale / snow.scale;
  canvas.save();
  canvas.scale(1 / snow.scale);
  void paint(Canvas canvas) =>
      _paintField(canvas, snow, tools, photo, field, most, area);
  if (kIsWeb || forSaving) {
    // Browsers copy a picture of a frame back from the GPU, which takes far
    // too long. The page itself has fewer pixels there.
    paint(canvas);
  } else {
    _paintSmaller(canvas, area, sharpness, paint);
  }
  final drops = snow.drops.toList();
  if (drops.isNotEmpty) {
    paintBeads(
      canvas,
      drops,
      photo: snow.size,
      view: beadView(),
      scale: sharpness,
    );
  }
  _paintCrumbs(canvas, snow, tools);
  canvas.restore();
}

/// Lets [paint] fill [area] with no more pixels than the phone can keep up
/// with.
void _paintSmaller(
  Canvas canvas,
  Rect area,
  double sharpness,
  void Function(Canvas canvas) paint,
) {
  final most = _mostPixels * SnowLayer.quality;
  final scale = min(sharpness, sqrt(most / (area.width * area.height)));
  final width = max(1, (area.width * scale).round());
  final height = max(1, (area.height * scale).round());
  final whole = drawImageSync(width, height, (canvas) {
    canvas.scale(width / area.width, height / area.height);
    canvas.translate(-area.left, -area.top);
    paint(canvas);
  });
  canvas.drawImageRect(
    whole,
    wholeOf(whole),
    area,
    Paint()..filterQuality = FilterQuality.low,
  );
  whole.dispose();
}

void _paintField(
  Canvas canvas,
  SnowLayer snow,
  SnowTools tools,
  ui.Image photo,
  ui.Image field,
  double most,
  Rect area,
) {
  final kind = snow.kind;
  final shader = tools.shader;
  for (final (i, value) in [
    // All of the field, of which the last cells stick out.
    ...[field.width * snow.cell, field.height / 2 * snow.cell],
    ...[0.0, 0.0, snow.size.width, snow.size.height],
    snow.cell,
    snow.tallness,
    ...[snow.eye.dx, snow.eye.dy],
    ...[kind.grain, kind.glitter, kind.opacity, kind.wetness],
    snow.look.day,
    kind.ice,
    most,
  ].indexed) {
    shader.setFloat(i, value);
  }
  for (final (i, (picture, quality)) in [
    (field, FilterQuality.low),
    (photo, FilterQuality.medium),
    (snow.soft, FilterQuality.low),
    (tools.grains, FilterQuality.low),
    (tools.crystals, FilterQuality.low),
  ].indexed) {
    shader.setImageSampler(i, picture, filterQuality: quality);
  }
  canvas.drawRect(area, Paint()..shader = shader);
}

void _paintCrumbs(Canvas canvas, SnowLayer snow, SnowTools tools) {
  final crumbs = snow.crumbs;
  if (crumbs.isEmpty) return;
  final places = <RSTransform>[], shadows = <RSTransform>[];
  final pictures = <Rect>[], dark = <Rect>[];
  final colors = <Color>[], shades = <Color>[];
  const side = crumbSide + 0.0;
  // Crumbs are as bright as the snow they come from.
  final light = ui.lerpDouble(0.94, 1, snow.look.day)!;
  for (final crumb in crumbs) {
    final shape = (crumb.shape * crumbShapes).floor() % crumbShapes;
    final radius = crumb.size * snow.cell;
    final scale = radius * 2.3 / side;
    final at = Offset(crumb.x, crumb.y) * snow.cell;
    final opacity = crumb.opacity * (crumb.sort == CrumbSort.dust ? 0.8 : 1);
    final turned = crumb.sort == CrumbSort.dust ? 0.0 : crumb.turned;
    RSTransform placed(Offset at, double scale) => RSTransform.fromComponents(
      rotation: turned,
      scale: scale,
      anchorX: side / 2,
      anchorY: side / 2,
      translateX: at.dx,
      translateY: at.dy,
    );
    places.add(placed(at, scale));
    pictures.add(Rect.fromLTWH(shape * side, 0, side, side));
    colors.add(
      Color.from(alpha: opacity, red: light, green: light, blue: light),
    );
    if (crumb.sort == CrumbSort.dust) continue;
    final away = radius * 0.45 + 1.5;
    shadows.add(placed(at + Offset(away * 0.8, away), scale * 1.3));
    dark.add(Rect.fromLTWH(shape * side, side, side, side));
    shades.add(
      Color.fromRGBO(255, 255, 255, opacity * 0.75 * min(1, radius / 6)),
    );
  }
  final paint = Paint()..filterQuality = FilterQuality.medium;
  void draw(List<RSTransform> places, List<Rect> parts, List<Color> colors) =>
      canvas.drawAtlas(
        tools.crumbs,
        places,
        parts,
        colors,
        BlendMode.modulate,
        null,
        paint,
      );
  if (shadows.isNotEmpty) draw(shadows, dark, shades);
  draw(places, pictures, colors);
}
