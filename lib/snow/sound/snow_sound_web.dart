import 'dart:js_interop';
import 'dart:math';

import 'package:steamy_draw/snow/snow_kind.dart';
import 'package:steamy_draw/snow/sound/snow_crunch.dart';
import 'package:steamy_draw/snow/sound/snow_sound.dart';
import 'package:web/web.dart' hide Float32List;

SnowSound makeSnowSound() => _WebSnowSound();

/// A loop of crunching that gets louder and quicker with the finger.
class _WebSnowSound implements SnowSound {
  AudioContext? _audio;
  GainNode? _volume;
  BiquadFilterNode? _tone;
  AudioBufferSourceNode? _loop;
  SnowKind? _kind;
  final Map<SnowKind, AudioBuffer> _crunches = {};

  @override
  bool get isAvailable => true;

  @override
  void start(SnowKind kind) {
    try {
      final audio = _audio ??= AudioContext();
      audio.resume();
      if (_volume == null) {
        final volume = _volume = audio.createGain()..gain.value = 0;
        final tone = _tone = audio.createBiquadFilter()..type = 'lowpass';
        tone.connect(volume);
        volume.connect(audio.destination);
      }
      if (_kind == kind) return;
      _kind = kind;
      _loop?.stop();
      _loop = audio.createBufferSource()
        ..buffer = _crunches[kind] ??= _bufferOf(audio, kind)
        ..loop = true
        ..connect(_tone!)
        ..start();
    } catch (_) {
      // Snow is as good without it.
      _audio = null;
      _volume = null;
      _kind = null;
    }
  }

  AudioBuffer _bufferOf(AudioContext audio, SnowKind kind) {
    final crunch = makeCrunch(kind, audio.sampleRate.round());
    return audio.createBuffer(1, crunch.length, audio.sampleRate)
      ..copyToChannel(crunch.toJS, 0);
  }

  void _glide(AudioParam param, double to, double seconds) =>
      param.setTargetAtTime(to, _audio!.currentTime, seconds);

  @override
  void rub(double speed, double snow) {
    if (_volume == null) return;
    final loud = pow(speed.clamp(0.0, 1.0), 0.6) * (0.12 + 0.88 * snow);
    _glide(_volume!.gain, loud * 0.5, 0.025);
    _glide(_tone!.frequency, 1400 + 7000 * speed, 0.05);
    _glide(_loop!.playbackRate, 0.8 + 0.45 * speed, 0.05);
  }

  @override
  void stop() {
    if (_volume != null) _glide(_volume!.gain, 0, 0.06);
  }

  @override
  void dispose() {
    _audio?.close();
    _audio = null;
    _volume = null;
  }
}
