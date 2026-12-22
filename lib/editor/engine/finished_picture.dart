import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:image/image.dart' as img;
import 'package:steamy_draw/editor/engine/export_shape.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_renderer.dart';
import 'package:steamy_draw/editor/engine/glass_viewport.dart';

/// The glass frozen at one moment, ready to be saved in any [ExportShape].
class FinishedPicture {
  FinishedPicture.of(
    GlassController glass, {
    GlassRenderer renderer = const GlassRenderer(),
  }) : size = glass.photoSize,
       _photo = glass.photo.clone(),
       _glass = {
         for (final shape in ExportShape.values)
           shape: _record(
             (canvas) => renderer.paint(
               canvas,
               glass,
               scale: _placeIn(shape, glass.photoSize).scale,
             ),
           ),
       };

  static GlassViewport _placeIn(ExportShape shape, Size photo) =>
      GlassViewport.fit(photo: photo, view: shape.frameFor(photo));

  final Size size;
  final ui.Image _photo;
  final Map<ExportShape, ui.Picture> _glass;

  /// The picture in [shape] as JPEG bytes.
  Future<Uint8List> toJpeg(ExportShape shape) async {
    final image = await render(shape);
    final ByteData pixels;
    final int width = image.width, height = image.height;
    try {
      pixels = (await image.toByteData())!;
    } finally {
      image.dispose();
    }
    return compute(_encodeJpeg, (
      pixels: pixels.buffer.asUint8List(),
      width: width,
      height: height,
    ));
  }

  /// The picture in [shape], uncompressed. The caller owns the image.
  Future<ui.Image> render(ExportShape shape) async {
    final frame = shape.frameFor(size);
    final backdrop = frame == size ? null : await _blurredPhoto(frame);
    final picture = _record((canvas) {
      if (backdrop != null) {
        paintImage(
          canvas: canvas,
          rect: Offset.zero & frame,
          image: backdrop,
          fit: BoxFit.fill,
          filterQuality: FilterQuality.medium,
        );
      }
      _placeIn(shape, size).applyTo(canvas);
      canvas.drawPicture(_glass[shape]!);
    });
    try {
      return await picture.toImage(frame.width.round(), frame.height.round());
    } finally {
      picture.dispose();
      backdrop?.dispose();
    }
  }

  /// The photo blown up to cover [frame], blurred and a little darker. Kept
  /// small, since blur has no detail to lose.
  Future<ui.Image> _blurredPhoto(Size frame) async {
    final small = frame * (320 / frame.longestSide);
    final picture = _record((canvas) {
      canvas.saveLayer(
        null,
        Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
      );
      paintImage(
        canvas: canvas,
        // Past the edges, so the blur has something to mix in there.
        rect: (Offset.zero & small).inflate(36),
        image: _photo,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
      );
      canvas.restore();
      canvas.drawColor(const Color(0x33000000), BlendMode.srcOver);
    });
    try {
      return await picture.toImage(small.width.ceil(), small.height.ceil());
    } finally {
      picture.dispose();
    }
  }

  void dispose() {
    _photo.dispose();
    for (final picture in _glass.values) {
      picture.dispose();
    }
  }
}

ui.Picture _record(void Function(Canvas canvas) paint) {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder));
  return recorder.endRecording();
}

Uint8List _encodeJpeg(({Uint8List pixels, int width, int height}) picture) {
  return img.encodeJpg(
    img.Image.fromBytes(
      width: picture.width,
      height: picture.height,
      bytes: picture.pixels.buffer,
      bytesOffset: picture.pixels.offsetInBytes,
      numChannels: 4,
    ),
    quality: 92,
  );
}
