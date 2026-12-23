import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:steamy_draw/data/repository/app_repository.dart';
import 'package:steamy_draw/data/urls.dart';
import 'package:steamy_draw/presentation/pages/home/home_page.dart';
import 'package:steamy_draw/editor/engine/glass_shaders.dart';
import 'package:steamy_draw/editor/widgets/steam_strip.dart';
import 'package:steamy_draw/editor/widgets/steam_tile.dart';
import 'package:steamy_draw/resources.dart';

import 'helpers.dart';

void main() {
  setUpAll(GlassShaders.load);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // Its answers belong to the clock of the test that asked.
    rootBundle.clear();
  });

  /// Opens the choice of a steam with a plain one in use, one whose picture is missing
  /// and one whose picture never comes.
  Future<void> openSteams(WidgetTester tester) async {
    muteSensors(tester);
    final content = jsonEncode({
      'default_backgrounds': [
        {
          'slug': 'photo',
          'name': 'photo',
          'image': 'photo.png',
          'thumbnail': 'photo.png',
        },
      ],
      'steams': [
        {'slug': 'plain', 'name': 'plain'},
        {'slug': 'other', 'name': 'other'},
        {'slug': 'missing', 'name': 'missing', 'portrait': 'missing.jpg'},
        {'slug': 'hanging', 'name': 'hanging', 'portrait': 'hanging.jpg'},
      ],
    });
    // Upright, like the pictures of the steams.
    final photo = (await tester.runAsync(() async {
      final image = await solidImage(300, 400, const Color(0xFF336699));
      final bytes = await image.toByteData(format: ImageByteFormat.png);
      return bytes!.buffer.asUint8List();
    }))!;
    tester.binding.defaultBinaryMessenger.setMockMessageHandler(
      'flutter/assets',
      (message) async {
        final key = const StringCodec().decodeMessage(message)!;
        if (key == 'hanging.jpg') return Completer<ByteData>().future;
        final file = File('${Platform.environment['UNIT_TEST_ASSETS']}/$key');
        final bytes = key == Urls.appDataPath
            ? utf8.encode(content)
            : key == 'photo.png'
            ? photo
            : file.existsSync()
            ? file.readAsBytesSync()
            : null;
        return bytes == null ? null : ByteData.sublistView(bytes);
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fa'),
        supportedLocales: const [Locale('fa')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const HomePage(),
      ),
    );
    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        // Pictures only decode outside of the fake time of the test.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await settle();
    await tester.tap(find.text(AppTexts.start));
    await settle();
    await tester.tap(find.byIcon(Icons.arrow_forward));
    await settle();
  }

  Future<void> choose(WidgetTester tester, String slug) async {
    final tile = find.byKey(ValueKey(slug)), strip = find.byType(SteamStrip);
    await tester.drag(strip, const Offset(1000, 0));
    await tester.pump(const Duration(seconds: 1));
    await tester.dragUntilVisible(tile, strip, const Offset(-60, 0));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(tile);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  SteamStrip strip(WidgetTester tester) =>
      tester.widget(find.byType(SteamStrip));

  testWidgets('the old steam stays marked until the new one arrives', (
    tester,
  ) async {
    await openSteams(tester);
    expect(strip(tester).selected, 'plain');
    await choose(tester, 'hanging');
    expect(strip(tester).selected, 'plain');
    expect(strip(tester).loading, 'hanging');

    await tester.pump(const Duration(seconds: 15));
    await tester.pump();
    expect(strip(tester).selected, 'plain');
    expect(strip(tester).loading, isNull);
    expect(find.text(AppTexts.steamLoadFailed), findsOneWidget);
    expect(find.byIcon(Icons.cloud_off), findsWidgets);
  });

  testWidgets('a new one has a badge until it was on the glass', (
    tester,
  ) async {
    await openSteams(tester);
    expect(strip(tester).newOnes, containsAll(['other', 'snow-wet']));
    await choose(tester, 'missing');
    await choose(tester, 'other');
    expect(strip(tester).newOnes, isNot(contains('other')));
    // It never got there.
    expect(strip(tester).newOnes, contains('missing'));
    expect(await AppRepository().getTried(), {'other'});
    await tester.pump(const Duration(seconds: 20));
  });

  testWidgets('choosing something else gives up waiting', (tester) async {
    await openSteams(tester);
    for (final slug in ['plain', 'other']) {
      await choose(tester, 'hanging');
      await choose(tester, slug);
      expect(strip(tester).selected, slug);
      expect(strip(tester).loading, isNull);
    }
    await tester.pump(const Duration(seconds: 20));
    expect(find.text(AppTexts.steamLoadFailed), findsNothing);
  });

  testWidgets('failure messages do not queue up', (tester) async {
    await openSteams(tester);
    for (var i = 0; i < 4; i++) {
      await choose(tester, 'missing');
    }
    expect(find.text(AppTexts.steamLoadFailed), findsOneWidget);
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text(AppTexts.steamLoadFailed), findsNothing);
    await tester.pump(const Duration(seconds: 20));
  });

  testWidgets('turning the phone keeps the chosen steam in view', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(280, 640);
    await openSteams(tester);
    await tester.pump(const Duration(seconds: 20));
    await tester.drag(find.byType(SteamStrip), const Offset(300, 0));
    await tester.pump(const Duration(seconds: 1));
    await choose(tester, 'other');
    for (final size in const [Size(640, 280), Size(280, 640)]) {
      tester.view.physicalSize = size;
      await tester.pump();
      await tester.pump();
      final tile = tester.getRect(
        find.byWidgetPredicate((w) => w is SteamTile && w.selected),
      );
      final strip = tester.getRect(find.byType(SteamStrip));
      expect(tile.left, greaterThanOrEqualTo(strip.left));
      expect(tile.right, lessThanOrEqualTo(strip.right));
    }
    await tester.pump(const Duration(seconds: 20));
  });
}
