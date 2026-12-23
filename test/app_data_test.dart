import 'dart:convert';
import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:steamy_draw/data/datasource/local/bundled_data_source.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/data/entity/steam_style.dart';
import 'package:steamy_draw/data/repository/app_repository.dart';
import 'package:steamy_draw/resources.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  AppDataEntity parse(Object? steams, {String? base}) =>
      AppDataEntity.fromJson({'steams': steams}, imageBaseUrl: base);

  Steam steam(Map<String, Object?> json) => parse([json]).steams.single;

  test('every bundled image exists', () async {
    final data = await BundledDataSource().getAppData();
    final paths = [
      for (final b in data.defaultBackgrounds) ...[b.image, b.thumbnail],
      for (final s in data.steams) ...[?s.landscape, ?s.portrait],
    ];
    for (final path in paths) {
      expect(File(path).existsSync(), isTrue, reason: path);
    }
  });

  test('bundled steams have their own names and readable styles', () async {
    final data = await BundledDataSource().getAppData();
    final raw =
        (jsonDecode(File('statics/app_data.json').readAsStringSync())
                as Map)['steams']
            as List;
    expect(data.steams.length, raw.length);
    expect(data.steams.length, inInclusiveRange(10, 12));
    expect({for (final s in data.steams) s.name}.length, data.steams.length);
    expect([for (final s in data.steams) s.name], isNot(contains('بخار')));
    for (final (i, s) in data.steams.indexed) {
      final style = s.style.toJson();
      final written = (raw[i] as Map)['style'] as Map;
      written.forEach((key, value) {
        final read = style[key];
        expect(
          read is String ? read.toUpperCase() : read,
          value,
          reason: '${s.slug} $key',
        );
      });
    }
  });

  test('server content adds to the bundle without replacing it', () async {
    final bundled = await BundledDataSource().getAppData();
    final remote = AppDataEntity.fromJson({
      'default_backgrounds': [
        {'slug': 'beach', 'name': 'x', 'image': 'a.jpg', 'thumbnail': 'a.png'},
        {'slug': 'new', 'name': 'x', 'image': 'b.jpg', 'thumbnail': 'b.png'},
      ],
      'steams': [
        {'slug': 'steam1', 'name': 'x'},
        {'slug': 'aurora', 'name': 'شفق', 'portrait': 'c.jpg'},
      ],
      'config': {'instagram_id': 'i'},
      'expires_after': 1,
    }, imageBaseUrl: 'https://host');
    final merged = bundled.mergedWith(remote);
    expect(
      merged.defaultBackgrounds.length,
      bundled.defaultBackgrounds.length + 1,
    );
    expect(merged.defaultBackgrounds.last.image, 'https://host/b.jpg');
    expect(merged.steams.length, bundled.steams.length + 1);
    expect(merged.steams.first.name, bundled.steams.first.name);
    expect(merged.steams.last.name, 'شفق');
    expect(merged.steams.last.landscape, 'https://host/c.jpg');
  });

  test('a steam needs no more than a slug', () {
    final s = steam({'slug': 'new'});
    expect(s.name, AppTexts.steam);
    expect(s.landscape, isNull);
    expect(s.portrait, isNull);
    expect(s.style.toJson(), const SteamStyle().toJson());
  });

  test('one texture serves both orientations', () {
    expect(steam({'slug': 'a', 'landscape': 'l.jpg'}).portrait, 'l.jpg');
    expect(steam({'slug': 'a', 'portrait': 'p.jpg'}).landscape, 'p.jpg');
  });

  test('image paths resolve against the server, full addresses stay', () {
    final s = parse([
      {'slug': 'a', 'landscape': 'https://cdn/l.jpg', 'portrait': 'p.jpg'},
    ], base: 'https://host').steams.single;
    expect(s.landscape, 'https://cdn/l.jpg');
    expect(s.portrait, 'https://host/p.jpg');
  });

  test('missing, wrong and extreme style values become drawable', () {
    final style = steam({
      'slug': 'a',
      'style': {
        'tint': 'orange',
        'density': 9,
        'blur': -3,
        'patchiness': 'much',
        'gather': 0.5,
        'texture_scale': 0,
        'sparkle': true,
      },
    }).style;
    const base = SteamStyle();
    expect(style.tint, base.tint);
    expect(style.density, 1);
    expect(style.blur, 0);
    expect(style.patchiness, base.patchiness);
    expect(style.gather, 0.5);
    expect(style.textureScale, greaterThan(0));
    expect(style.saturation, base.saturation);
    expect(steam({'slug': 'a', 'style': 'x'}).style.density, base.density);
  });

  test('unreadable entries are skipped, the rest stays', () {
    final data = parse([
      null,
      'steam',
      7,
      <String, Object?>{},
      {'slug': 5},
      {'slug': ''},
      {'slug': 'bad', 'portrait': 5},
      {'slug': 'good', 'name': 'خوب'},
      {'slug': 'good', 'name': 'again'},
    ]);
    expect([for (final s in data.steams) s.name], ['خوب']);
    expect(parse('nonsense').steams, isEmpty);
    expect(parse(null).defaultBackgrounds, isEmpty);
  });

  test('a cached copy keeps everything', () {
    final data = parse([
      {
        'slug': 'a',
        'name': 'الف',
        'portrait': 'p.jpg',
        'style': {'tint': '#0a0b0C', 'gather': -1, 'blur': 0.01},
      },
      {'slug': 'plain', 'name': 'ساده'},
    ], base: 'https://host');
    final json = jsonEncode(data.toJson());
    final copy = AppDataEntity.fromJson(
      jsonDecode(json) as Map<String, dynamic>,
    );
    expect(jsonEncode(copy.toJson()), json);
    expect(copy.steams.first.style.tint, const Color(0xFF0A0B0C));
    expect(copy.steams.last.portrait, isNull);
  });

  test('an old or broken cache leaves the bundled steams alone', () async {
    final bundled = await BundledDataSource().getAppData();
    for (final cached in [
      jsonEncode({
        'default_backgrounds': <Object>[],
        'steams': [
          {
            'slug': 'steam1',
            'landscape': 'https://host/l.jpg',
            'portrait': 'https://host/p.jpg',
            'thumbnail': 'https://host/t.png',
          },
        ],
        'config': {'instagram_id': 'steamy_draw'},
        'expires_after': 86400000,
      }),
      '{"steams": {"a": 1}, "config": 3}',
      '[1, 2]',
      '{broken',
    ]) {
      SharedPreferences.setMockInitialValues({'app_data_v3': cached});
      final data = await AppRepository().getAppData();
      expect(
        [for (final s in data.steams) s.name],
        [for (final s in bundled.steams) s.name],
        reason: cached,
      );
    }
  });

  test('all but the steams of the old app are new until tried', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final appData = await BundledDataSource().getAppData();
    final fresh = appData.newChoices(tried: {'snow-icy', 'frost'});
    expect(fresh, containsAll(['snow-powder', 'snow-wet', 'breath']));
    expect(
      fresh.intersection({'steam1', 'steam2', 'steam3', 'snow-icy', 'frost'}),
      isEmpty,
    );
  });
}
