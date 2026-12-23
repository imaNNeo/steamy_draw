import 'dart:ui' as ui;

import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/data/entity/steam_style.dart';
import 'package:steamy_draw/utils/images.dart';

export 'package:steamy_draw/data/entity/steam_style.dart';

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

  static const _patience = Duration(seconds: 15);

  /// With [textureSize] the texture is decoded no taller than that.
  static Future<SteamLook> load(
    Steam steam, {
    required bool landscape,
    int? textureSize,
  }) async {
    final texture = landscape ? steam.landscape : steam.portrait;
    return SteamLook(
      slug: steam.slug,
      texture: texture == null
          ? null
          : await loadUiImage(
              texture,
              maxHeight: textureSize,
              timeout: _patience,
            ),
      style: steam.style,
    );
  }

  /// The same look for another owner.
  SteamLook clone() =>
      SteamLook(slug: slug, texture: texture?.clone(), style: style);

  void dispose() => texture?.dispose();
}
