import 'dart:ui';

import 'package:steamy_draw/editor/engine/steam_look.dart';

Future<Image> solidImage(int width, int height, Color color) {
  final recorder = PictureRecorder();
  Canvas(recorder).drawColor(color, BlendMode.src);
  return recorder.endRecording().toImage(width, height);
}

Future<SteamLook> whiteLook() async => SteamLook(
  slug: 'white',
  texture: await solidImage(20, 10, const Color(0xFFFFFFFF)),
);

Future<Color> pixelAt(Image image, int x, int y) async {
  final data = (await image.toByteData())!;
  final i = (y * image.width + x) * 4;
  return Color.fromARGB(
    data.getUint8(i + 3),
    data.getUint8(i),
    data.getUint8(i + 1),
    data.getUint8(i + 2),
  );
}
