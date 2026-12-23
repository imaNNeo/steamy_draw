import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/resources.dart';

/// Buttons that float over the photo have to stand out from any picture.
abstract final class FloatingStyles {
  static const double size = 48;

  static final ButtonStyle round = IconButton.styleFrom(
    fixedSize: const Size.square(size),
    backgroundColor: AppColors.ink,
    foregroundColor: Colors.white,
  );

  static final ButtonStyle done = FilledButton.styleFrom(
    minimumSize: const Size(64, size),
    padding: const EdgeInsets.symmetric(horizontal: 22),
  );
}
