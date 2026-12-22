import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:steamy_draw/editor/engine/glass_cache.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_renderer.dart';
import 'package:steamy_draw/editor/engine/glass_viewport.dart';

/// The glass on screen: shows the photo and lets a finger wipe it.
class GlassCanvas extends StatefulWidget {
  const GlassCanvas({super.key, required this.glass});

  final GlassController glass;

  @override
  State<GlassCanvas> createState() => _GlassCanvasState();
}

class _GlassCanvasState extends State<GlassCanvas>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onTick);
  late final GlassCache _cache = GlassCache(widget.glass);
  Duration _lastTick = Duration.zero;
  int? _drawingPointer;

  @override
  void initState() {
    super.initState();
    widget.glass.addListener(_runWaterIfNeeded);
  }

  @override
  void dispose() {
    widget.glass.removeListener(_runWaterIfNeeded);
    _ticker.dispose();
    _cache.dispose();
    super.dispose();
  }

  void _runWaterIfNeeded() {
    if (widget.glass.hasRunningDrops && !_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final seconds = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    // Long gaps (a backgrounded app) should not make the water jump.
    widget.glass.tick(seconds.clamp(0, 0.05));
    if (!widget.glass.hasRunningDrops) {
      _ticker.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = GlassViewport.fit(
          photo: widget.glass.photoSize,
          view: constraints.biggest,
        );
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (event) {
            if (_drawingPointer != null) return;
            _drawingPointer = event.pointer;
            widget.glass.startStroke(viewport.toPhoto(event.localPosition));
          },
          onPointerMove: (event) {
            if (event.pointer != _drawingPointer) return;
            widget.glass.extendStroke(viewport.toPhoto(event.localPosition));
          },
          onPointerUp: (event) {
            if (event.pointer != _drawingPointer) return;
            _drawingPointer = null;
            widget.glass.endStroke();
          },
          onPointerCancel: (event) {
            if (event.pointer != _drawingPointer) return;
            _drawingPointer = null;
            widget.glass.cancelStroke();
          },
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size.infinite,
              painter: _GlassPainter(widget.glass, viewport, _cache),
            ),
          ),
        );
      },
    );
  }
}

class _GlassPainter extends CustomPainter {
  _GlassPainter(this.glass, this.viewport, this.cache) : super(repaint: glass);

  final GlassController glass;
  final GlassViewport viewport;
  final GlassCache cache;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.translate(viewport.offset.dx, viewport.offset.dy);
    canvas.scale(viewport.scale);
    const GlassRenderer().paint(canvas, glass, cache: cache);
  }

  @override
  bool shouldRepaint(_GlassPainter oldDelegate) =>
      oldDelegate.glass != glass || oldDelegate.viewport != viewport;
}
