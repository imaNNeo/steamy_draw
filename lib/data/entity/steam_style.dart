import 'dart:ui';

/// The character of a steam. Everything here is plain data, so a new steam is
/// a new set of numbers. The fog slider then goes from a hint to all of it.
class SteamStyle {
  const SteamStyle({
    this.tint = const Color(0xFFE3E9EC),
    this.density = 0.86,
    this.patchiness = 0.5,
    this.gather = 0,
    this.blur = 0.024,
    this.brightness = 0,
    this.saturation = 1,
    this.textureStrength = 1,
    this.textureScale = 1,
  });

  /// Whatever is missing or makes no sense gets its default, and numbers are
  /// kept in the range that the renderer can draw.
  factory SteamStyle.fromJson(Object? json) {
    const base = SteamStyle();
    if (json is! Map) return base;
    double number(String key, double fallback, double min, double max) =>
        switch (json[key]) {
          final num value when !value.isNaN => value.toDouble().clamp(min, max),
          _ => fallback,
        };
    return SteamStyle(
      tint: _colorFrom(json['tint']) ?? base.tint,
      density: number('density', base.density, 0, 1),
      patchiness: number('patchiness', base.patchiness, 0, 1),
      gather: number('gather', base.gather, -1, 1),
      blur: number('blur', base.blur, 0, 0.1),
      brightness: number('brightness', base.brightness, -1, 1),
      saturation: number('saturation', base.saturation, 0, 2),
      textureStrength: number('texture_strength', base.textureStrength, 0, 3),
      textureScale: number('texture_scale', base.textureScale, 0.2, 5),
    );
  }

  /// Colour the fog builds up to: near white by day, deep blue by night.
  /// Written as "#RRGGBB" in the data.
  final Color tint;

  /// How much of the photo the thickest fog hides, 0 (none) to 1 (all).
  final double density;

  /// How cloudy the fog is, 0 (an even sheet) to 1 (drifting patches).
  final double patchiness;

  /// Where the glass is steamed: -1 (one patch in the middle, like a breath)
  /// through 0 (everywhere) to 1 (from the sides inwards, like ice).
  final double gather;

  /// How far out of focus the photo goes in thick fog, as a part of its
  /// shortest side: 0.005 is soft, 0.02 is shower glass, 0.05 is only colours.
  final double blur;

  /// Light behind the glass, -1 (black) to 1 (white). 0 keeps the photo's own.
  final double brightness;

  /// Colour behind the glass, 0 (grey) to 1 (as in the photo) and above.
  final double saturation;

  /// Relief of the water in the texture, 0 (flat) to about 2 (heavy beads).
  final double textureStrength;

  /// Size of the water in the texture, where 1 spans the photo once.
  final double textureScale;

  Map<String, dynamic> toJson() => {
    'tint': '#${tint.toARGB32().toRadixString(16).substring(2)}',
    'density': density,
    'patchiness': patchiness,
    'gather': gather,
    'blur': blur,
    'brightness': brightness,
    'saturation': saturation,
    'texture_strength': textureStrength,
    'texture_scale': textureScale,
  };
}

Color? _colorFrom(Object? value) {
  if (value is! String || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(value)) {
    return null;
  }
  return Color(0xFF000000 | int.parse(value.substring(1), radix: 16));
}
