import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/widgets/glass_canvas.dart';
import 'package:steamy_draw/resources.dart';

import 'helpers.dart';

void main() {
  late GlassController glass;

  Future<void> show(WidgetTester tester) async {
    final photo = await tester.runAsync(
      () => solidImage(400, 300, const Color(0xFFFF0000)),
    );
    glass = GlassController(photo: photo!);
    await tester.pumpWidget(MaterialApp(home: GlassCanvas(glass: glass)));
  }

  Finder fitButton() => find.byTooltip(AppTexts.showWholePhoto);

  testWidgets('two fingers zoom without drawing', (tester) async {
    await show(tester);
    final fitted = glass.viewScale;
    final a = await tester.startGesture(const Offset(380, 300));
    await a.moveBy(const Offset(-4, 0));
    expect(glass.marks, hasLength(1));
    final b = await tester.startGesture(const Offset(420, 300));
    expect(glass.marks, isEmpty);
    await a.moveBy(const Offset(-40, 0));
    await b.moveBy(const Offset(40, 0));
    await a.up();
    await b.moveBy(const Offset(50, 50));
    await b.up();
    await tester.pump();
    expect(glass.marks, isEmpty);
    expect(glass.canRedo, isFalse);
    expect(glass.viewScale, greaterThan(fitted * 2));

    await tester.tap(fitButton());
    await tester.pumpAndSettle();
    expect(glass.viewScale, fitted);
    expect(fitButton(), findsNothing);
    expect(glass.marks, isEmpty);
  });

  testWidgets('a hand resting late does not disturb a stroke', (tester) async {
    await show(tester);
    final a = await tester.startGesture(const Offset(200, 300));
    await a.moveBy(
      const Offset(60, 0),
      timeStamp: const Duration(milliseconds: 500),
    );
    final b = await tester.createGesture();
    await b.down(
      const Offset(600, 300),
      timeStamp: const Duration(milliseconds: 600),
    );
    await b.moveBy(const Offset(30, 0));
    await a.moveBy(const Offset(60, 0));
    await a.up();
    await b.up();
    await tester.pump();
    expect(glass.marks, hasLength(1));
    expect(fitButton(), findsNothing);
    glass.clear();
  });
}
