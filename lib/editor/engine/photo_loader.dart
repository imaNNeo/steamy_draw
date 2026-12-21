import 'dart:typed_data';
import 'dart:ui' as ui;

/// Decodes a picked photo, already turned the right way up.
Future<ui.Image> decodePhoto(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}
