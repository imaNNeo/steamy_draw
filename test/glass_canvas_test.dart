import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_mark.dart';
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

  testWidgets('a stroke that the system breaks off stays', (tester) async {
    await show(tester);
    final finger = await tester.startGesture(const Offset(200, 300));
    await finger.moveBy(const Offset(50, 0));
    await finger.moveBy(const Offset(50, 0));
    await finger.cancel();
    expect(glass.marks, hasLength(1));
    expect(glass.activeStroke, isNull);
    expect(glass.canUndo, isTrue);
    glass.clear();
    await tester.pump();
  });

  testWidgets('going back from the edge draws nothing', (tester) async {
    await show(tester);
    final finger = await tester.startGesture(const Offset(2, 300));
    await finger.moveBy(const Offset(20, 1));
    await finger.cancel();
    await tester.pump();
    expect(glass.marks, isEmpty);
  });

  testWidgets('the line ends where the finger is lifted', (tester) async {
    await show(tester);
    final finger = await tester.startGesture(const Offset(200, 300));
    final from = glass.activeStroke!.points.first;
    await finger.moveBy(const Offset(100, 0));
    await finger.moveBy(const Offset(0.5, 0));
    await finger.moveBy(const Offset(0.5, 0));
    await finger.up();
    final end = glass.marks.single as StrokeMark;
    expect((end.points.last - from).dx * glass.viewScale, closeTo(101, 0.01));
    glass.clear();
    await tester.pump();
  });

  testWidgets('drawing goes on after the app was left with a finger down', (
    tester,
  ) async {
    await show(tester);
    final lost = await tester.startGesture(const Offset(200, 300));
    await lost.moveBy(const Offset(80, 0));
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    expect(glass.marks, hasLength(1));
    expect(glass.activeStroke, isNull);
    final next = await tester.startGesture(const Offset(200, 350), pointer: 77);
    await next.moveBy(const Offset(80, 0));
    await next.up();
    expect(glass.marks, hasLength(2));
    glass.clear();
    await tester.pump();
  });

  testWidgets('drawing leaves the buttons alone', (tester) async {
    await show(tester);
    var told = 0;
    final finger = await tester.startGesture(const Offset(200, 300));
    glass.addListener(() => told++);
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(const Offset(5, 1));
    }
    expect(told, 0);
    await finger.up();
    told = 0;
    glass.tick(1 / 60);
    expect(told, 0);
    glass.clear();
    await tester.pump();
  });
}
