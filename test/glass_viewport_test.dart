import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:steamy_draw/editor/engine/glass_viewport.dart';

void main() {
  const photo = Size(1000, 2000);
  const view = Size(400, 400);

  GlassViewport zoomed(double zoom, Offset photoPoint, Offset viewPoint) =>
      GlassViewport.zoomed(
        photo: photo,
        view: view,
        zoom: zoom,
        photoPoint: photoPoint,
        viewPoint: viewPoint,
      );

  test('fit shows the whole photo and maps back and forth', () {
    final viewport = GlassViewport.fit(photo: photo, view: view);
    expect(viewport.toView(Offset.zero), const Offset(100, 0));
    expect(viewport.toView(const Offset(1000, 2000)), const Offset(300, 400));
    expect(viewport.toPhoto(const Offset(200, 200)), const Offset(500, 1000));
  });

  test('the pinched point stays under the fingers', () {
    final viewport = zoomed(4, const Offset(400, 900), const Offset(150, 220));
    expect(viewport.scale, 0.8);
    expect(
      viewport.toPhoto(const Offset(150, 220)),
      offsetMoreOrLessEquals(const Offset(400, 900)),
    );
  });

  test('no gap opens beside a photo larger than the view', () {
    final topLeft = zoomed(4, Offset.zero, const Offset(300, 300));
    expect(topLeft.toView(Offset.zero), Offset.zero);
    final bottomRight = zoomed(4, const Offset(1000, 2000), Offset.zero);
    expect(
      bottomRight.toView(const Offset(1000, 2000)),
      offsetMoreOrLessEquals(const Offset(400, 400)),
    );
  });

  test('the narrow side stays centred until it fills the view', () {
    final viewport = zoomed(1.5, Offset.zero, const Offset(400, 0));
    expect(
      viewport.toView(Offset.zero),
      offsetMoreOrLessEquals(const Offset(50, 0)),
    );
  });

  test('very long photos can be zoomed until they fill the view', () {
    expect(GlassViewport.maxZoom(photo: photo, view: view), 6);
    expect(GlassViewport.maxZoom(photo: const Size(4000, 400), view: view), 10);
  });
}
