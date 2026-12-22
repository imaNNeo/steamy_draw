import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:image/image.dart' as img;
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_layers.dart';
import 'package:steamy_draw/editor/engine/glass_renderer.dart';

/// The glass frozen at one moment, ready to be saved.
class FinishedPicture {
  FinishedPicture.of(GlassController glass)
    : size = glass.photoSize,
      _glass = _record((canvas) {
        final layers = GlassLayers(glass);
        paintGlass(
          canvas,
          glass,
          layers,
          part: Offset.zero & glass.photoSize,
          scale: 1,
          forSaving: true,
        );
        // The recording keeps what it needs.
        layers.dispose();
      });

  final Size size;
  final ui.Picture _glass;

  /// The picture as JPEG bytes.
  Future<Uint8List> toJpeg() async {
    final image = await render();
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

  /// The picture, uncompressed. The caller owns the image.
  Future<ui.Image> render() =>
      _glass.toImage(size.width.round(), size.height.round());

  void dispose() => _glass.dispose();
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
