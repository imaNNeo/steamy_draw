import 'package:steamy_draw/snow/snow_kind.dart';
import 'package:steamy_draw/snow/sound/snow_sound.dart';

/// Phones don't have the sound yet.
SnowSound makeSnowSound() => _Silence();

class _Silence implements SnowSound {
  @override
  bool get isAvailable => false;
  @override
  void start(SnowKind kind) {}
  @override
  void rub(double speed, double snow) {}
  @override
  void stop() {}
  @override
  void dispose() {}
}
