import 'dart:ui' as ui;

import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/utils/images.dart';

/// The character of a steam. Everything here is plain data, so a new steam is
/// a new set of numbers. The fog slider then goes from a hint to all of it.
class SteamStyle {
  const SteamStyle({
    this.tint = const ui.Color(0xFFE3E9EC),
    this.density = 0.86,
    this.patchiness = 0.5,
    this.blur = 0.024,
    this.brightness = 0,
    this.saturation = 1,
    this.textureStrength = 1,
    this.textureScale = 1,
  });

  /// Colour the fog builds up to: near white by day, deep blue by night.
  final ui.Color tint;

  /// How much of the photo the thickest fog hides, 0 (none) to 1 (all).
  final double density;

  /// How cloudy the fog is, 0 (an even sheet) to 1 (drifting patches).
  final double patchiness;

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
}

/// The steams that ship with the app. Others get the default [SteamStyle].
const _styles = {
  'steam1': SteamStyle(
    tint: ui.Color(0xFFCDE3EA),
    density: 0.84,
    textureStrength: 1.3,
  ),
  'steam2': SteamStyle(
    tint: ui.Color(0xFFD3DDED),
    density: 0.78,
    patchiness: 0.35,
    blur: 0.018,
    textureStrength: 1,
  ),
  'steam3': SteamStyle(
    tint: ui.Color(0xFFD6D8D9),
    density: 0.66,
    patchiness: 0.6,
    blur: 0.03,
    saturation: 0.8,
    textureStrength: 1.2,
  ),
};

/// How the steam on the glass looks, with its texture decoded and ready.
class SteamLook {
  const SteamLook({
    required this.slug,
    this.texture,
    this.style = const SteamStyle(),
  });

  final String slug;

  /// A photo of wet glass. Only its relief is used, never its colour or its
  /// large light and dark areas. Null is fog without visible water.
  final ui.Image? texture;

  final SteamStyle style;

  static Future<SteamLook> load(Steam steam, {required bool landscape}) async {
    return SteamLook(
      slug: steam.slug,
      texture: await loadUiImage(landscape ? steam.landscape : steam.portrait),
      style: _styles[steam.slug] ?? const SteamStyle(),
    );
  }

  void dispose() => texture?.dispose();
}
