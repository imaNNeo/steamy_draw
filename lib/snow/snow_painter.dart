import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:steamy_draw/editor/engine/bead_painter.dart';
import 'package:steamy_draw/editor/engine/drop.dart';
import 'package:steamy_draw/editor/engine/picture_image.dart';
import 'package:steamy_draw/snow/snow_controller.dart';
import 'package:steamy_draw/snow/snow_crumbs.dart';
import 'package:steamy_draw/snow/snow_pictures.dart';

/// What stays the same for all snow: the program and its small pictures.
class SnowTools {
  SnowTools._(this.shader, this.grains, this.crystals, this.crumbs);

  final ui.FragmentShader shader;
  final ui.Image grains, crystals, crumbs;

  static Future<SnowTools> load() async {
    final program = await ui.FragmentProgram.fromAsset('shaders/snow.frag');
    return SnowTools._(
      program.fragmentShader(),
      await makeGrains(),
      await makeCrystals(),
      await makeCrumbs(),
    );
  }

  void dispose() {
    shader.dispose();
    grains.dispose();
    crystals.dispose();
    crumbs.dispose();
  }
}

/// A photo that gets snowed on, with what the snow takes from it.
class SnowyPhoto {
  SnowyPhoto._(this.image, this.soft, this.day);

  final ui.Image image;

  /// The photo out of focus, for the light that comes through thin snow.
  final ui.Image soft;

  /// The photo as it is seen through a drop.
  late final ui.Image beadView = makeBeadView(image);

  /// How bright it is, 0 (night) to 1.
  final double day;

  /// Takes ownership of [image].
  static Future<SnowyPhoto> of(ui.Image image) async {
    // Shrinking to a few pixels and enlarging that smoothly is blur enough.
    const side = 24;
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImageRect(
      image,
      wholeOf(image),
      const Rect.fromLTWH(0, 0, side + 0.0, side + 0.0),
      Paint()..filterQuality = FilterQuality.medium,
    );
    final picture = recorder.endRecording();
    final soft = await picture.toImage(side, side);
    picture.dispose();
    final pixels = (await soft.toByteData())!.buffer.asUint8List();
    var light = 0.0;
    for (var i = 0; i < pixels.length; i += 4) {
      light +=
          0.2126 * pixels[i] + 0.7152 * pixels[i + 1] + 0.0722 * pixels[i + 2];
    }
    final mean = light / (side * side * 255);
    return SnowyPhoto._(image, soft, ((mean - 0.12) / 0.33).clamp(0.0, 1.0));
  }

  void dispose() {
    // Made only to be freed, if it was never painted. That is quick enough.
    beadView.dispose();
    image.dispose();
    soft.dispose();
  }
}

class SnowPainter extends CustomPainter {
  SnowPainter({
    required this.snow,
    required this.photo,
    required this.tools,
    required this.pixelRatio,
  }) : super(repaint: snow.frames);

  final SnowController snow;
  final SnowyPhoto photo;
  final SnowTools tools;
  final double pixelRatio;

  /// The shader looks many times per pixel, so it gets no more than this many.
  static const _mostPixels = 1.7e6;

  @override
  void paint(Canvas canvas, Size size) {
    final (:field, :most) = snow.picture ?? (field: null, most: 0.0);
    if (field == null || size.isEmpty) return;
    if (kIsWeb) {
      // Browsers copy a picture of a frame back from the GPU, which takes far
      // too long. The page itself has fewer pixels there.
      _paintSnow(canvas, size, field, most);
    } else {
      _paintSmaller(canvas, size, field, most);
    }
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    _paintDrops(canvas, size);
    _paintCrumbs(canvas, size);
    canvas.restore();
  }

  /// Paints no more pixels than the phone can keep up with.
  void _paintSmaller(Canvas canvas, Size size, ui.Image field, double most) {
    final area = size.width * size.height;
    final scale = min(pixelRatio, sqrt(_mostPixels * snow.quality / area));
    final whole = drawImageSync(
      (size.width * scale).ceil(),
      (size.height * scale).ceil(),
      (canvas) {
        canvas.scale(scale);
        _paintSnow(canvas, size, field, most);
      },
    );
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(1 / scale);
    canvas.drawImage(
      whole,
      Offset.zero,
      Paint()..filterQuality = FilterQuality.low,
    );
    canvas.restore();
    whole.dispose();
  }

  void _paintSnow(Canvas canvas, Size size, ui.Image field, double most) {
    final image = photo.image;
    final place = _placeOf(image, size);
    final kind = snow.kind;
    final shader = tools.shader;
    for (final (i, value) in [
      // All of the field, of which the last cells stick out.
      ...[field.width * snow.cell, field.height / 2 * snow.cell],
      ...[place.left, place.top, place.width, place.height],
      snow.cell,
      snow.tallness,
      ...[snow.eye.dx, snow.eye.dy],
      ...[kind.grain, kind.glitter, kind.opacity, kind.wetness],
      photo.day,
      kind.ice,
      most,
    ].indexed) {
      shader.setFloat(i, value);
    }
    for (final (i, (picture, quality)) in [
      (field, FilterQuality.low),
      (image, FilterQuality.medium),
      (photo.soft, FilterQuality.low),
      (tools.grains, FilterQuality.low),
      (tools.crystals, FilterQuality.low),
    ].indexed) {
      shader.setImageSampler(i, picture, filterQuality: quality);
    }
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  /// Where the photo is, so that it fills all of the screen.
  static Rect _placeOf(ui.Image image, Size size) {
    final cover = max(size.width / image.width, size.height / image.height);
    return Rect.fromCenter(
      center: size.center(Offset.zero),
      width: image.width * cover,
      height: image.height * cover,
    );
  }

  void _paintDrops(Canvas canvas, Size size) {
    final drops = snow.drops;
    if (drops.isEmpty) return;
    final place = _placeOf(photo.image, size);
    canvas.save();
    canvas.translate(place.left, place.top);
    paintBeads(
      canvas,
      [for (final drop in drops) _MovedBead(drop, -place.topLeft)],
      photo: place.size,
      view: photo.beadView,
      scale: pixelRatio,
    );
    canvas.restore();
  }

  void _paintCrumbs(Canvas canvas, Size size) {
    final crumbs = snow.crumbs;
    if (crumbs.isEmpty) return;
    final places = <RSTransform>[], shadows = <RSTransform>[];
    final pictures = <Rect>[], dark = <Rect>[];
    final colors = <Color>[], shades = <Color>[];
    const side = crumbSide + 0.0;
    // Crumbs are as bright as the snow they come from.
    final light = ui.lerpDouble(0.94, 1, photo.day)!;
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

  @override
  bool shouldRepaint(SnowPainter old) =>
      old.snow != snow || old.photo != photo || old.pixelRatio != pixelRatio;
}

/// A drop as seen from the corner of the photo.
class _MovedBead implements Bead {
  _MovedBead(this._drop, this._by);

  final Bead _drop;
  final Offset _by;

  @override
  Offset get head => _drop.head + _by;
  @override
  Offset get heading => _drop.heading;
  @override
  double get radius => _drop.radius;
  @override
  double get size => _drop.size;
}
