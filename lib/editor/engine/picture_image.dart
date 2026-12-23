import 'dart:ui';

/// Draws a picture on the GPU, ready for use in the same frame.
///
/// Call it only while painting: then there surely is a screen to draw with.
Image drawImageSync(int width, int height, void Function(Canvas canvas) paint) {
  final recorder = PictureRecorder();
  paint(Canvas(recorder));
  final picture = recorder.endRecording();
  try {
    return picture.toImageSync(width, height);
  } finally {
    picture.dispose();
  }
}

/// Draws [image], which has nothing at its edges, out of focus.
///
/// Whatever is to be blurred should be a picture first. Many a phone stretches
/// the outermost pixels of a layer while it blurs that, so that a disc grows
/// corners. Those of [image] are empty.
void drawBlurred(Canvas canvas, Image image, double sigma) => canvas.drawImage(
  image,
  Offset.zero,
  Paint()..imageFilter = ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
);

/// All of [image], as the source of a `drawImageRect`.
Rect wholeOf(Image image) =>
    Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
