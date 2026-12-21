import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:steamy_draw/data/datasource/local/bundled_data_source.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every bundled image exists', () async {
    final data = await BundledDataSource().getAppData();
    final paths = [
      for (final b in data.defaultBackgrounds) ...[b.image, b.thumbnail],
      for (final s in data.steams) ...[s.landscape, s.portrait, s.thumbnail],
    ];
    for (final path in paths) {
      expect(File(path).existsSync(), isTrue, reason: path);
    }
  });

  test('server content adds to the bundle without replacing it', () async {
    final bundled = await BundledDataSource().getAppData();
    final remote = AppDataEntity.fromJson({
      'default_backgrounds': [
        {'slug': 'beach', 'name': 'x', 'image': 'a.jpg', 'thumbnail': 'a.png'},
        {'slug': 'new', 'name': 'x', 'image': 'b.jpg', 'thumbnail': 'b.png'},
      ],
      'steams': <Map<String, dynamic>>[],
      'config': {'instagram_id': 'i'},
      'expires_after': 1,
    }, imageBaseUrl: 'https://host');
    final merged = bundled.mergedWith(remote);
    expect(
      merged.defaultBackgrounds.length,
      bundled.defaultBackgrounds.length + 1,
    );
    expect(merged.defaultBackgrounds.last.image, 'https://host/b.jpg');
  });
}
