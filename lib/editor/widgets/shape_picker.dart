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
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
    child: Material(
      color: AppColors.panel,
      shape: const StadiumBorder(),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (final shape in ExportShape.values)
              Expanded(
                child: _ShapeOption(
                  label: _labels[shape]!,
                  aspectRatio: (shape.aspectRatio ?? photoSize.aspectRatio)
                      .clamp(0.5, 2),
                  selected: shape == selected,
                  onTap: () => onSelected(shape),
                ),
              ),
          ],
        ),
      ),
    ),
  );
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
    final color = selected ? AppColors.ink : AppColors.quiet;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: selected ? Colors.white : Colors.transparent,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                spacing: 8,
                children: [
                  SizedBox.square(
                    dimension: 20,
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: aspectRatio,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border.all(color: color, width: 2),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Text(
                    label,
                    style: TextStyle(color: color, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
