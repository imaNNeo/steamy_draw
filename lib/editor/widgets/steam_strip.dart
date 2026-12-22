import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/editor/engine/steam_previews.dart';
import 'package:steamy_draw/editor/widgets/scroll_edge_fade.dart';
import 'package:steamy_draw/editor/widgets/steam_tile.dart';

/// All steams in a row that scrolls sideways.
class SteamStrip extends StatelessWidget {
  const SteamStrip({
    super.key,
    required this.steams,
    required this.selected,
    required this.previews,
    required this.onSelected,
  });

  static const _padding = 8.0;
  static const _tileWidth = 66.0;

  final List<Steam> steams;
  final String? selected;
  final SteamPreviews previews;
  final ValueChanged<Steam> onSelected;

  /// Wide enough to leave half a tile showing at the end, as a sign that there
  /// is more.
  double _tileExtent(double width) {
    if (steams.length * _tileWidth + 2 * _padding <= width) return _tileWidth;
    final whole = max(1, ((width - _padding) / _tileWidth - 0.5).floor());
    return (width - _padding) / (whole + 0.5);
  }

  @override
  Widget build(BuildContext context) {
    // Names get larger with the system font, but not so much as to push the
    // photo away.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.4,
      child: Builder(
        builder: (context) => SizedBox(
          height: SteamTile.heightIn(context),
          child: LayoutBuilder(
            builder: (context, constraints) => ScrollEdgeFade(
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: _padding),
                itemExtent: _tileExtent(constraints.maxWidth),
                itemCount: steams.length,
                itemBuilder: (context, i) => SteamTile(
                  key: ValueKey(steams[i].slug),
                  steam: steams[i],
                  selected: steams[i].slug == selected,
                  previews: previews,
                  onTap: () => onSelected(steams[i]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
