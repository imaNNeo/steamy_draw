import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/resources.dart';

/// A slider from 0 to 1, with its name in front where there is room.
class LabelledSlider extends StatelessWidget {
  const LabelledSlider({
    super.key,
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
