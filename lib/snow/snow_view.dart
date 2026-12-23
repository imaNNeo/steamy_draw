import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:steamy_draw/snow/snow_controller.dart';
import 'package:steamy_draw/snow/snow_painter.dart';

/// A photo under snow that can be wiped away with one finger.
class SnowView extends StatefulWidget {
  const SnowView({
    super.key,
    required this.snow,
    required this.photo,
    required this.tools,
  });

  final SnowController snow;
  final SnowyPhoto photo;
  final SnowTools tools;

  @override
  State<SnowView> createState() => _SnowViewState();
}

class _SnowViewState extends State<SnowView>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onTick)..start();
  Duration _last = Duration.zero;

  int? _pointer;
  Duration _touchedAt = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker;
  }

  void _onTick(Duration now) {
    final seconds = (now - _last).inMicroseconds / 1e6;
    _last = now;
    widget.snow.tick(seconds);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _onUp(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    widget.snow.lift();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      widget.snow.snowIn(size: constraints.biggest);
      return Listener(
        behavior: HitTestBehavior.opaque,
        onPointerHover: (event) => widget.snow.lookFrom(event.localPosition),
        onPointerDown: (event) {
          // Browsers may lose track of a finger, so a new one always counts.
          if (_pointer != null) widget.snow.lift();
          _pointer = event.pointer;
          _touchedAt = event.timeStamp;
          widget.snow.touch(event.localPosition);
        },
        onPointerMove: (event) {
          if (event.pointer != _pointer) return;
          final seconds = (event.timeStamp - _touchedAt).inMicroseconds / 1e6;
          _touchedAt = event.timeStamp;
          widget.snow.wipe(event.localPosition, seconds);
        },
        onPointerUp: _onUp,
        onPointerCancel: _onUp,
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: SnowPainter(
              snow: widget.snow,
              photo: widget.photo,
              tools: widget.tools,
              pixelRatio: MediaQuery.devicePixelRatioOf(context),
            ),
          ),
        ),
      );
    },
  );
}
