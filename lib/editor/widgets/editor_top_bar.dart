import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/widgets/floating_styles.dart';
import 'package:steamy_draw/resources.dart';

/// Back, undo, redo and done, floating over the photo.
class EditorTopBar extends StatelessWidget {
  const EditorTopBar({super.key, required this.glass, required this.onDone});

  final GlassController glass;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    // Large system letters may not push the buttons off a narrow phone.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Row(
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
                    icon: const Icon(Icons.undo),
                    color: Colors.white,
                    onPressed: glass.canUndo ? glass.undo : null,
                  ),
                  IconButton(
                    tooltip: AppTexts.redo,
                    icon: const Icon(Icons.redo),
                    color: Colors.white,
                    onPressed: glass.canRedo ? glass.redo : null,
                  ),
                ],
              ),
            ),
          ),
          FilledButton(
            style: FloatingStyles.done,
            onPressed: onDone,
            child: const Text(AppTexts.done),
          ),
        ],
      ),
    );
  }
}
