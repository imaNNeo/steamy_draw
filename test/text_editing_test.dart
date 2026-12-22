import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:steamy_draw/editor/editor_page.dart';
import 'package:steamy_draw/editor/engine/glass_shaders.dart';
import 'package:steamy_draw/editor/widgets/steam_strip.dart';
import 'package:steamy_draw/resources.dart';

import 'helpers.dart';

void main() {
  setUpAll(GlassShaders.load);
  setUpAll(loadHandwriting);
  setUp(() {
    // What an earlier test began to load never arrives in this one.
    rootBundle.clear();
    SharedPreferences.setMockInitialValues({});
    const sensors = 'dev.fluttercommunity.plus/sensors';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      ..setMockMethodCallHandler(
        const MethodChannel('$sensors/method'),
        (_) async => null,
      )
      ..setMockMethodCallHandler(
        const MethodChannel('$sensors/accelerometer'),
        (_) async => null,
      );
  });

  /// Lets both animations and picture work go on.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> openEditor(WidgetTester tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 640);
    addTearDown(tester.view.reset);
    final photo = await tester.runAsync(
      () => solidImage(300, 400, const Color(0xFF336699)),
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fa'),
        supportedLocales: const [Locale('fa')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: EditorPage(photo: photo!),
      ),
    );
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, String tooltip) async {
    await tester.tap(find.byTooltip(tooltip));
    await settle(tester);
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
  }

  Future<void> dismiss(WidgetTester tester) async {
    await tester.tapAt(const Offset(180, 80));
    await settle(tester);
    expect(find.byType(TextField), findsNothing);
  }

  String typed(WidgetTester tester) =>
      tester.widget<TextField>(find.byType(TextField)).controller!.text;

  testWidgets('typed text is kept until it is left on the glass', (
    tester,
  ) async {
    await openEditor(tester);
    await tap(tester, AppTexts.writeText);
    await type(tester, 'سلام 😍');
    await tap(tester, AppTexts.putOnGlass);

    await tap(tester, AppTexts.editText);
    expect(typed(tester), 'سلام 😍');
    await type(tester, 'سلام عزیزم');
    await dismiss(tester);
    await tap(tester, AppTexts.editText);
    expect(typed(tester), 'سلام عزیزم');
    await tap(tester, AppTexts.putOnGlass);

    await tap(tester, AppTexts.cancelText);
    await tap(tester, AppTexts.writeText);
    expect(typed(tester), 'سلام عزیزم');
    await tap(tester, AppTexts.putOnGlass);

    await tester.binding.handlePopRoute();
    await settle(tester);
    await tap(tester, AppTexts.writeText);
    expect(typed(tester), 'سلام عزیزم');
    await tap(tester, AppTexts.putOnGlass);

    await tap(tester, AppTexts.keepText);
    await tap(tester, AppTexts.writeText);
    expect(typed(tester), isEmpty);
  });

  testWidgets('emptying the field forgets the text', (tester) async {
    await openEditor(tester);
    await tap(tester, AppTexts.writeText);
    await type(tester, 'سلام');
    await type(tester, '');
    await dismiss(tester);
    await tap(tester, AppTexts.writeText);
    expect(typed(tester), isEmpty);
  });

  testWidgets('taps do not reach the page behind a closing sheet', (
    tester,
  ) async {
    await openEditor(tester);
    String? selected() =>
        tester.widget<SteamStrip>(find.byType(SteamStrip)).selected;
    final other = tester.getCenter(find.byType(SteamStrip));
    final before = selected();
    expect(before, isNotNull);

    await tap(tester, AppTexts.writeText);
    await type(tester, 'سلام');
    await tester.tap(find.byTooltip(AppTexts.putOnGlass));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(other);
    }
    await settle(tester);
    expect(selected(), before);
    expect(find.byTooltip(AppTexts.keepText), findsOneWidget);

    await tester.tapAt(other);
    await settle(tester);
    expect(selected(), isNot(before));
  });
}
