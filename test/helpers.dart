import 'dart:io';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steamy_draw/editor/engine/steam_look.dart';
import 'package:steamy_draw/resources.dart';

Future<Image> solidImage(int width, int height, Color color) => drawnImage(
  width,
  height,
  (canvas) => canvas.drawPaint(Paint()..color = color),
);

Future<Image> drawnImage(
  int width,
  int height,
  void Function(Canvas canvas) draw,
) {
  final recorder = PictureRecorder();
  draw(Canvas(recorder));
  return recorder.endRecording().toImage(width, height);
}

Future<Image> imageFrom(String path) async {
  final codec = await instantiateImageCodec(File(path).readAsBytesSync());
  return (await codec.getNextFrame()).image;
}

Future<SteamLook> whiteLook() async => SteamLook(
  slug: 'white',
  texture: await solidImage(20, 10, const Color(0xFFFFFFFF)),
);

/// Grey glass with a grid of dark-edged light beads, like the real textures.
Future<SteamLook> beadedLook({SteamStyle style = const SteamStyle()}) async =>
    SteamLook(
      slug: 'beaded',
      style: style,
      texture: await drawnImage(240, 160, (canvas) {
        canvas.drawPaint(Paint()..color = const Color(0xFF50808C));
        for (var x = 5.0; x < 240; x += 12) {
          for (var y = 5.0; y < 160; y += 12) {
            canvas.drawCircle(
              Offset(x, y),
              4,
              Paint()..color = const Color(0xFF203040),
            );
            canvas.drawCircle(
              Offset(x, y + 1),
              2.5,
              Paint()..color = const Color(0xFFE0F0FF),
            );
          }
        }
      }),
    );

/// Every pixel as red, green, blue and opacity bytes.
Future<List<int>> bytesOf(Image image) async =>
    (await image.toByteData())!.buffer.asUint8List();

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

const handwritingFile = 'assets/fonts/mikhak.ttf';

/// Tests draw every letter as a box until the real fonts are loaded.
Future<void> loadHandwriting() => loadFont('Mikhak', handwritingFile);

Future<void> loadFont(String family, String path) {
  final bytes = File(path).readAsBytesSync();
  return (FontLoader(
    family,
  )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
}

/// Closes the settings of the editor, which are open at first.
Future<void> closeSettings(WidgetTester tester) =>
    _toggleSettings(tester, AppTexts.hideSettings);

/// Opens them again and lets the card grow.
Future<void> openSettings(WidgetTester tester) =>
    _toggleSettings(tester, AppTexts.settings);

Future<void> _toggleSettings(WidgetTester tester, String button) async {
  await tester.tap(find.byTooltip(button));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Lets pages ask which way is down, without ever telling them.
void muteSensors(WidgetTester tester) {
  const sensors = 'dev.fluttercommunity.plus/sensors';
  for (final channel in ['method', 'accelerometer']) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      MethodChannel('$sensors/$channel'),
      (_) async => null,
    );
  }
}
