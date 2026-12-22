import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_mark.dart';
import 'package:steamy_draw/editor/engine/glass_viewport.dart';

/// Lies over the canvas while a text is being placed: one finger anywhere moves
/// the text, two fingers also resize and turn it.
class TextPlacer extends StatefulWidget {
  const TextPlacer({super.key, required this.glass, required this.viewport});

  final GlassController glass;
  final GlassViewport viewport;

  @override
  State<TextPlacer> createState() => _TextPlacerState();
}

class _TextPlacerState extends State<TextPlacer> {
  /// The finger is at least this wide on screen, so text can't get lost.
  static const _thinnest = 2.0;

  /// Text turned less than this hangs straight.
  static const _straight = pi / 45;

  final Map<int, Offset> _fingers = {};

  /// How things were when the last finger came or went.
  TextMark? _from;
  Offset _fromFocal = Offset.zero;
  Offset _fromSpan = Offset.zero;

  void _onDown(PointerDownEvent event) {
    _fingers[event.pointer] = event.localPosition;
    _takeHold();
  }

  void _onMove(PointerMoveEvent event) {
    final from = _from;
    if (from == null || !_fingers.containsKey(event.pointer)) return;
    _fingers[event.pointer] = event.localPosition;
    final (focal, span) = _grip();
    var grow = 1.0;
    var turn = 0.0;
    if (_fromSpan.distance > 0 && span.distance > 0) {
      grow = span.distance / _fromSpan.distance;
      turn = span.direction - _fromSpan.direction;
    }
    _change(from, focal: focal, grow: grow, turn: turn);
  }

  void _onEnd(PointerEvent event) {
    if (_fingers.remove(event.pointer) != null) _takeHold();
  }

  void _onSignal(PointerSignalEvent event) {
    final draft = widget.glass.textDraft;
    if (event is! PointerScrollEvent || draft == null) return;
    _fromFocal = event.localPosition;
    _change(
      draft,
      focal: event.localPosition,
      grow: exp(-event.scrollDelta.dy / 400),
      turn: 0,
    );
    _takeHold();
  }

  void _takeHold() {
    _from = _fingers.isEmpty ? null : widget.glass.textDraft;
    if (_from == null) return;
    final (focal, span) = _grip();
    _fromFocal = focal;
    _fromSpan = span;
  }

  /// The middle of the first two fingers and the way from one to the other.
  (Offset, Offset) _grip() {
    final [first, ...others] = _fingers.values.toList();
    if (others.isEmpty) return (first, Offset.zero);
    return ((first + others.first) / 2, others.first - first);
  }

  void _change(
    TextMark from, {
    required Offset focal,
    required double grow,
    required double turn,
  }) {
    final viewport = widget.viewport;
    final width = max(from.width * grow, _thinnest / viewport.scale);
    var angle = from.angle + turn;
    if (turn != 0) {
      final upright = (angle / (2 * pi)).round() * 2 * pi;
      if ((angle - upright).abs() < _straight) angle = upright;
    }
    // The spot of the text that was held stays between the fingers.
    final held = from.center - viewport.toPhoto(_fromFocal);
    final arm = held == Offset.zero
        ? held
        : Offset.fromDirection(
            held.direction + angle - from.angle,
            held.distance * width / from.width,
          );
    widget.glass.moveText(
      from.copyWith(
        center: viewport.toPhoto(focal) + arm,
        width: width,
        angle: angle,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _onDown,
      onPointerMove: _onMove,
      onPointerUp: _onEnd,
      onPointerCancel: _onEnd,
      onPointerSignal: _onSignal,
      child: CustomPaint(painter: _FramePainter(widget.glass, widget.viewport)),
    );
  }
}

/// A thin frame round the text, to show that it can still be moved.
class _FramePainter extends CustomPainter {
  _FramePainter(this.glass, this.viewport) : super(repaint: glass);

  final GlassController glass;
  final GlassViewport viewport;

  @override
  void paint(Canvas canvas, Size size) {
    final text = glass.textDraft;
    if (text == null) return;
    final scale = text.width * viewport.scale;
    final box = text.shape.path.getBounds();
    final center = viewport.toView(text.center);
    canvas.clipRect(Offset.zero & size);
    canvas.translate(center.dx, center.dy);
    canvas.rotate(text.angle);
    final frame = RRect.fromRectAndRadius(
      Rect.fromLTRB(
        box.left * scale,
        box.top * scale,
        box.right * scale,
        box.bottom * scale,
      ).inflate(8),
      const Radius.circular(10),
    );
    for (final (width, color) in const [
      (3.0, Color(0x59000000)),
      (1.5, Color(0xE6FFFFFF)),
    ]) {
      canvas.drawRRect(
        frame,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_FramePainter old) =>
      old.glass != glass || old.viewport != viewport;
}
