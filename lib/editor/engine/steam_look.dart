import 'dart:ui' as ui;

import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/utils/images.dart';

/// How the steam on the glass looks, with its texture decoded and ready.
class SteamLook {
  const SteamLook({required this.slug, required this.texture});

  final String slug;
  final ui.Image texture;

  static Future<SteamLook> load(Steam steam, {required bool landscape}) async {
    return SteamLook(
      slug: steam.slug,
      texture: await loadUiImage(landscape ? steam.landscape : steam.portrait),
    );
  }

  void dispose() => texture.dispose();
}
