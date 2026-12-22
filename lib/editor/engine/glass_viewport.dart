import 'dart:math';
import 'dart:ui';

/// Maps between photo pixels and the widget the photo is shown in.
class GlassViewport {
  const GlassViewport({required this.scale, required this.offset});

  /// The whole photo, centred, as large as fits in [view].
  factory GlassViewport.fit({required Size photo, required Size view}) =>
      GlassViewport.zoomed(
        photo: photo,
        view: view,
        zoom: 1,
        photoPoint: photo.center(Offset.zero),
        viewPoint: view.center(Offset.zero),
      );

  /// The photo at [zoom] times its fitted size, with [photoPoint] shown at
  /// [viewPoint], or as near to it as possible without leaving a gap beside
  /// the photo.
  factory GlassViewport.zoomed({
    required Size photo,
    required Size view,
    required double zoom,
    required Offset photoPoint,
    required Offset viewPoint,
  }) {
    final scale = _fitScale(photo, view) * zoom;
    final wanted = viewPoint - photoPoint * scale;
    double place(double offset, double photoLength, double viewLength) {
      final spare = viewLength - photoLength * scale;
      return spare >= 0 ? spare / 2 : offset.clamp(spare, 0);
    }

    return GlassViewport(
      scale: scale,
      offset: Offset(
        place(wanted.dx, photo.width, view.width),
        place(wanted.dy, photo.height, view.height),
      ),
    );
  }

  /// How far in one can zoom: 6 times, or more if a very long photo needs it
  /// to fill the view.
  static double maxZoom({required Size photo, required Size view}) =>
      max(6, fillingZoom(photo: photo, view: view));

  /// The zoom at which nothing of the view is left empty.
  static double fillingZoom({required Size photo, required Size view}) =>
      max(view.width / photo.width, view.height / photo.height) /
      _fitScale(photo, view);

  static double _fitScale(Size photo, Size view) =>
      min(view.width / photo.width, view.height / photo.height);

  /// Screen pixels per photo pixel.
  final double scale;
  final Offset offset;

  Offset toPhoto(Offset viewPoint) => (viewPoint - offset) / scale;

  Offset toView(Offset photoPoint) => photoPoint * scale + offset;

  /// The part of a [photo] of this size that shows in a [view] of this size.
  Rect visiblePart({required Size photo, required Size view}) =>
      Rect.fromPoints(
        toPhoto(Offset.zero),
        toPhoto(view.bottomRight(Offset.zero)),
      ).intersect(Offset.zero & photo);

  /// Lets [canvas] be painted on in photo pixels.
  void applyTo(Canvas canvas) {
    canvas.translate(offset.dx, offset.dy);
    canvas.scale(scale);
  }
}
