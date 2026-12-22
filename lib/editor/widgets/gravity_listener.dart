import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';

/// Keeps the water running towards the ground when the phone is tilted.
class GravityListener extends StatefulWidget {
  const GravityListener({super.key, required this.glass, required this.child});

  final GlassController glass;
  final Widget child;

  @override
  State<GravityListener> createState() => _GravityListenerState();
}

class _GravityListenerState extends State<GravityListener>
    with WidgetsBindingObserver {
  static const _screen = MethodChannel('steamy_draw/screen');

  /// What Android says about [screenGravity]'s turned. Neither a tablet that was
  /// built wide nor half a screen can be told from the shape of the window.
  bool? _turned;

  StreamSubscription<AccelerometerEvent>? _subscription;

  @override
  void initState() {
    super.initState();
    final hasSensor =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    if (hasSensor) {
      WidgetsBinding.instance.addObserver(this);
      _askIfTurned();
      _subscription = accelerometerEventStream(
        samplingPeriod: SensorInterval.gameInterval,
      ).listen(_onAcceleration, onError: (_) {}, cancelOnError: true);
    }
  }

  @override
  void didChangeMetrics() => _askIfTurned();

  Future<void> _askIfTurned() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final turned = await _screen.invokeMethod<bool>('isTurned');
      if (mounted) _turned = turned;
    } catch (_) {
      // The shape of the window has to do.
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _subscription?.cancel();
    super.dispose();
  }

  void _onAcceleration(AccelerometerEvent event) {
    widget.glass.gravity = screenGravity(
      event.x,
      event.y,
      turned:
          _turned ?? MediaQuery.orientationOf(context) == Orientation.landscape,
      // Tablets also turn their screen upside down, phones don't.
      anyWayUp: MediaQuery.sizeOf(context).shortestSide >= 600,
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Which way is down on the screen, from accelerometer axes that stay fixed to
/// the device's body even when the interface rotates.
///
/// [turned] tells that the interface is a quarter turn away from those axes,
/// [anyWayUp] that it may be upside down on them.
Offset screenGravity(
  double x,
  double y, {
  required bool turned,
  bool anyWayUp = false,
}) {
  final body = Offset(-x, y);
  if (body.distance < 2) {
    // Lying flat on a table: there is no real "down", so keep it simple.
    return const Offset(0, 1);
  }
  final down = turned ? Offset(-body.dy, body.dx) : body;
  // It could be turned either way; down is the one at the bottom.
  return (turned || anyWayUp) && down.dy < 0 ? -down : down;
}
