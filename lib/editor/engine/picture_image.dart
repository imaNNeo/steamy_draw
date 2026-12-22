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

/// All of [image], as the source of a `drawImageRect`.
Rect wholeOf(Image image) =>
    Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
