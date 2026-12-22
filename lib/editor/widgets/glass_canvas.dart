import 'dart:math';
import 'dart:ui' show lerpDouble;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_layers.dart';
import 'package:steamy_draw/editor/engine/glass_renderer.dart';
import 'package:steamy_draw/editor/engine/glass_viewport.dart';
import 'package:steamy_draw/editor/widgets/floating_styles.dart';
import 'package:steamy_draw/editor/widgets/text_placer.dart';
import 'package:steamy_draw/resources.dart';

/// The glass on screen: one finger wipes it, two fingers zoom and move it.
class GlassCanvas extends StatefulWidget {
  const GlassCanvas({super.key, required this.glass, this.fill = false});

  final GlassController glass;

  /// Whether the photo fills all of the widget, cut off where it has another
  /// shape. It can't be zoomed then.
  final bool fill;

  @override
  State<GlassCanvas> createState() => _GlassCanvasState();
}

class _GlassCanvasState extends State<GlassCanvas>
    with TickerProviderStateMixin {
  /// A second finger this soon after the first means zooming was intended.
  static const _pinchDelay = Duration(milliseconds: 300);

  /// Shorter than this, in screen pixels, a line that the system breaks off was
  /// the start of its own gesture, such as going back from the edge.
  static const _systemGesture = 40.0;

  late final Ticker _ticker = createTicker(_onTick);
  late final GlassLayers _layers = GlassLayers(widget.glass);
  late final AppLifecycleListener _lifecycle;
  Duration _lastTick = Duration.zero;

  late final AnimationController _backToFit = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  )..addListener(_onFitStep);
  ({double zoom, Offset center}) _fitFrom = (zoom: 1, center: Offset.zero);

  Size _view = Size.zero;
  double _zoom = 1;

  /// The photo pixel in the middle of the view.
  late Offset _center = _photoCenter;

  final Map<int, Offset> _fingers = {};
  PointerDownEvent? _drawingFinger;
  _Pinch? _pinch;

  Size get _photo => widget.glass.photoSize;
  Offset get _photoCenter => _photo.center(Offset.zero);

  GlassViewport get _viewport => GlassViewport.zoomed(
    photo: _photo,
    view: _view,
    zoom: widget.fill
        ? GlassViewport.fillingZoom(photo: _photo, view: _view)
        : _zoom,
    photoPoint: _center,
    viewPoint: _view.center(Offset.zero),
  );

  @override
  void initState() {
    super.initState();
    widget.glass.addListener(_runWaterIfNeeded);
    widget.glass.movement.addListener(_runWaterIfNeeded);
    _lifecycle = AppLifecycleListener(onHide: _onHide);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    widget.glass.removeListener(_runWaterIfNeeded);
    widget.glass.movement.removeListener(_runWaterIfNeeded);
    _ticker.dispose();
    _backToFit.dispose();
    _layers.dispose();
    super.dispose();
  }

  /// Another app takes over: the fingers now on the screen may never be heard of
  /// again, and the memory is better given back.
  void _onHide() {
    _breakOff();
    _fingers.clear();
    _pinch = null;
    _layers.forgetPictures();
  }

  void _runWaterIfNeeded() {
    if (!_ticker.isActive && widget.glass.hasRunningDrops) {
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

  void _onDown(PointerDownEvent event) {
    _backToFit.stop();
    _fingers[event.pointer] = event.localPosition;
    final first = _drawingFinger;
    if (_fingers.length == 1) {
      _drawingFinger = event;
      widget.glass.startStroke(_viewport.toPhoto(event.localPosition));
    } else if (widget.fill) {
      return;
    } else if (first == null) {
      _startPinch();
    } else if (event.timeStamp - first.timeStamp < _pinchDelay ||
        (_fingers[first.pointer]! - first.localPosition).distance <
            kTouchSlop) {
      _drawingFinger = null;
      widget.glass.cancelStroke();
      _startPinch();
    }
    // Otherwise a hand came to rest while drawing: carry on with the stroke.
  }

  void _onMove(PointerMoveEvent event) {
    if (!_fingers.containsKey(event.pointer)) return;
    _fingers[event.pointer] = event.localPosition;
    if (event.pointer == _drawingFinger?.pointer) {
      widget.glass.extendStroke(_viewport.toPhoto(event.localPosition));
    } else if (_pinch case final pinch? when pinch.uses(event.pointer)) {
      final (focal, span) = _measure(pinch.a, pinch.b);
      _show(pinch.zoom * span / pinch.span, pinch.photoPoint, focal);
    }
  }

  void _onEnd(PointerEvent event) {
    _fingers.remove(event.pointer);
    if (event.pointer == _drawingFinger?.pointer) {
      if (event is PointerUpEvent) {
        _drawingFinger = null;
        widget.glass
          ..extendStroke(_viewport.toPhoto(event.localPosition))
          ..endStroke();
      } else {
        _breakOff();
      }
    } else if (_pinch?.uses(event.pointer) ?? false) {
      _pinch = null;
      if (_fingers.length >= 2) {
        _startPinch();
      } else if (_zoom < 1.1) {
        _fit();
      }
    }
  }

  /// Ends the stroke without the finger being lifted. What was drawn stays.
  void _breakOff() {
    _drawingFinger = null;
    final stroke = widget.glass.activeStroke;
    if (stroke == null) return;
    final length = stroke.bounds.longestSide - stroke.width;
    length * widget.glass.viewScale < _systemGesture
        ? widget.glass.cancelStroke()
        : widget.glass.endStroke();
  }

  void _onSignal(PointerSignalEvent event) {
    final factor = switch (event) {
      PointerScrollEvent() => exp(-event.scrollDelta.dy / 400),
      PointerScaleEvent() => event.scale,
      _ => null,
    };
    if (factor == null || _drawingFinger != null || widget.fill) return;
    _backToFit.stop();
    _show(
      _zoom * factor,
      _viewport.toPhoto(event.localPosition),
      event.localPosition,
    );
  }

  void _startPinch() {
    final [a, b, ...] = _fingers.keys.toList();
    final (focal, span) = _measure(a, b);
    _pinch = _Pinch(
      a: a,
      b: b,
      zoom: _zoom,
      span: span,
      photoPoint: _viewport.toPhoto(focal),
    );
  }

  /// The middle of two fingers and how far apart they are.
  (Offset, double) _measure(int a, int b) {
    final first = _fingers[a]!, second = _fingers[b]!;
    return ((first + second) / 2, max(1, (first - second).distance));
  }

  /// Zooms to [zoom] with [photoPoint] at [viewPoint], within limits.
  void _show(double zoom, Offset photoPoint, Offset viewPoint) {
    final maxZoom = GlassViewport.maxZoom(photo: _photo, view: _view);
    setState(() {
      _zoom = zoom.clamp(1, maxZoom);
      _center = GlassViewport.zoomed(
        photo: _photo,
        view: _view,
        zoom: _zoom,
        photoPoint: photoPoint,
        viewPoint: viewPoint,
      ).toPhoto(_view.center(Offset.zero));
    });
  }

  void _fit() {
    _fitFrom = (zoom: _zoom, center: _center);
    _backToFit.forward(from: 0);
  }

  void _onFitStep() {
    setState(() {
      _zoom = lerpDouble(_fitFrom.zoom, 1, _backToFit.value)!;
      _center = Offset.lerp(_fitFrom.center, _photoCenter, _backToFit.value)!;
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _view = constraints.biggest;
        // Squeezed to nothing by a tiny window, there is no scale to speak of.
        if (_view.isEmpty) return const SizedBox.expand();
        final viewport = _viewport;
        widget.glass
          ..viewScale = viewport.scale
          ..visibleArea = viewport.visiblePart(photo: _photo, view: _view);
        return Stack(
          fit: StackFit.expand,
          children: [
            Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: _onDown,
              onPointerMove: _onMove,
              onPointerUp: _onEnd,
              onPointerCancel: _onEnd,
              onPointerSignal: _onSignal,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _GlassPainter(
                    widget.glass,
                    viewport,
                    MediaQuery.devicePixelRatioOf(context),
                    _layers,
                  ),
                ),
              ),
            ),
            ListenableBuilder(
              listenable: widget.glass,
              builder: (context, _) => widget.glass.textDraft == null
                  ? const SizedBox.shrink()
                  : TextPlacer(glass: widget.glass, viewport: viewport),
            ),
            if (_zoom > 1)
              PositionedDirectional(
                end: 12 + MediaQuery.paddingOf(context).horizontal / 2,
                bottom: 12 + MediaQuery.paddingOf(context).bottom,
                child: IconButton(
                  style: FloatingStyles.round,
                  tooltip: AppTexts.showWholePhoto,
                  icon: const Icon(Icons.fit_screen),
                  onPressed: _fit,
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Two fingers zooming and moving the photo, and how things were at the start.
class _Pinch {
  const _Pinch({
    required this.a,
    required this.b,
    required this.zoom,
    required this.span,
    required this.photoPoint,
  });

  final int a;
  final int b;
  final double zoom;
  final double span;

  /// The photo pixel that stays between the fingers.
  final Offset photoPoint;

  bool uses(int pointer) => pointer == a || pointer == b;
}

class _GlassPainter extends CustomPainter {
  _GlassPainter(this.glass, this.viewport, this.pixelRatio, this.layers)
    : super(repaint: Listenable.merge([glass, glass.movement]));

  final GlassController glass;
  final GlassViewport viewport;
  final double pixelRatio;
  final GlassLayers layers;

  @override
  void paint(Canvas canvas, Size size) {
    final part = viewport.visiblePart(photo: glass.photoSize, view: size);
    if (part.isEmpty) return;
    canvas.clipRect(Offset.zero & size);
    viewport.applyTo(canvas);
    paintGlass(
      canvas,
      glass,
      layers,
      part: part,
      scale: viewport.scale * pixelRatio,
    );
  }

  @override
  bool shouldRepaint(_GlassPainter oldDelegate) =>
      oldDelegate.glass != glass ||
      oldDelegate.viewport != viewport ||
      oldDelegate.pixelRatio != pixelRatio;
}
