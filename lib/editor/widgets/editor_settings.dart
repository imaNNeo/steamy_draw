import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/widgets/floating_styles.dart';
import 'package:steamy_draw/editor/widgets/labelled_slider.dart';
import 'package:steamy_draw/resources.dart';

/// What is in the settings card: the size of the pen, and a button to write a
/// text. The photo and the steam were chosen before.
class EditorSettings extends StatelessWidget {
  const EditorSettings({super.key, required this.glass, required this.onWrite});

  final GlassController glass;
  final VoidCallback onWrite;

  /// The widest line, so that the card keeps its size.
  static const _widest = 60.0;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.4,
    child: LayoutBuilder(
      builder: (context, constraints) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // The button that hides the card floats here.
          const SizedBox.square(dimension: FloatingStyles.size),
          Expanded(
            child: ListenableBuilder(
              listenable: glass,
              builder: (context, _) => Row(
                children: [
                  if (constraints.maxWidth >= 290)
                    SizedBox.square(
                      dimension: _widest,
                      child: Center(child: _line()),
                    ),
                  Expanded(
                    child: LabelledSlider(
                      label: AppTexts.brushSize,
                      value: glass.brushSize,
                      onChanged: (value) => glass.brushSize = value,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Tooltip(
            message: AppTexts.writeText,
            child: FilledButton.tonal(
              style: FilledButton.styleFrom(
                fixedSize: const Size(56, FloatingStyles.size),
                padding: const EdgeInsets.all(4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              onPressed: onWrite,
              child: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.text_fields, size: 20),
                    Text(
                      AppTexts.text,
                      style: TextStyle(fontSize: 12, height: 1.5),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  /// A dot as wide as the line will be.
  Widget _line() => Container(
    width: glass.strokeWidth * glass.viewScale,
    height: glass.strokeWidth * glass.viewScale,
    decoration: const BoxDecoration(
      color: AppColors.accent,
      shape: BoxShape.circle,
    ),
  );
}
