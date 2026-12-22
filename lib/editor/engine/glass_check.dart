import 'dart:ui';

import 'package:steamy_draw/editor/engine/export_shape.dart';
import 'package:steamy_draw/editor/engine/finished_picture.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/steam_look.dart';

/// Whether this phone paints a tiny glass as it should: steam below and, where
/// a finger went, the black photo above.
Future<bool> canPaintGlass() async {
  const side = 48;
  final recorder = PictureRecorder();
  Canvas(recorder).drawPaint(Paint());
  final glass = GlassController(
    photo: await recorder.endRecording().toImage(side, side),
  );
  glass
    ..look = const SteamLook(slug: 'check')
    ..fog = 1
    ..viewScale = 2
    ..startStroke(const Offset(4, 12))
    ..extendStroke(const Offset(44, 12));
  final finished = FinishedPicture.of(glass);
  final image = await finished.render(ExportShape.original);
  final pixels = (await image.toByteData())!;
  int brightnessAt(int y) => pixels.getUint8((y * side + side ~/ 2) * 4 + 1);
  final works = brightnessAt(12) < 40 && brightnessAt(38) > 100;
  image.dispose();
  finished.dispose();
  glass.dispose();
  return works;
}
