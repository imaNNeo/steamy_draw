import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/editor/engine/steam_previews.dart';
import 'package:steamy_draw/editor/widgets/scroll_edge_fade.dart';
import 'package:steamy_draw/editor/widgets/steam_tile.dart';

const _padding = 8.0;
const _tileWidth = 66.0;

/// All steams in a row that scrolls sideways.
class SteamStrip extends StatefulWidget {
  const SteamStrip({
    super.key,
    required this.steams,
    this.newOnes = const {},
    required this.selected,
    required this.loading,
    required this.previews,
    required this.onSelected,
  });

  final List<Steam> steams;

  /// The slugs of those that get a badge.
  final Set<String> newOnes;
  final String? selected;
  final String? loading;
  final SteamPreviews previews;
  final ValueChanged<Steam> onSelected;

  @override
  State<SteamStrip> createState() => _SteamStripState();
}

class _SteamStripState extends State<SteamStrip> {
  ScrollController? _scroll;
  double? _width;

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  /// Wide enough to leave half a tile showing at the end, as a sign that there
  /// is more.
  double _tileExtent(double width) {
    if (widget.steams.length * _tileWidth + 2 * _padding <= width) {
      return _tileWidth;
    }
    final whole = max(1, ((width - _padding) / _tileWidth - 0.5).floor());
    return (width - _padding) / (whole + 0.5);
  }

  /// Scrolls to the selected tile when the strip is new or gets another width,
  /// as when the phone is turned.
  ScrollController _scrollFor(double width, double tileExtent) {
    final scroll = _scroll;
    if (scroll != null && width == _width) return scroll;
    _width = width;
    final selected = widget.steams.indexWhere((s) => s.slug == widget.selected);
    final middle = _padding + (selected + 0.5) * tileExtent;
    final length = 2 * _padding + widget.steams.length * tileExtent;
    final offset = max(0.0, min(middle - width / 2, length - width));
    if (scroll == null) {
      return _scroll = ScrollController(initialScrollOffset: offset);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && scroll.hasClients) scroll.jumpTo(offset);
    });
    return scroll;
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
            builder: (context, constraints) {
              final extent = _tileExtent(constraints.maxWidth);
              return ScrollEdgeFade(
                child: ListView.builder(
                  controller: _scrollFor(constraints.maxWidth, extent),
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: _padding),
                  itemExtent: extent,
                  itemCount: widget.steams.length,
                  itemBuilder: (context, i) => SteamTile(
                    key: ValueKey(widget.steams[i].slug),
                    steam: widget.steams[i],
                    isNew: widget.newOnes.contains(widget.steams[i].slug),
                    selected: widget.steams[i].slug == widget.selected,
                    loading: widget.steams[i].slug == widget.loading,
                    previews: widget.previews,
                    onTap: () => widget.onSelected(widget.steams[i]),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
