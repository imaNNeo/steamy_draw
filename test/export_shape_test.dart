import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:steamy_draw/editor/engine/export_shape.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/finished_picture.dart';

import 'helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('original keeps every pixel', () {
    const photo = Size(4096, 3072);
    expect(ExportShape.original.frameFor(photo), photo);
  });

  test('frames grow around the photo, never into it', () {
    const photo = Size(1200, 1600);
    expect(ExportShape.square.frameFor(photo), const Size(1600, 1600));
    expect(ExportShape.story.frameFor(photo), const Size(1200, 2133));
    expect(
      ExportShape.story.frameFor(const Size(800, 3200)),
      const Size(1800, 3200),
    );
  });

  test('large frames are limited', () {
    expect(
      ExportShape.story.frameFor(const Size(4000, 3000)),
      const Size(2304, 4096),
    );
  });

  test('a photo that already has the shape gets no borders', () {
    for (final (shape, photo) in const [
      (ExportShape.square, Size(1080, 1080)),
      (ExportShape.story, Size(1080, 1920)),
      (ExportShape.story, Size(1081, 1920)),
    ]) {
      expect(shape.frameFor(photo), photo);
    }
  });

  test(
    'square shows the whole photo with blurred photo above and below',
    () async {
      final glass = GlassController(
        photo: await solidImage(200, 100, const Color(0xFFFF0000)),
      );
      final picture = FinishedPicture.of(glass);
      final image = await picture.render(ExportShape.square);
      expect((image.width, image.height), (200, 200));
      for (final x in [1, 100, 198]) {
        expect((await pixelAt(image, x, 52)).r, 1);
        expect((await pixelAt(image, x, 148)).r, 1);
        expect((await pixelAt(image, x, 2)).r, inInclusiveRange(0.7, 0.9));
      }
    },
  );
}
