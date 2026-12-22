import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/data/entity/steam_style.dart';
import 'package:steamy_draw/editor/engine/steam_previews.dart';
import 'package:steamy_draw/editor/widgets/steam_strip.dart';
import 'package:steamy_draw/editor/widgets/steam_tile.dart';
import 'package:steamy_draw/resources.dart';

import 'helpers.dart';

void main() {
  final steams = [
    for (var i = 0; i < 12; i++)
      Steam(
        slug: 's$i',
        name: 'بخار $i',
        style: SteamStyle(tint: i.isEven ? Colors.white : Colors.indigo),
      ),
  ];

  late SteamPreviews previews;
  late List<String> chosen;

  Future<void> showStrip(
    WidgetTester tester, {
    List<Steam>? only,
    double width = 360,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = Size(width, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final photo = (await tester.runAsync(
      () => solidImage(400, 300, const Color(0xFF808080)),
    ))!;
    previews = SteamPreviews(photo);
    addTearDown(previews.dispose);
    chosen = [];
    var selected = 's0';
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemes.editor,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
            child: StatefulBuilder(
              builder: (context, setState) => Align(
                child: SteamStrip(
                  steams: only ?? steams,
                  selected: selected,
                  previews: previews,
                  onSelected: (steam) {
                    chosen.add(steam.slug);
                    setState(() => selected = steam.slug);
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Lets the previews be drawn, which takes both real time and frames.
  Future<void> draw(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Finder tile(String slug) => find.byKey(ValueKey(slug));

  RawImage picture(WidgetTester tester, String slug) => tester.widget<RawImage>(
    find.descendant(of: tile(slug), matching: find.byType(RawImage)),
  );

  testWidgets('names come first, live previews follow', (tester) async {
    await showStrip(tester);
    expect(find.text('بخار 0'), findsOneWidget);
    expect(picture(tester, 's0').image, isNull);
    await draw(tester);
    final (light, dark) = (await tester.runAsync(() async {
      return (
        await pixelAt(picture(tester, 's0').image!, 88, 88),
        await pixelAt(picture(tester, 's1').image!, 88, 88),
      );
    }))!;
    expect(light.r, greaterThan(dark.r + 0.2));
  });

  testWidgets('a preview is made once and only when needed', (tester) async {
    await showStrip(tester);
    await draw(tester);
    expect(tile('s11'), findsNothing);
    final first = await previews.of(steams.first);
    await tester.drag(find.byType(ListView), const Offset(2000, 0));
    await draw(tester);
    expect(tile('s11'), findsOneWidget);
    expect(picture(tester, 's11').image, isNotNull);
    await tester.drag(find.byType(ListView), const Offset(-2000, 0));
    await draw(tester);
    expect(picture(tester, 's0').image, same(first));
  });

  testWidgets('tapping selects and says so', (tester) async {
    await showStrip(tester);
    final semantics = tester.ensureSemantics();
    await tester.tap(tile('s2'));
    await tester.pumpAndSettle();
    expect(chosen, ['s2']);
    expect(
      tester.getSemantics(find.bySemanticsLabel('بخار 2')),
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('بخار 1')),
      isSemantics(isButton: true, isSelected: false),
    );
    semantics.dispose();
  });

  testWidgets('a cut off tile shows that there is more', (tester) async {
    for (final width in [280.0, 300.0, 320.0, 360.0, 412.0, 640.0]) {
      await showStrip(tester, width: width);
      // Right to left: the row runs out at the left.
      final cut = [
        for (final e in find.byType(SteamTile).evaluate())
          tester.getRect(find.byWidget(e.widget)),
      ].where((r) => r.left < 0 && r.right > 0);
      expect(cut.single.right, closeTo(cut.single.width / 2, 1));
      expect(cut.single.width, greaterThanOrEqualTo(48));
      expect(cut.single.height, inInclusiveRange(48, 80));
    }
  });

  testWidgets('large system text still fits', (tester) async {
    await showStrip(tester, width: 280, textScale: 3);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(SteamStrip)).height, lessThan(90));
  });

  testWidgets('a texture that does not load marks only its own tile', (
    tester,
  ) async {
    await showStrip(
      tester,
      only: [
        const Steam(
          slug: 'gone',
          name: 'گم',
          portrait: 'x.jpg',
          landscape: 'x',
        ),
        steams[1],
      ],
    );
    await draw(tester);
    expect(
      find.descendant(of: tile('gone'), matching: find.byIcon(Icons.cloud_off)),
      findsOneWidget,
    );
    expect(picture(tester, 's1').image, isNotNull);
  });
}
