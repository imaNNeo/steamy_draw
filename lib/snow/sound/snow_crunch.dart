import 'dart:math';
import 'dart:typed_data';

import 'package:steamy_draw/snow/snow_kind.dart';

/// Two seconds of rubbing through snow, to be played on and on.
///
/// Snow crunches because grain after grain breaks. So this is a great many
/// tiny cracks on top of a soft hiss.
Float32List makeCrunch(SnowKind kind, int rate) {
  final random = Random(4);
  final sound = Float32List(rate * 2);
  final (cracks, pitch, ring, hiss) = switch (kind) {
    SnowKind.powder => (500, 900.0, 0.004, 0.10),
    SnowKind.wet => (190, 420.0, 0.012, 0.05),
    SnowKind.icy => (420, 3100.0, 0.005, 0.07),
  };
  for (var n = 0; n < cracks; n++) {
    final start = random.nextInt(sound.length);
    final tone = pitch * pow(2, random.nextDouble() * 2 - 1);
    final fades = ring * (0.5 + random.nextDouble() * 1.5);
    final loud = pow(random.nextDouble(), 3) * 0.9 + 0.05;
    final length = (fades * 6 * rate).round();
    // Noise through a resonance: a crack with a hint of pitch.
    final turn = 2 * cos(2 * pi * tone / rate);
    const damping = 0.93;
    var last = 0.0, before = 0.0;
    for (var i = 0; i < length; i++) {
      final fade = exp(-i / (fades * rate)) * min(1, i / 12);
      final now =
          (random.nextDouble() * 2 - 1) * fade +
          turn * damping * last -
          damping * damping * before;
      before = last;
      last = now;
      sound[(start + i) % sound.length] += now * loud;
    }
  }
  var soft = 0.0;
  for (var i = 0; i < sound.length; i++) {
    soft += (random.nextDouble() * 2 - 1 - soft) * 0.35;
    sound[i] += soft * hiss * 3;
  }
  // As loud as the others, whatever the numbers above.
  var power = 0.0;
  for (final value in sound) {
    power += value * value;
  }
  final gain = 0.16 / sqrt(power / sound.length);
  for (var i = 0; i < sound.length; i++) {
    // Bends the loudest cracks instead of cutting them off.
    final value = sound[i] * gain;
    sound[i] = value / (1 + value.abs() * 0.7);
  }
  return sound;
}
