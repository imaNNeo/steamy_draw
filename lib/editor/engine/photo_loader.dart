import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Longest side of a photo in the editor, in pixels.
///
/// Many Android GPUs cannot hold a texture larger than this. It keeps a usual
/// 12 MP phone photo (4000x3000, about 48 MB in memory) untouched.
const int maxPhotoSide = 4096;

/// Decodes a picked photo, already turned the right way up and at most
/// [maxPhotoSide] long.
Future<ui.Image> decodePhoto(Uint8List bytes) async {
  // Sizing in the codec lets JPEGs skip detail instead of decoding it all.
  final codec = await ui.instantiateImageCodecWithSize(
    await ui.ImmutableBuffer.fromUint8List(bytes),
    getTargetSize: (width, height) {
      final longSide = max(width, height);
      // On the web, Flutter 3.50 cuts off turned photos unless it resizes them.
      final limit = kIsWeb && _isTurned(bytes)
          ? min(maxPhotoSide, longSide - 1)
          : maxPhotoSide;
      if (longSide <= limit) return const ui.TargetImageSize();
      return width >= height
          ? ui.TargetImageSize(width: limit)
          : ui.TargetImageSize(height: limit);
    },
  );
  final ui.Image image;
  try {
    image = (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
  return _isJpeg(bytes) ? image : _onWhite(image);
}

/// [photo] turned a quarter clockwise. The caller owns both.
Future<ui.Image> turnPhoto(ui.Image photo) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
    ..translate(photo.height.toDouble(), 0)
    ..rotate(pi / 2)
    ..drawImage(photo, ui.Offset.zero, ui.Paint());
  final picture = recorder.endRecording();
  try {
    return await picture.toImage(photo.height, photo.width);
  } finally {
    picture.dispose();
  }
}

bool _isJpeg(Uint8List bytes) =>
    bytes.length > 1 && bytes[0] == 0xFF && bytes[1] == 0xD8;

/// Whether the camera left it to EXIF to say which side is up.
bool _isTurned(Uint8List bytes) =>
    _isJpeg(bytes) &&
    (img.decodeJpgExif(bytes)?.imageIfd.orientation ?? 1) != 1;

/// Pictures with see-through parts would turn black when saved as a JPEG.
Future<ui.Image> _onWhite(ui.Image image) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
    ..drawColor(const ui.Color(0xFFFFFFFF), ui.BlendMode.src)
    ..drawImage(image, ui.Offset.zero, ui.Paint());
  final picture = recorder.endRecording();
  try {
    return await picture.toImage(image.width, image.height);
  } finally {
    picture.dispose();
    image.dispose();
  }
}
