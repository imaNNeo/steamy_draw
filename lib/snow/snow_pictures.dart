import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:steamy_draw/snow/snow_noise.dart';

Future<ui.Image> imageFromPixels(Uint8List pixels, int width, int height) {
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    pixels,
    width,
    height,
    ui.PixelFormat.rgba8888,
    done.complete,
  );
  return done.future;
}

/// What `shaders/snow.frag` makes the grains of the snow from.
Future<ui.Image> makeGrains() {
  const size = 256;
  final soft = softNoise(size, const [(41, 1), (97, 0.8), (199, 0.6)], 3);
  final pixels = Uint8List(size * size * 4);
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      final i = y * size + x;
      final across = soft[y * size + (x + 1) % size] - soft[i];
      final down = soft[(y + 1) % size * size + x] - soft[i];
      pixels[i * 4] = (soft[i] * 255).round();
      pixels[i * 4 + 1] = (128 + across * 500).round().clamp(0, 255);
      pixels[i * 4 + 2] = (128 + down * 500).round().clamp(0, 255);
      // Used as opacity too, so it may not be below the other three.
      pixels[i * 4 + 3] = 255;
    }
  }
  return imageFromPixels(pixels, size, size);
}

/// Side of the picture of one crumb, and how many there are in a row.
const crumbSide = 64, crumbShapes = 6;

/// Small lumps of snow, lit like the rest, and in a second row their shadows.
Future<ui.Image> makeCrumbs() {
  const width = crumbSide * crumbShapes, height = crumbSide * 2;
  final rough = softNoise(256, const [(19, 1), (43, 0.6), (90, 0.35)], 31);
  final pixels = Uint8List(width * height * 4);

  double tall(int shape, double x, double y) {
    final u = (x * 30 + shape * 71 + 40).round() & 255;
    final v = (y * 30 + shape * 37 + 40).round() & 255;
    // Unlike a ball, a lump has corners.
    final angle = atan2(y, x);
    final corner =
        0.09 * sin(angle * 3 + shape * 1.9) + 0.06 * sin(angle * 5 + shape);
    final far = sqrt(x * x + y * y) / (0.74 + corner);
    return (1 - far * far) + (rough[v * 256 + u] - 0.5) * 0.55;
  }

  const lightX = -0.50, lightY = -0.62, lightZ = 0.605;
  for (var shape = 0; shape < crumbShapes; shape++) {
    for (var row = 0; row < crumbSide; row++) {
      for (var column = 0; column < crumbSide; column++) {
        final x = (column + 0.5) / crumbSide * 2 - 1;
        final y = (row + 0.5) / crumbSide * 2 - 1;
        const step = 0.05;
        final here = tall(shape, x, y);
        final height = sqrt(max(0, here));
        double at(double dx, double dy) =>
            sqrt(max(0, tall(shape, x + dx, y + dy)));
        final slopeX = (at(step, 0) - at(-step, 0)) / (2 * step);
        final slopeY = (at(0, step) - at(0, -step)) / (2 * step);
        final long = sqrt(slopeX * slopeX + slopeY * slopeY + 1.4);
        final toLight =
            (-slopeX * lightX - slopeY * lightY + 1.18 * lightZ) / long;
        final sun = ((toLight + 0.25) / 1.25).clamp(0.0, 1.0);
        final solid = (here * 7).clamp(0.0, 1.0);
        final i = (row * width + shape * crumbSide + column) * 4;
        // Darker where it curves away to the glass.
        final sky = 0.42 + 0.25 * height;
        for (final (channel, key, blue) in const [
          (0, 0.90, 0.58),
          (1, 0.91, 0.67),
          (2, 0.96, 0.86),
        ]) {
          final light = min(1.0, key * sun * 0.86 + blue * sky);
          pixels[i + channel] = (light * solid * 255).round();
        }
        pixels[i + 3] = (solid * 255).round();
        final far = sqrt(x * x + y * y);
        final dark = pow((1 - far).clamp(0.0, 1.0), 1.3) * 0.85;
        pixels[i + crumbSide * width * 4 + 3] = (dark * 255).round();
      }
    }
  }
  return imageFromPixels(pixels, width, height);
}
