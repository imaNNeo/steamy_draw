import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/widgets/glass_canvas.dart';
import 'package:steamy_draw/editor/widgets/steam_tile.dart';
import 'package:steamy_draw/main.dart' as app;
import 'package:steamy_draw/resources.dart';

/// Walks through all pages on a device, upright and on its side. tool/tour.sh
/// takes a picture of the screen wherever this prints "SHOT".
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy =
      LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('all pages fit this device', (tester) async {
    Future<void> wait(int milliseconds) =>
        tester.pump(Duration(milliseconds: milliseconds));

    Future<void> shot(String name) async {
      debugPrint('SHOT $name');
      await wait(4000);
      expect(tester.takeException(), isNull, reason: name);
    }

    Future<void> tap(Finder finder, [int milliseconds = 1200]) async {
      expect(finder.hitTestable(), findsAtLeast(1), reason: '$finder');
      await tester.tap(finder.hitTestable().first);
      await wait(milliseconds);
    }

    Future<void> drawHeart() async {
      final area = tester.getRect(find.byType(GlassCanvas));
      final size = area.shortestSide * 0.22;
      Offset at(int i) {
        final t = i / 40 * 2 * pi;
        return area.center +
            Offset(
              size * pow(sin(t), 3),
              -size / 16 * (13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t)) -
                  size * 0.4,
            );
      }

      final finger = await tester.startGesture(at(0));
      for (var i = 1; i <= 40; i++) {
        await finger.moveTo(at(i));
        await wait(16);
      }
      await finger.up();
      await wait(2000);
    }

    app.main();
    await wait(6000);

    // Upright with powder snow, on its side with the wet kind.
    for (final (name, orientation, choice) in const [
      ('upright', DeviceOrientation.portraitUp, 1),
      ('side', DeviceOrientation.landscapeLeft, 2),
    ]) {
      await SystemChrome.setPreferredOrientations([orientation]);
      await wait(3000);
      await shot('$name-1-home');
      await tap(find.text(AppTexts.start), 3000);
      await tap(find.bySemanticsLabel(RegExp('${AppTexts.samplePhoto} Cafe')));
      await shot('$name-2-choose');
      await tap(find.byIcon(Icons.arrow_forward), 2000);
      final tile = find.byType(SteamTile).at(choice);
      // On a narrow card, it may be half a swipe away.
      await tester.ensureVisible(tile);
      await wait(500);
      await tap(tile, 2000);
      await shot('$name-2-steam');
      await tap(find.text(AppTexts.letsGo), 5000);
      await drawHeart();
      await shot('$name-3-draw');
      await tap(find.byTooltip(AppTexts.hideSettings));
      await shot('$name-4-closed');
      await tap(find.byTooltip(AppTexts.settings));
      await tap(find.byTooltip(AppTexts.writeText), 2000);
      await tester.enterText(find.byType(TextField), 'سلام');
      await wait(1000);
      await shot('$name-5-text');
      await tap(find.byTooltip(AppTexts.putOnGlass), 3000);
      await shot('$name-6-place');
      await tap(find.byTooltip(AppTexts.keepText), 2000);
      await tap(find.text(AppTexts.done), 6000);
      await shot('$name-7-save');
      await tap(find.text(AppTexts.home), 2000);
      await tap(find.text(AppTexts.discard), 6000);
    }
  }, semanticsEnabled: true);
}
