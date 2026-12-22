import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:steamy_draw/data/urls.dart';
import 'package:steamy_draw/editor/editor_page.dart';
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

  /// Opens the editor with a plain steam in use, one whose picture is missing
  /// and one whose picture never comes.
  Future<void> openEditor(WidgetTester tester) async {
    final content = jsonEncode({
      'steams': [
        {'slug': 'plain', 'name': 'plain'},
        {'slug': 'other', 'name': 'other'},
        {'slug': 'missing', 'name': 'missing', 'portrait': 'missing.jpg'},
        {'slug': 'hanging', 'name': 'hanging', 'portrait': 'hanging.jpg'},
      ],
    });
    tester.binding.defaultBinaryMessenger.setMockMessageHandler(
      'flutter/assets',
      (message) async {
        final key = const StringCodec().decodeMessage(message)!;
        if (key == 'hanging.jpg') return Completer<ByteData>().future;
        final file = File('${Platform.environment['UNIT_TEST_ASSETS']}/$key');
        final bytes = key == Urls.appDataPath
            ? utf8.encode(content)
            : file.existsSync()
            ? file.readAsBytesSync()
            : null;
        return bytes == null ? null : ByteData.sublistView(bytes);
      },
    );
    final photo = await tester.runAsync(
      () => solidImage(400, 300, const Color(0xFF336699)),
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fa'),
        supportedLocales: const [Locale('fa')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: EditorPage(photo: photo!),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await openSettings(tester);
  }

  Future<void> choose(WidgetTester tester, String slug) async {
    await tester.tap(find.byKey(ValueKey(slug)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  SteamStrip strip(WidgetTester tester) =>
      tester.widget(find.byType(SteamStrip));

  testWidgets('the old steam stays marked until the new one arrives', (
    tester,
  ) async {
    await openEditor(tester);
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

  testWidgets('choosing something else gives up waiting', (tester) async {
    await openEditor(tester);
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
    await openEditor(tester);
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
    await openEditor(tester);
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
