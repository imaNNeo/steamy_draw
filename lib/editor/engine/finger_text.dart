import 'dart:math';
import 'dart:ui' show PictureRecorder;
import 'dart:ui' as ui show Image;

import 'package:flutter/widgets.dart';
import 'package:steamy_draw/editor/engine/outline_tracer.dart';
import 'package:steamy_draw/editor/engine/picture_image.dart';
import 'package:steamy_draw/editor/engine/writable_text.dart';

/// Handwriting for Persian and Latin letters alike.
enum FingerFont {
  mikhak('Mikhak', thickening: 0.075),
  playpen('PlaypenSansArabic', thickening: 0.09);

  const FingerFont(this.family, {required this.thickening});

  final String family;

  /// What the thin letters gain to become a fingertip wide, in ems.
  final double thickening;
}

/// [text] laid out in letters as thick and round as a fingertip leaves them.
///
/// Sizes are in hundredths of an em. Scale the canvas to get another size.
class FingerText {
  FingerText(String text, this.font, {double lineWidth = double.infinity})
    : _lines = [
        for (final line in text.split('\n'))
          ..._Line.wrapped(line, font, lineWidth),
      ];

  /// Lays [text] out for [room], over more lines than were typed only when it
  /// would otherwise be thinner than [readable]. The finger is [thickest] at
  /// most. Words stay whole, unless one is so long that nobody could read it.
  factory FingerText.fitted(
    String text,
    FingerFont font, {
    required Size room,
    double readable = 7,
    double thickest = maxThickness,
  }) {
    final asTyped = FingerText(text, font);
    var best = asTyped;
    double finger() => best.scaleFor(room, thickest) * thickness;
    void wrap({required double narrowest, required double until}) {
      for (var parts = 2; parts <= 24 && finger() < until; parts++) {
        final width = asTyped.size.width / parts * 1.08;
        final wrapped = FingerText(
          text,
          font,
          lineWidth: max(width, narrowest),
        );
        if (wrapped.scaleFor(room, thickest) * thickness > finger()) {
          if (best != asTyped) best.dispose();
          best = wrapped;
        } else {
          wrapped.dispose();
        }
        if (width < narrowest) break;
      }
    }

    wrap(narrowest: asTyped._widestWord + 1, until: readable);
    wrap(narrowest: 0, until: readable * 0.4);
    if (best != asTyped) asTyped.dispose();
    return best;
  }

  static const double em = 100;

  /// Width of the finger, in the same units as [size].
  static const double thickness = 0.135 * em;

  /// The widest finger that new text gets, in screen pixels.
  static const double maxThickness = 30;

  final FingerFont font;
  final List<_Line> _lines;

  late final Size size = Size(
    _lines.fold(0, (width, line) => max(width, line.width)),
    _lines.fold(0, (height, line) => height + line.height),
  );

  double get _widestWord =>
      _lines.fold(0, (width, line) => max(width, line.widestWord));

  /// How much larger this can be drawn in [room].
  double scaleFor(Size room, [double thickest = maxThickness]) => [
    room.width / size.width,
    room.height / size.height,
    thickest / thickness,
  ].reduce(min);

  void paint(Canvas canvas, Color color) {
    var top = 0.0;
    for (final line in _lines) {
      line.paint(canvas, Offset((size.width - line.width) / 2, top), color);
      top += line.height;
    }
  }

  void dispose() {
    for (final line in _lines) {
      line.dispose();
    }
  }
}

class _Line {
  _Line(String text, FingerFont font, TextDirection direction)
    : _ink = _layOut(text, font, direction, _inkPaint),
      _rim = _layOut(
        text,
        font,
        direction,
        _roundPaint(font.thickening * FingerText.em),
      );

  /// Breaks [text] into lines of at most [width]. They are laid out one by one,
  /// because inside a wrapped paragraph hearts end up beside their gaps.
  static List<_Line> wrapped(String text, FingerFont font, double width) {
    final direction = directionOf(text);
    if (width.isInfinite) return [_Line(text, font, direction)];
    final whole = _layOut(text, font, direction, _inkPaint, width);
    final lines = <_Line>[];
    for (var start = 0; start < text.length;) {
      final end = max(
        start + 1,
        whole.getLineBoundary(TextPosition(offset: start)).end,
      );
      final line = text.substring(start, end).trim();
      if (line.isNotEmpty) lines.add(_Line(line, font, direction));
      start = end;
    }
    whole.dispose();
    return lines;
  }

  static const _em = FingerText.em;
  static const _heartSize = Size(_em, _em * 0.78);

