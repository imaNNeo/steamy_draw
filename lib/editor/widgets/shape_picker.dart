import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/export_shape.dart';
import 'package:steamy_draw/resources.dart';

/// Chooses the outline of the saved picture.
class ShapePicker extends StatelessWidget {
  const ShapePicker({
    super.key,
    required this.photoSize,
    required this.selected,
    required this.onSelected,
  });

  final Size photoSize;
  final ExportShape selected;
  final ValueChanged<ExportShape> onSelected;

  static const _labels = {
    ExportShape.original: AppTexts.shapeOriginal,
    ExportShape.square: AppTexts.shapeSquare,
    ExportShape.story: AppTexts.shapeStory,
  };

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final shape in ExportShape.values)
            Flexible(
              child: _ShapeOption(
                label: _labels[shape]!,
                aspectRatio: (shape.aspectRatio ?? photoSize.aspectRatio).clamp(
                  0.5,
                  2,
                ),
                selected: shape == selected,
                onTap: () => onSelected(shape),
              ),
            ),
        ],
      ),
    );
  }
}

class _ShapeOption extends StatelessWidget {
  const _ShapeOption({
    required this.label,
    required this.aspectRatio,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final double aspectRatio;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.secondary : Colors.white70;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 92,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                SizedBox.square(
                  dimension: 32,
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: aspectRatio,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: selected ? color.withAlpha(0x33) : null,
                          border: Border.all(color: color, width: 2),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
                Text(label, maxLines: 1, style: TextStyle(color: color)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
