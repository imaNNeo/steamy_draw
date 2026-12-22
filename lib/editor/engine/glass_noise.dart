import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

const _size = 256.0;

final ui.Image _clouds = _drawClouds();

/// Small seamless soft grey clouds, one repeat covering [period] canvas units.
///
/// They make fog drift in patches and keep wet edges from looking cut out.
ui.Shader cloudShader(double period) {
  // Turned, so that the grid the clouds were made on doesn't show.
  final x = period / _size * cos(0.6);
  final y = period / _size * sin(0.6);
  return ui.ImageShader(
    _clouds,
    TileMode.repeated,
    TileMode.repeated,
    scaling(x, x)
      ..[1] = y
      ..[4] = -y,
    filterQuality: FilterQuality.low,
  );
}

/// The matrix that makes a shader [x] times wider and [y] times taller.
Float64List scaling(double x, double y) => Float64List(16)
  ..[0] = x
  ..[5] = y
  ..[10] = 1
  ..[15] = 1;

ui.Image _drawClouds() {
  final random = Random(7);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawColor(const Color(0xFF808080), BlendMode.src);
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
  final picture = recorder.endRecording();
  final image = picture.toImageSync(_size.toInt(), _size.toInt());
  picture.dispose();
  return image;
}
