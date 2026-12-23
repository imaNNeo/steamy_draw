import 'package:steamy_draw/data/entity/steam_style.dart';
import 'package:steamy_draw/resources.dart';
import 'package:steamy_draw/snow/snow_kind.dart';

/// Content that can grow without an app release.
///
/// Image fields hold either an asset path (bundled content) or an absolute URL
/// (content that came from the server). Entries that this version cannot read are
/// left out, so that newer content never breaks an older app.
class AppDataEntity {
  final List<Background> defaultBackgrounds;
  final List<Steam> steams;
  final Config config;
  final int expiresAfter;

  const AppDataEntity({
    required this.defaultBackgrounds,
    required this.steams,
    required this.config,
    required this.expiresAfter,
  });

  /// Relative image paths are resolved against [imageBaseUrl] when it is given.
  factory AppDataEntity.fromJson(
    Map<String, dynamic> json, {
    String? imageBaseUrl,
  }) {
    return AppDataEntity(
      defaultBackgrounds: _readable(
        json['default_backgrounds'],
        (item) => Background.tryParse(item, imageBaseUrl),
        slugOf: (b) => b.slug,
      ),
      steams: _readable(
        json['steams'],
        (item) => Steam.tryParse(item, imageBaseUrl),
        slugOf: (s) => s.slug,
      ),
      config: Config.fromJson(json['config']),
      expiresAfter: switch (json['expires_after']) {
        final int milliseconds => milliseconds,
        _ => const Duration(days: 1).inMilliseconds,
      },
    );
  }

  Map<String, dynamic> toJson() => {
    'default_backgrounds': [for (final b in defaultBackgrounds) b.toJson()],
    'steams': [for (final s in steams) s.toJson()],
    'config': config.toJson(),
    'expires_after': expiresAfter,
  };

  /// All that can be on the glass. Snow comes second, so that it is in sight.
  List<Steam> get choices => [
    ...steams.take(1),
    for (final kind in SnowKind.values) Steam.ofSnow(kind),
    ...steams.skip(1),
  ];

  /// The steams of 2.0.1, the version that people know.
  static const _known = {'steam1', 'steam2', 'steam3'};

  /// The slugs of the [choices] that people don't know from the old app, and
  /// that are not among the [tried] ones.
  Set<String> newChoices({required Set<String> tried}) => {
    for (final choice in choices)
      if (!_known.contains(choice.slug) && !tried.contains(choice.slug))
        choice.slug,
  };

  /// This content plus whatever [extra] has under a slug we don't have yet.
  AppDataEntity mergedWith(AppDataEntity extra) {
    final backgroundSlugs = {for (final b in defaultBackgrounds) b.slug};
    final steamSlugs = {for (final s in steams) s.slug};
    return AppDataEntity(
      defaultBackgrounds: [
        ...defaultBackgrounds,
        ...extra.defaultBackgrounds.where(
          (b) => !backgroundSlugs.contains(b.slug),
        ),
      ],
      steams: [
        ...steams,
        ...extra.steams.where((s) => !steamSlugs.contains(s.slug)),
      ],
      config: extra.config,
      expiresAfter: extra.expiresAfter,
    );
  }
}

/// The entries of [list] that [tryParse] understands, one for each slug.
List<T> _readable<T>(
  Object? list,
  T? Function(Map<Object?, Object?> item) tryParse, {
  required String Function(T entry) slugOf,
}) {
  final slugs = <String>{};
  return [
    if (list is List)
      for (final item in list)
        if (item is Map)
          if (tryParse(item) case final entry? when slugs.add(slugOf(entry)))
            entry,
  ];
}

bool _isUrl(String path) =>
    path.startsWith('https://') || path.startsWith('http://');

String _resolve(String path, String? baseUrl) =>
    baseUrl == null || _isUrl(path) ? path : '$baseUrl/$path';

class Background {
  final String slug;
  final String name;
  final String image;
  final String thumbnail;

  const Background({
    required this.slug,
    required this.name,
    required this.image,
    required this.thumbnail,
  });

  static Background? tryParse(Map<Object?, Object?> json, [String? baseUrl]) =>
      switch (json) {
        {
          'slug': final String slug,
          'name': final String name,
          'image': final String image,
          'thumbnail': final String thumbnail,
        } =>
          Background(
            slug: slug,
            name: name,
            image: _resolve(image, baseUrl),
            thumbnail: _resolve(thumbnail, baseUrl),
          ),
        _ => null,
      };

  Map<String, dynamic> toJson() => {
    'slug': slug,
    'name': name,
    'image': image,
    'thumbnail': thumbnail,
  };
}

/// A kind of steam, or snow, to choose from.
class Steam {
  final String slug;

  /// In Persian, for the user.
  final String name;

  /// Pictures of the water on the glass, for wide and for tall photos. Null is
  /// fog without visible water.
  final String? landscape;
  final String? portrait;

  final SteamStyle style;

  /// Snow has nothing of the above, and is not part of the content that can
  /// grow: it is made in the app.
  final SnowKind? snow;

  const Steam({
    required this.slug,
    required this.name,
    this.landscape,
    this.portrait,
    this.style = const SteamStyle(),
  }) : snow = null;

  Steam.ofSnow(SnowKind kind)
    : slug = 'snow-${kind.name}',
      name = kind.title,
      landscape = null,
      portrait = null,
      style = const SteamStyle(),
      snow = kind;

  /// Only the slug has to be there. A single picture serves both ways round.
  static Steam? tryParse(Map<Object?, Object?> json, [String? baseUrl]) {
    final slug = json['slug'];
    if (slug is! String || slug.isEmpty) return null;
    final landscape = json['landscape'] ?? json['portrait'];
    final portrait = json['portrait'] ?? json['landscape'];
    if (landscape is! String? || portrait is! String?) return null;
    return Steam(
      slug: slug,
      name: switch (json['name']) {
        final String name when name.isNotEmpty => name,
        _ => AppTexts.steam,
      },
      landscape: landscape == null ? null : _resolve(landscape, baseUrl),
      portrait: portrait == null ? null : _resolve(portrait, baseUrl),
      style: SteamStyle.fromJson(json['style']),
    );
  }

  Map<String, dynamic> toJson() => {
    'slug': slug,
    'name': name,
    'landscape': ?landscape,
    'portrait': ?portrait,
    'style': style.toJson(),
  };
}

class Config {
  final String instagramId;

  const Config({required this.instagramId});

  factory Config.fromJson(Object? json) => Config(
    instagramId: switch (json) {
      {'instagram_id': final String id} => id,
      _ => '',
    },
  );

  Map<String, dynamic> toJson() => {'instagram_id': instagramId};
}
