import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/resources.dart';
import 'package:steamy_draw/utils/images.dart';

/// Chooses the kind of steam and how thick it is.
class SteamPanel extends StatelessWidget {
  const SteamPanel({
    super.key,
    required this.glass,
    required this.steams,
    required this.onSelected,
  });

  final GlassController glass;
  final List<Steam> steams;
  final ValueChanged<Steam> onSelected;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: glass,
      builder: (context, _) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 64,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: steams.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, i) => _SteamThumb(
                steam: steams[i],
                selected: steams[i].slug == glass.look?.slug,
                onTap: () => onSelected(steams[i]),
              ),
            ),
          ),
          Row(
            children: [
              const SizedBox(width: 12),
              const Icon(Icons.water_drop_outlined, size: 20),
              Expanded(
                child: Slider(
                  value: glass.fog,
                  semanticFormatterCallback: (v) =>
                      '${AppTexts.fog} ${(v * 100).round()}',
                  onChanged: (value) => glass.fog = value,
                ),
              ),
              const Icon(Icons.water_drop, size: 20),
              const SizedBox(width: 12),
            ],
          ),
        ],
      ),
    );
  }
}

class _SteamThumb extends StatelessWidget {
  const _SteamThumb({
    required this.steam,
    required this.selected,
    required this.onTap,
  });

  final Steam steam;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: steam.slug,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 64,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              width: 3,
              color: selected ? AppColors.secondary : Colors.transparent,
            ),
            image: DecorationImage(
              image: imageProviderFor(steam.thumbnail),
              fit: BoxFit.cover,
            ),
          ),
        ),
      ),
    );
  }
}
