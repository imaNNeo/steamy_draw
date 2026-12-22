import 'dart:async';

import 'package:flutter/foundation.dart';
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

class _GravityListenerState extends State<GravityListener> {
  StreamSubscription<AccelerometerEvent>? _subscription;

  @override
  void initState() {
    super.initState();
    final hasSensor =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    if (hasSensor) {
      _subscription = accelerometerEventStream(
        samplingPeriod: SensorInterval.gameInterval,
      ).listen(_onAcceleration, onError: (_) {}, cancelOnError: true);
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  void _onAcceleration(AccelerometerEvent event) {
    widget.glass.gravity = screenGravity(
      event.x,
      event.y,
      landscape: MediaQuery.orientationOf(context) == Orientation.landscape,
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Which way is down on the screen, from accelerometer axes that stay fixed to
/// the phone's body even when the interface rotates.
Offset screenGravity(double x, double y, {required bool landscape}) {
  final body = Offset(-x, y);
  if (body.distance < 2) {
    // Lying flat on a table: there is no real "down", so keep it simple.
    return const Offset(0, 1);
  }
  if (!landscape) return body;
  // The interface is turned a quarter either way; down is the one at the bottom.
  final clockwise = Offset(-body.dy, body.dx);
  return clockwise.dy >= 0 ? clockwise : -clockwise;
}
