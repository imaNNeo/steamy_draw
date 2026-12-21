import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/resources.dart';

/// Undo, redo, start over and finger size.
class EditorToolbar extends StatelessWidget {
  const EditorToolbar({super.key, required this.glass});

  final GlassController glass;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: glass,
      builder: (context, _) => Row(
        children: [
          IconButton(
            tooltip: AppTexts.undo,
            icon: const Icon(Icons.undo),
            onPressed: glass.canUndo ? glass.undo : null,
          ),
          IconButton(
            tooltip: AppTexts.redo,
            icon: const Icon(Icons.redo),
            onPressed: glass.canRedo ? glass.redo : null,
          ),
          IconButton(
            tooltip: AppTexts.startOver,
            icon: const Icon(Icons.refresh),
            onPressed: glass.canUndo ? glass.clear : null,
          ),
          const SizedBox(width: 8),
          const Icon(Icons.brush, size: 20),
          Expanded(
            child: Slider(
              value: glass.brushSize,
              semanticFormatterCallback: (v) =>
                  '${AppTexts.brushSize} ${(v * 100).round()}',
              onChanged: (value) => glass.brushSize = value,
            ),
          ),
        ],
      ),
    );
  }
}
