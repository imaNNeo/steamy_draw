import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_renderer.dart';

/// Turns the glass into a picture file.
class GlassExporter {
  const GlassExporter({this.renderer = const GlassRenderer()});

  final GlassRenderer renderer;

  /// The finished picture as PNG bytes.
  Future<Uint8List> export(GlassController glass) async {
    final recorder = ui.PictureRecorder();
    renderer.paint(ui.Canvas(recorder), glass);
    final picture = recorder.endRecording();
    final image = await picture.toImage(glass.photo.width, glass.photo.height);
    picture.dispose();
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      return bytes!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }
}
