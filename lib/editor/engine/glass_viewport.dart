import 'dart:math';
import 'dart:ui';

/// Maps between photo pixels and the widget the photo is shown in.
class GlassViewport {
  const GlassViewport({required this.scale, required this.offset});

  /// The whole photo, centred, as large as fits in [view].
  factory GlassViewport.fit({required Size photo, required Size view}) {
    final scale = min(view.width / photo.width, view.height / photo.height);
    return GlassViewport(
      scale: scale,
      offset: Offset(
        (view.width - photo.width * scale) / 2,
        (view.height - photo.height * scale) / 2,
      ),
    );
  }

  final double scale;
  final Offset offset;

  Offset toPhoto(Offset viewPoint) => (viewPoint - offset) / scale;

  Offset toView(Offset photoPoint) => photoPoint * scale + offset;
}
