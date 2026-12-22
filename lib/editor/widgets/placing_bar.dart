import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/resources.dart';

/// Takes the place of the settings while a text is being placed.
class PlacingBar extends StatelessWidget {
  const PlacingBar({
    super.key,
    required this.glass,
    required this.onEdit,
    required this.onKeep,
  });

  final GlassController glass;
  final VoidCallback onEdit;
  final VoidCallback onKeep;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.ink,
      shape: const StadiumBorder(),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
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
                textDirection: TextDirection.rtl,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
            IconButton.filled(
              tooltip: AppTexts.keepText,
              icon: const Icon(Icons.check),
              onPressed: onKeep,
            ),
          ],
        ),
      ),
    );
  }
}
