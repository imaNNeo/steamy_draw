import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:steamy_draw/editor/engine/picture_image.dart';

/// Small seamless soft grey clouds. They make fog drift in patches and keep wet
/// edges from looking cut out. `shaders/clouds.glsl` reads them.
///
/// Made when first painted with, and then kept.
final ui.Image clouds = drawImageSync(
  _size.toInt() + 2,
  _size.toInt() + 2,
  _paintClouds,
);

const _size = 256.0;

void _paintClouds(Canvas canvas) {
  final random = Random(7);
  canvas.drawColor(const Color(0xFF808080), BlendMode.src);
  // One pixel of the neighbouring repeats shows on every side.
  canvas.translate(1, 1);
  // Big clouds first, then finer ones over them. Blurring flattens the greys,
  // so each layer is stretched back to full contrast.
  for (final (cells, opacity) in [(5, 1.0), (13, 0.5), (32, 0.3)]) {
    final cell = _size / cells;
    final greys = [for (var i = 0; i < cells * cells; i++) random.nextInt(256)];
    canvas.saveLayer(
      null,
      Paint()
        ..color = Color.fromRGBO(0, 0, 0, opacity)
        ..colorFilter = const ColorFilter.matrix([
          ...[2.8, 0, 0, 0, -229.5],
          ...[0, 2.8, 0, 0, -229.5],
          ...[0, 0, 2.8, 0, -229.5],
          ...[0, 0, 0, 1, 0],
        ])
        ..imageFilter = ui.ImageFilter.blur(
          sigmaX: cell * 0.62,
          sigmaY: cell * 0.62,
        ),
    );
    // Two more cells all round, wrapped, so that the blur has no seam.
    for (var y = -2; y < cells + 2; y++) {
      for (var x = -2; x < cells + 2; x++) {
        final grey = greys[(y % cells) * cells + x % cells];
        canvas.drawRect(
          Rect.fromLTWH(x * cell, y * cell, cell + 0.5, cell + 0.5),
          Paint()..color = Color.fromARGB(255, grey, grey, grey),
        );
      }
    }
    canvas.restore();
  }
}
