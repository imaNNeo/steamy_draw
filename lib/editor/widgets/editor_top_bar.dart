import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/widgets/floating_styles.dart';
import 'package:steamy_draw/resources.dart';

/// Back, undo, redo, start over and done, floating over the photo.
class EditorTopBar extends StatelessWidget {
  const EditorTopBar({super.key, required this.glass, required this.onDone});

  final GlassController glass;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    // Large system letters may not push the buttons off a narrow phone.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: LayoutBuilder(
        builder: (context, constraints) => _bar(constraints.maxWidth < 290),
      ),
    );
  }

  Widget _bar(bool narrow) {
    final step = IconButton.styleFrom(
      foregroundColor: Colors.white,
      minimumSize: Size(narrow ? 38 : 48, 48),
      padding: EdgeInsets.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        BackButton(style: FloatingStyles.round),
        Material(
          color: AppColors.ink,
          shape: const StadiumBorder(),
          child: ListenableBuilder(
            listenable: glass,
            builder: (context, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: AppTexts.undo,
                  style: step,
                  icon: const Icon(Icons.undo),
                  onPressed: glass.canUndo ? glass.undo : null,
                ),
                IconButton(
                  tooltip: AppTexts.redo,
                  style: step,
                  icon: const Icon(Icons.redo),
                  onPressed: glass.canRedo ? glass.redo : null,
                ),
                IconButton(
                  tooltip: AppTexts.startOver,
                  style: step,
                  icon: const Icon(Icons.refresh),
                  onPressed: glass.marks.isNotEmpty ? glass.clear : null,
                ),
              ],
            ),
          ),
        ),
        Flexible(
          child: FilledButton(
            style: narrow
                ? FloatingStyles.done.copyWith(
                    padding: const WidgetStatePropertyAll(
                      EdgeInsets.symmetric(horizontal: 10),
                    ),
                  )
                : FloatingStyles.done,
            onPressed: onDone,
            child: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(AppTexts.done),
            ),
          ),
        ),
      ],
    );
  }
}
