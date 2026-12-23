import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/editor/engine/photo_loader.dart';
import 'package:steamy_draw/resources.dart';
import 'package:steamy_draw/utils/images.dart';

/// Lets the user pick a photo of their own. Null if they go back. The caller
/// owns the image.
Future<ui.Image?> pickPhoto(ImageSource source) async {
  final file = await ImagePicker().pickImage(source: source);
  return file == null ? null : decodePhoto(await file.readAsBytes());
}

/// Where a photo can come from: the gallery, the camera or the samples.
class PhotoChoices extends StatelessWidget {
  const PhotoChoices({
    super.key,
    required this.samples,
    required this.onSource,
    required this.onSample,
    this.canSelect = false,
    this.selected,
    this.failed = false,
  });

  final List<Background> samples;
  final ValueChanged<ImageSource> onSource;
  final ValueChanged<Background> onSample;

  /// Whether a choice stays selected here, instead of being used at once.
  final bool canSelect;

  /// The [ImageSource] or the [Background] that is chosen now.
  final Object? selected;

  /// Whether the photo of the last choice could not be opened.
  final bool failed;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        spacing: 10,
        children: [
          _source(
            ImageSource.gallery,
            Icons.photo_library_outlined,
            AppTexts.gallery,
          ),
          _source(
            ImageSource.camera,
            Icons.photo_camera_outlined,
            AppTexts.camera,
          ),
        ],
      ),
      if (failed)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
            AppTexts.imageLoadFailed,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      if (samples.isNotEmpty) ...[
        const SizedBox(height: 16),
        const Text(
          AppTexts.orSample,
          style: TextStyle(fontSize: 14, color: AppColors.quiet),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 84,
          child: Row(
            spacing: 10,
            children: [
              for (final sample in samples.take(5))
                Expanded(child: _sample(sample)),
            ],
          ),
        ),
      ],
    ],
  );

  BorderSide _edge(Object choice) => selected == choice
      ? const BorderSide(color: AppColors.accent, width: 3)
      : BorderSide.none;

  Widget _source(ImageSource source, IconData icon, String label) {
    // Where the choice is used at once, the gallery is the main way to go on.
    final isMain = !canSelect && source == ImageSource.gallery;
    return Expanded(
      child: Semantics(
        selected: canSelect ? selected == source : null,
        child: FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 80),
            padding: const EdgeInsets.all(8),
            backgroundColor: isMain ? null : AppColors.raised,
            foregroundColor: isMain ? null : Colors.white,
            side: _edge(source),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
          ),
          onPressed: () => onSource(source),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [Icon(icon, size: 28), Text(label)],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sample(Background sample) => Semantics(
    button: true,
    selected: canSelect ? selected == sample : null,
    label: '${AppTexts.samplePhoto} ${sample.name}',
    child: Material(
      color: AppColors.raised,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Ink.image(
        image: ResizeImage(imageProviderFor(sample.image), height: 252),
        fit: BoxFit.cover,
        onImageError: (_, _) {},
        child: InkWell(
          onTap: () => onSample(sample),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            decoration: ShapeDecoration(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: _edge(sample),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
