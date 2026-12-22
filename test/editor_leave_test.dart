import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:steamy_draw/editor/editor_page.dart';
import 'package:steamy_draw/editor/engine/glass_shaders.dart';
import 'package:steamy_draw/editor/widgets/glass_canvas.dart';
import 'package:steamy_draw/resources.dart';

import 'helpers.dart';

void main() {
  setUpAll(GlassShaders.load);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> openEditor(WidgetTester tester) async {
    final photo = await tester.runAsync(
      () => solidImage(400, 300, const Color(0xFF336699)),
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fa'),
        supportedLocales: const [Locale('fa')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => EditorPage(photo: photo!),
              ),
            ),
            child: const Text('home'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('home'));
    await settle(tester);
  }

  /// Waits until the textures that never decode here are given up on.
  Future<void> giveUpLoading(WidgetTester tester) =>
      tester.pump(const Duration(seconds: 20));

  Future<void> systemBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await settle(tester);
  }

  testWidgets('leaves at once with nothing drawn', (tester) async {
    await openEditor(tester);
    await systemBack(tester);
    expect(find.byType(EditorPage), findsNothing);
    await giveUpLoading(tester);
  });

  testWidgets('leaves at once after starting over', (tester) async {
    await openEditor(tester);
    await tester.drag(find.byType(GlassCanvas), const Offset(60, 20));
    await settle(tester);
    await openSettings(tester);
    await tester.tap(find.byTooltip(AppTexts.pen));
    await settle(tester);
    await tester.tap(find.text(AppTexts.startOver));
    await settle(tester);
    await systemBack(tester);
    expect(find.byType(EditorPage), findsNothing);
    await giveUpLoading(tester);
  });

  testWidgets('asks before discarding a drawing', (tester) async {
    await openEditor(tester);
    await tester.drag(find.byType(GlassCanvas), const Offset(60, 20));
    await settle(tester);

    await systemBack(tester);
    expect(find.text(AppTexts.leaveDrawingTitle), findsOneWidget);
    await tester.tap(find.text(AppTexts.stay));
    await settle(tester);
    expect(find.byType(EditorPage), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await settle(tester);
    await tester.tap(find.text(AppTexts.discard));
    await settle(tester);
    expect(find.byType(EditorPage), findsNothing);
    await giveUpLoading(tester);
  });
}