  static final _inkPaint = Paint()..color = const Color(0xFFFFFFFF);

  static Paint _roundPaint(double width) => Paint()
    ..color = const Color(0xFFFFFFFF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  /// The letters of the font, and the stroke all round that thickens them.
  final TextPainter _ink;
  final TextPainter _rim;

  double get width => _ink.width;
  double get height => _ink.height;
  double get widestWord => _ink.minIntrinsicWidth;

  static TextPainter _layOut(
    String text,
    FingerFont font,
    TextDirection direction,
    Paint paint, [
    double width = double.infinity,
  ]) {
    final parts = text.split(heart);
    return TextPainter(
        textDirection: direction,
        text: TextSpan(
          style: TextStyle(
            fontFamily: font.family,
            fontSize: _em,
            height: 1.45,
            foreground: paint,
          ),
          children: [
            for (final (i, part) in parts.indexed) ...[
              if (i > 0) const WidgetSpan(child: SizedBox.shrink()),
              TextSpan(text: part),
            ],
          ],
        ),
      )
      ..setPlaceholderDimensions([
        for (var i = 1; i < parts.length; i++)
          const PlaceholderDimensions(
            size: _heartSize,
            alignment: PlaceholderAlignment.bottom,
          ),
      ])
      ..layout(maxWidth: width);
  }

  void paint(Canvas canvas, Offset offset, Color color) {
    canvas.saveLayer(
      null,
      Paint()..colorFilter = ColorFilter.mode(color, BlendMode.srcIn),
    );
    _ink.paint(canvas, offset);
    _rim.paint(canvas, offset);
    // Letters stand on this line, hearts dip a little below it.
    final bottom =
        _ink.computeDistanceToActualBaseline(TextBaseline.alphabetic) +
        _em * 0.05;
    for (final gap in _ink.inlinePlaceholderBoxes ?? const <TextBox>[]) {
      final box = Offset(gap.left, bottom - _heartSize.height) & _heartSize;
      canvas.drawPath(
        _heartIn(box.shift(offset).deflate(FingerText.thickness / 2)),
        _roundPaint(FingerText.thickness),
      );
    }
    canvas.restore();
  }

  /// One go of the finger, from the dip round both sides and back.
  static Path _heartIn(Rect box) {
    Offset at(double x, double y) =>
        Offset(box.left + x * box.width, box.top + y * box.height);
    final path = Path()..moveTo(at(0.5, 0.26).dx, at(0.5, 0.26).dy);
    void curve(Offset a, Offset b, Offset c) =>
        path.cubicTo(a.dx, a.dy, b.dx, b.dy, c.dx, c.dy);
    curve(at(0.42, -0.02), at(0.08, -0.12), at(0.02, 0.28));
    curve(at(-0.03, 0.62), at(0.34, 0.84), at(0.52, 1));
    curve(at(0.66, 0.82), at(1.05, 0.58), at(0.98, 0.24));
    curve(at(0.9, -0.12), at(0.58, -0.04), at(0.49, 0.3));
    return path;
  }

  void dispose() {
    _ink.dispose();
    _rim.dispose();
  }
}

/// The outline of written words. Its middle is at the origin and its unit is
/// the width of the finger.
class TextShape {
  TextShape._(
    this.text,
    this.font,
    this.path,
    this.stamp,
    List<List<Offset>> outlines,
  ) : _outer = [
        for (final outline in outlines)
          if (_area(outline) > 0) outline,
      ];

  /// Writes [text], wrapped to suit a screen area of size [screen]. Null if
  /// there is nothing to see.
  static Future<TextShape?> write(
    String text,
    FingerFont font, {
    required Size screen,
  }) async {
    final written = FingerText.fitted(text, font, room: _roomOn(screen));
    const margin = FingerText.em * 0.6;
    final size = Size(
      written.size.width + margin * 2,
      written.size.height + margin * 2,
    );
    // Sharp enough for a name across a large photo, small enough to be quick.
    final scale = min(1, sqrt(1.5e6 / (size.width * size.height))).toDouble();
    final outlines = await traceOutlines(
      Size(size.width * scale, size.height * scale),
      (canvas) {
        canvas.scale(scale);
        canvas.translate(margin, margin);
        written.paint(canvas, const Color(0xFFFFFFFF));
      },
    );
    written.dispose();
    if (outlines.isEmpty) return null;

    final uneven = [
      for (final outline in outlines)
        [for (final point in outline) _unsteady(point / scale)],
    ];
    final middle = smoothPath(uneven).getBounds().center;
    final placed = [
      for (final outline in uneven)
        [for (final point in outline) (point - middle) / FingerText.thickness],
    ];
    final path = smoothPath(placed);
    return TextShape._(text, font, path, await TextStamp.of(path), placed);
  }

