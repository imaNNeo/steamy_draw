import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/widgets/placing_bar.dart';
import 'package:steamy_draw/resources.dart';

/// Undo, redo, start over, typed text and finger size.
class EditorToolbar extends StatelessWidget {
  const EditorToolbar({
    super.key,
    required this.glass,
    required this.onWrite,
    required this.onKeepText,
  });

  final GlassController glass;

  /// Asks for a text to put on the glass, or for changes to the one that is
  /// being placed.
  final VoidCallback onWrite;

  /// Leaves the text that is being placed where it is.
  final VoidCallback onKeepText;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Side by side, the slider would be too short to set.
        final stacked = constraints.maxWidth < 360;
        return ListenableBuilder(
          listenable: glass,
          // One height for all, so that the photo above never moves.
          builder: (context, _) => SizedBox(
            height: stacked ? 96 : 48,
            child: glass.textDraft != null
                ? PlacingBar(glass: glass, onEdit: onWrite, onKeep: onKeepText)
                : stacked
                ? Column(children: [_buttons(), _fingerSize()])
                : Row(
                    children: [
                      _buttons(),
                      const SizedBox(width: 8),
                      Expanded(child: _fingerSize()),
                    ],
                  ),
          ),
        );
      },
    );
  }

  Widget _buttons() => Row(
    mainAxisSize: MainAxisSize.min,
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
        onPressed: glass.marks.isNotEmpty ? glass.clear : null,
      ),
      IconButton(
        tooltip: AppTexts.writeText,
        icon: const Icon(Icons.text_fields),
        onPressed: onWrite,
      ),
    ],
  );

  Widget _fingerSize() => Row(
    children: [
      const SizedBox(width: 12),
      const Icon(Icons.brush, size: 20),
      Expanded(
        // The room beside the track is that of the overlay. It belongs to the
        // slider, unlike its padding, so all of the thumb can be touched.
        child: SliderTheme(
          data: const SliderThemeData(
            overlayShape: RoundSliderOverlayShape(overlayRadius: 14),
          ),
          child: SizedBox(
            height: 48,
            child: Slider(
              value: glass.brushSize,
              semanticFormatterCallback: (v) =>
                  '${AppTexts.brushSize} ${(v * 100).round()}',
              onChanged: (value) => glass.brushSize = value,
            ),
          ),
        ),
      ),
    ],
  );
}
