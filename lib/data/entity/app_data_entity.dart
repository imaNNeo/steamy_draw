/// Content that can grow without an app release.
///
/// Image fields hold either an asset path (bundled content) or an absolute URL
/// (content that came from the server).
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
      defaultBackgrounds: [
        for (final item in json['default_backgrounds'] as List)
          Background.fromJson(item as Map<String, dynamic>, imageBaseUrl),
      ],
      steams: [
        for (final item in json['steams'] as List)
          Steam.fromJson(item as Map<String, dynamic>, imageBaseUrl),
      ],
      config: Config.fromJson(json['config'] as Map<String, dynamic>),
      expiresAfter: json['expires_after'] as int,
    );
  }

  Map<String, dynamic> toJson() => {
    'default_backgrounds': [for (final b in defaultBackgrounds) b.toJson()],
    'steams': [for (final s in steams) s.toJson()],
    'config': config.toJson(),
    'expires_after': expiresAfter,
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

String _resolve(String path, String? baseUrl) =>
    baseUrl == null || path.startsWith('http') ? path : '$baseUrl/$path';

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

  factory Background.fromJson(Map<String, dynamic> json, [String? baseUrl]) =>
      Background(
        slug: json['slug'] as String,
        name: json['name'] as String,
        image: _resolve(json['image'] as String, baseUrl),
        thumbnail: _resolve(json['thumbnail'] as String, baseUrl),
      );

  Map<String, dynamic> toJson() => {
    'slug': slug,
    'name': name,
    'image': image,
    'thumbnail': thumbnail,
  };
}

class Steam {
  final String slug;
  final String landscape;
  final String portrait;
  final String thumbnail;

  const Steam({
    required this.slug,
    required this.landscape,
    required this.portrait,
    required this.thumbnail,
  });

  factory Steam.fromJson(Map<String, dynamic> json, [String? baseUrl]) => Steam(
    slug: json['slug'] as String,
    landscape: _resolve(json['landscape'] as String, baseUrl),
    portrait: _resolve(json['portrait'] as String, baseUrl),
    thumbnail: _resolve(json['thumbnail'] as String, baseUrl),
  );

  Map<String, dynamic> toJson() => {
    'slug': slug,
    'landscape': landscape,
    'portrait': portrait,
    'thumbnail': thumbnail,
  };
}

class Config {
  final String instagramId;

  const Config({required this.instagramId});

  factory Config.fromJson(Map<String, dynamic> json) =>
      Config(instagramId: json['instagram_id'] as String);

  Map<String, dynamic> toJson() => {'instagram_id': instagramId};
}
