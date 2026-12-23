import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:steamy_draw/editor/engine/photo_loader.dart';

import 'helpers.dart';

void main() {
  const red = Color(0xFFFF0000), blue = Color(0xFF0000FF);

  test('a photo turns clockwise, pixel by pixel', () async {
    final photo = await drawnImage(30, 20, (canvas) {
      canvas.drawPaint(Paint()..color = red);
      canvas.drawRect(const Rect.fromLTWH(0, 0, 1, 20), Paint()..color = blue);
    });
    final turned = await turnPhoto(photo);
    expect((turned.width, turned.height), (20, 30));
    for (final x in [0, 19]) {
      expect(await pixelAt(turned, x, 0), blue);
      expect(await pixelAt(turned, x, 1), red);
      expect(await pixelAt(turned, x, 29), red);
    }
  });
}
