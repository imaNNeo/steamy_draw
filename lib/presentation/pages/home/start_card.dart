import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/resources.dart';
import 'package:steamy_draw/utils/images.dart';

/// All ways to start: a sample, the gallery and the camera.
class StartCard extends StatelessWidget {
  const StartCard({
    super.key,
    required this.samples,
    required this.onSample,
    required this.onGallery,
    required this.onCamera,
  });

  final List<Background> samples;
  final ValueChanged<Background> onSample;
  final VoidCallback onGallery;
  final VoidCallback onCamera;

  static const _buttonHeight = 60.0;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.ink,
      borderRadius: BorderRadius.circular(32),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              AppTexts.homeTitle,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 2),
            const Text(
              AppTexts.homeMessage,
              style: TextStyle(fontSize: 14, color: AppColors.quiet),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 76,
              child: Row(
                spacing: 10,
                children: [
                  for (final sample in samples.take(4))
                    Expanded(child: _sample(sample)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              spacing: 10,
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, _buttonHeight),
                    ),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(AppTexts.choosePhoto),
                    ),
                    onPressed: onGallery,
                  ),
                ),
                IconButton(
                  tooltip: AppTexts.camera,
                  style: IconButton.styleFrom(
                    fixedSize: const Size.square(_buttonHeight),
                    backgroundColor: AppColors.raised,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.photo_camera_outlined),
                  onPressed: onCamera,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _sample(Background sample) => Semantics(
    button: true,
    label: '${AppTexts.samplePhoto} ${sample.name}',
    child: Material(
      color: AppColors.raised,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Ink.image(
        image: ResizeImage(imageProviderFor(sample.image), height: 240),
        fit: BoxFit.cover,
        onImageError: (_, _) {},
        child: InkWell(onTap: () => onSample(sample)),
      ),
    ),
  );
}
