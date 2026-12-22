import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/resources.dart';

/// Takes the place of the toolbar while a text is being placed.
class PlacingBar extends StatelessWidget {
  const PlacingBar({super.key, required this.glass, required this.onEdit});

  final GlassController glass;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          tooltip: AppTexts.cancelText,
          icon: const Icon(Icons.close),
          onPressed: glass.cancelText,
        ),
        IconButton(
          tooltip: AppTexts.editText,
          icon: const Icon(Icons.edit),
          onPressed: onEdit,
        ),
        Expanded(
          child: Text(
            AppTexts.placingHint,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ),
        IconButton.filled(
          tooltip: AppTexts.keepText,
          icon: const Icon(Icons.check),
          onPressed: glass.confirmText,
        ),
        const SizedBox(width: 8),
      ],
    );
  }
}