  final String text;
  final FingerFont font;
  final Path path;

  /// A picture of [path] for the mask of what was wiped.
  final TextStamp stamp;
  final List<List<Offset>> _outer;

  /// How wide the finger should be, in photo pixels, for new text on an [area]
  /// of the photo that shows at [viewScale].
  double widthFor(Size area, double viewScale) {
    final room = _roomOn(area);
    final bounds = path.getBounds();
    return [
      room.width / bounds.width,
      room.height / bounds.height,
      FingerText.maxThickness / viewScale,
    ].reduce(min);
  }

  static Size _roomOn(Size area) => Size(area.width * 0.86, area.height * 0.6);

  /// A finger does not keep to a line, nor press evenly. Joined letters stay
  /// joined, because neighbouring points move alike.
  static Offset _unsteady(Offset point) {
    final x = point.dx / FingerText.em, y = point.dy / FingerText.em;
    return point +
        Offset(
              0.018 * sin(y * 5.1 + x * 0.9) + 0.006 * sin(x * 17 + y * 13),
              0.045 * sin(x * 1.9 + y * 1.3) +
                  0.02 * sin(x * 4.3 + y * 2.9) +
                  0.006 * sin(x * 15 - y * 19),
            ) *
            FingerText.em;
  }

  /// The undersides of the letters: every point of the outline that water
  /// running towards [down] would leave from.
  List<Offset> lowPoints(Offset down) {
    double depth(Offset p) => p.dx * down.dx + p.dy * down.dy;
    double across(Offset p) => p.dx * down.dy - p.dy * down.dx;
    final low = <Offset>[];
    for (final outline in _outer) {
      final count = outline.length;
      Offset at(int i) => outline[i % count];
      bool isLowest(int i, int step) {
        final from = at(i);
        var way = 0.0;
        for (var j = i + step; way < 1; j += step) {
          way += (at(j) - at(j - step)).distance;
          final other = depth(at(j));
          if (step > 0 ? other >= depth(from) : other > depth(from)) {
            return at(j) == from;
          }
        }
        return true;
      }

      for (var i = count; i < count * 2; i++) {
        // The letter is to the right of its outline. Where that is further
        // down, this is the top edge of a hollow.
        final isUnderside = across(at(i + 1) - at(i - 1)) < 0;
        if (isUnderside && isLowest(i, 1) && isLowest(i, -1)) low.add(at(i));
      }
    }
    return low..sort((a, b) => across(a).compareTo(across(b)));
  }

  static double _area(List<Offset> outline) {
    var twice = 0.0;
    for (var i = 0; i < outline.length; i++) {
      final a = outline[i], b = outline[(i + 1) % outline.length];
      twice += a.dx * b.dy - b.dx * a.dy;
    }
    return twice / 2;
  }
}

/// A small picture of letters with a blurred border. Because of that it still
/// has a smooth outline when much enlarged.
class TextStamp {
  TextStamp._(this._image, this._place);

  static Future<TextStamp> of(Path path) async {
    // Room for the blur.
    final place = path.getBounds().inflate(0.7);
    final scale = [
      16.0,
      2048 / place.longestSide,
      sqrt(1.5e6 / (place.width * place.height)),
    ].reduce(min);
    final width = (place.width * scale).ceil();
    final height = (place.height * scale).ceil();
    final sharp = await _draw(width, height, (canvas) {
      canvas.scale(width / place.width, height / place.height);
      canvas.translate(-place.left, -place.top);
      canvas.drawPath(path, Paint()..color = const Color(0xFFFFFFFF));
    });
    try {
      final blurred = await _draw(
        width,
        height,
        (canvas) => drawBlurred(canvas, sharp, 0.15 * scale),
      );
      return TextStamp._(blurred, place);
    } finally {
      sharp.dispose();
    }
  }

  static Future<ui.Image> _draw(
    int width,
    int height,
    void Function(Canvas canvas) paint,
  ) async {
    final recorder = PictureRecorder();
    paint(Canvas(recorder));
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(width, height);
    } finally {
      picture.dispose();
    }
  }

  final ui.Image _image;
  final Rect _place;

  void paint(Canvas canvas) => canvas.drawImageRect(
    _image,
    wholeOf(_image),
    _place,
    Paint()..filterQuality = FilterQuality.medium,
  );

  void dispose() => _image.dispose();
}
