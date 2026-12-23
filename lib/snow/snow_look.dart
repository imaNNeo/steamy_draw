import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:steamy_draw/editor/engine/picture_image.dart';
import 'package:steamy_draw/snow/snow_kind.dart';
import 'package:steamy_draw/snow/snow_pictures.dart';

export 'package:steamy_draw/snow/snow_kind.dart';

/// What stays the same for all snow: the program and its small pictures.
class SnowTools {
  SnowTools._(this.shader, this.grains, this.crystals, this.crumbs);

  final ui.FragmentShader shader;
  final ui.Image grains, crystals, crumbs;

  /// Null until [load] is done. They are kept from then on.
  static SnowTools? get ready => _ready;
  static SnowTools? _ready;

  static Future<void>? _loading;

  /// Fails on a phone that can't run the shader.
  static Future<void> load() => _loading ??= _load();

  static Future<void> _load() async {
    try {
      final program = await ui.FragmentProgram.fromAsset('shaders/snow.frag');
      _ready = SnowTools._(
        program.fragmentShader(),
        await makeGrains(),
        await makeCrystals(),
        await makeCrumbs(),
      );
    } catch (_) {
      _loading = null;
      rethrow;
    }
  }
}

/// A kind of snow in the light of one photo.
class SnowLook {
  const SnowLook(this.kind, {required this.day});

  final SnowKind kind;

  /// How bright the photo is, 0 (night) to 1.
  final double day;

  /// Once this is done, the snow can be painted.
  static Future<SnowLook> on(ui.Image photo, SnowKind kind) async {
    // The owner may dispose of the photo meanwhile.
    final own = photo.clone();
    try {
      await SnowTools.load();
      return SnowLook(kind, day: await _brightnessOf(own));
    } finally {
      own.dispose();
    }
  }

  static Future<double> _brightnessOf(ui.Image photo) async {
    const side = 24;
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImageRect(
      photo,
      wholeOf(photo),
      const Rect.fromLTWH(0, 0, side + 0.0, side + 0.0),
      Paint()..filterQuality = FilterQuality.medium,
    );
    final picture = recorder.endRecording();
    final small = await picture.toImage(side, side);
    picture.dispose();
    final pixels = (await small.toByteData())!.buffer.asUint8List();
    small.dispose();
    var light = 0.0;
    for (var i = 0; i < pixels.length; i += 4) {
      light +=
          0.2126 * pixels[i] + 0.7152 * pixels[i + 1] + 0.0722 * pixels[i + 2];
    }
    final mean = light / (side * side * 255);
    return ((mean - 0.12) / 0.33).clamp(0.0, 1.0);
  }
}
