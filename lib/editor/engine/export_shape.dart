import 'dart:math';
import 'dart:ui';

/// Outline of the saved picture.
enum ExportShape {
  /// The photo's own shape.
  original(null),
  square(1),

  /// An Instagram story or phone wallpaper.
  story(9 / 16);

  const ExportShape(this.aspectRatio);

  /// Width divided by height, or null for the photo's own.
  final double? aspectRatio;

  /// Longest side of a picture with borders. Without a limit, a landscape
  /// photo in a story would need more pixels than phones can draw at once.
  static const double maxFramedSide = 4096;

  /// Size in whole pixels of the saved picture for a [photo] of this size.
  ///
  /// The whole photo always fits inside. Equal to [photo] when no borders are
  /// needed.
  Size frameFor(Size photo) {
    final ratio = aspectRatio;
    // Under one percent off, borders would be hairlines.
    if (ratio == null || (photo.aspectRatio / ratio - 1).abs() < 0.01) {
      return photo;
    }
    final full = photo.aspectRatio > ratio
        ? Size(photo.width, photo.width / ratio)
        : Size(photo.height * ratio, photo.height);
    final frame = full * min(1, maxFramedSide / full.longestSide);
    return Size(frame.width.roundToDouble(), frame.height.roundToDouble());
  }
}
