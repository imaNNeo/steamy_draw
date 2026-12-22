import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/widgets/floating_styles.dart';
import 'package:steamy_draw/resources.dart';

enum SettingsTab { steam, pen }

/// What is in the settings card: the steam or the pen, with a row below to
/// choose between them and to write a text.
class EditorSettings extends StatelessWidget {
  const EditorSettings({
    super.key,
    required this.glass,
    required this.tab,
    required this.onTab,
    required this.onWrite,
    required this.steams,
  });

  final GlassController glass;
  final SettingsTab tab;
  final ValueChanged<SettingsTab> onTab;
  final VoidCallback onWrite;

  /// The strip to choose a steam from.
  final Widget steams;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.4,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Both are there, so the card keeps its height.
          Stack(
            alignment: Alignment.center,
            children: [
              for (final (its, child) in [
                (SettingsTab.steam, _steam()),
                (SettingsTab.pen, _pen()),
              ])
                Visibility(
                  visible: its == tab,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: child,
                ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            spacing: 4,
            children: [
              // The button that closes the card floats here.
              const SizedBox.square(dimension: FloatingStyles.size),
              _Choice(
                icon: Icons.waves,
                label: AppTexts.steam,
                selected: tab == SettingsTab.steam,
                onTap: () => onTab(SettingsTab.steam),
              ),
              _Choice(
                icon: Icons.brush,
                label: AppTexts.pen,
                selected: tab == SettingsTab.pen,
                onTap: () => onTab(SettingsTab.pen),
              ),
              _Choice(
                icon: Icons.text_fields,
                label: AppTexts.text,
                tooltip: AppTexts.writeText,
                onTap: onWrite,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _steam() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      steams,
      ListenableBuilder(
        listenable: glass,
        builder: (context, _) => _LabelledSlider(
          label: AppTexts.fog,
          value: glass.fog,
          onChanged: (value) => glass.fog = value,
        ),
      ),
    ],
  );

  Widget _pen() => ListenableBuilder(
    listenable: glass,
    builder: (context, _) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            SizedBox.square(
              dimension: 64,
              child: Center(
                child: Container(
                  // As wide as the line will be.
                  width: glass.strokeWidth * glass.viewScale,
                  height: glass.strokeWidth * glass.viewScale,
                  decoration: const BoxDecoration(
                    color: AppColors.accent,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
            FilledButton.tonalIcon(
              icon: const Icon(Icons.refresh),
              label: const Text(AppTexts.startOver),
              onPressed: glass.marks.isNotEmpty ? glass.clear : null,
            ),
          ],
        ),
        _LabelledSlider(
          label: AppTexts.brushSize,
          value: glass.brushSize,
          onChanged: (value) => glass.brushSize = value,
        ),
      ],
    ),
  );
}

class _LabelledSlider extends StatelessWidget {
  const _LabelledSlider({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Row(
      children: [
        // On the narrowest phones, the slider needs all the room.
        if (constraints.maxWidth >= 280) ...[
          const SizedBox(width: 8),
          ExcludeSemantics(
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, color: AppColors.quiet),
            ),
          ),
        ],
        Expanded(
          // The room beside the track is that of the overlay. It belongs to the
          // slider, unlike its padding, so all of the thumb can be touched.
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            ),
            child: SizedBox(
              height: 48,
              child: Slider(
                value: value,
                semanticFormatterCallback: (v) => '$label ${(v * 100).round()}',
                onChanged: onChanged,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.icon,
    required this.label,
    this.tooltip,
    this.selected = false,
    required this.onTap,
  });

  final IconData icon;
  final String label;

  /// Says more than [label], if that is needed.
  final String? tooltip;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.ink : AppColors.quiet;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: tooltip ?? label,
        excludeSemantics: true,
        onTap: onTap,
        child: Tooltip(
          message: tooltip ?? label,
          child: Material(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Container(
                height: FloatingStyles.size,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                alignment: Alignment.center,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    spacing: 6,
                    children: [
                      Icon(icon, size: 20, color: color),
                      Text(
                        label,
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
