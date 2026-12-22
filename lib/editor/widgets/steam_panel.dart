import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/steam_previews.dart';
import 'package:steamy_draw/editor/widgets/steam_strip.dart';
import 'package:steamy_draw/resources.dart';

/// Chooses the kind of steam and how thick it is.
class SteamPanel extends StatelessWidget {
  const SteamPanel({
    super.key,
    required this.glass,
    required this.steams,
    required this.selected,
    required this.loading,
    required this.previews,
    required this.onSelected,
  });

  final GlassController glass;
  final List<Steam> steams;

  /// Slug of the steam in use.
  final String? selected;

  /// Slug of the steam that is on its way.
  final String? loading;
  final SteamPreviews previews;
  final ValueChanged<Steam> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SteamStrip(
          steams: steams,
          selected: selected,
          loading: loading,
          previews: previews,
          onSelected: onSelected,
        ),
        Row(
          children: [
            const SizedBox(width: 12),
            const Icon(Icons.water_drop_outlined, size: 20),
            Expanded(
              child: ListenableBuilder(
                listenable: glass,
                builder: (context, _) => Slider(
                  value: glass.fog,
                  semanticFormatterCallback: (v) =>
                      '${AppTexts.fog} ${(v * 100).round()}',
                  onChanged: (value) => glass.fog = value,
                ),
              ),
            ),
            const Icon(Icons.water_drop, size: 20),
            const SizedBox(width: 12),
          ],
        ),
      ],
    );
  }
}
