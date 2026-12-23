import 'package:steamy_draw/snow/snow_kind.dart';
import 'package:steamy_draw/snow/sound/snow_sound_none.dart'
    if (dart.library.js_interop) 'package:steamy_draw/snow/sound/snow_sound_web.dart';

/// The crunch of snow under a finger.
abstract class SnowSound {
  factory SnowSound() => makeSnowSound();

  bool get isAvailable;

  /// Call it while handling a touch: browsers are silent before one.
  void start(SnowKind kind);

  /// [speed] of the finger and how much snow is in its way, 0 to 1.
  void rub(double speed, double snow);

  void stop();
  void dispose();
}
