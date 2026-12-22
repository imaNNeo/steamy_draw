import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/picture_image.dart';
import 'package:steamy_draw/resources.dart';

/// Fills the screen round a [photo] of another shape with its own colours, dark
/// and out of focus.
class PhotoAmbience extends StatelessWidget {
  const PhotoAmbience({super.key, required this.photo});

  final ui.Image photo;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(painter: _AmbiencePainter(photo), size: Size.infinite),
  );
}

class _AmbiencePainter extends CustomPainter {
  _AmbiencePainter(this.photo);

  final ui.Image photo;

  /// So few pixels that nothing of the photo is left but its colours.
  static const _pixels = 12;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final whole = wholeOf(photo);
    final shown = Alignment.center.inscribe(
      applyBoxFit(BoxFit.cover, whole.size, size).source,
      whole,
    );
    final box = Offset.zero & size;
    // Halving again and again takes every pixel into account.
    var small = photo;
    var from = shown;
    for (var side = 192; side >= _pixels; side ~/= 2) {
      final next = drawImageSync(
        side,
        side,
        (canvas) => canvas.drawImageRect(
          small,
          from,
          Rect.fromLTWH(0, 0, side.toDouble(), side.toDouble()),
          Paint()..filterQuality = FilterQuality.medium,
        ),
      );
      if (small != photo) small.dispose();
      small = next;
      from = wholeOf(small);
    }
    canvas.drawImageRect(
      small,
      from,
      box,
      Paint()..filterQuality = FilterQuality.high,
    );
    small.dispose();
    canvas.drawRect(box, Paint()..color = AppColors.ink.withAlpha(0xA6));
  }

  @override
  bool shouldRepaint(_AmbiencePainter old) => old.photo != photo;
}
