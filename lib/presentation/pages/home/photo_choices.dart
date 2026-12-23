import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/editor/engine/photo_loader.dart';
import 'package:steamy_draw/resources.dart';
import 'package:steamy_draw/utils/images.dart';

/// Lets the user pick a photo of their own. Null if they go back. The caller
/// owns the image. A large one takes a while to open after [onPicked].
Future<ui.Image?> pickPhoto(
  ImageSource source, {
  required VoidCallback onPicked,
}) async {
  final file = await ImagePicker().pickImage(source: source);
  if (file == null) return null;
  onPicked();
  return decodePhoto(await file.readAsBytes());
}

/// Where a photo can come from: the gallery, the camera or the samples.
class PhotoChoices extends StatelessWidget {
  const PhotoChoices({
    super.key,
    required this.samples,
    required this.onSource,
    required this.onSample,
    this.selected,
    this.isLoading = false,
    this.failed = false,
  });

  /// How many samples there is room for.
  static const most = 5;

  static ImageProvider smallPictureOf(Background sample) =>
      ResizeImage(imageProviderFor(sample.image), height: 252);

  final List<Background> samples;
  final ValueChanged<ImageSource> onSource;
  final ValueChanged<Background> onSample;

  /// The [ImageSource] or the [Background] that is chosen now.
  final Object? selected;

  /// Whether the photo of that is still on its way.
  final bool isLoading;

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
              for (final sample in samples.take(most))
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
    return Expanded(
      child: Semantics(
        selected: selected == source,
        child: FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 80),
            padding: const EdgeInsets.all(8),
            backgroundColor: AppColors.raised,
            foregroundColor: Colors.white,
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
              children: [
                if (selected == source)
                  _ChosenSign(isLoading: isLoading)
                else
                  Icon(icon, size: 28),
                Text(label),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sample(Background sample) => Semantics(
    button: true,
    selected: selected == sample,
    label: '${AppTexts.samplePhoto} ${sample.name}',
    child: Material(
      color: AppColors.raised,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Ink.image(
        image: smallPictureOf(sample),
        fit: BoxFit.cover,
        onImageError: (_, _) {},
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onSample(sample);
          },
          child: Container(
            alignment: Alignment.bottomRight,
            padding: const EdgeInsets.all(8),
            decoration: ShapeDecoration(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: _edge(sample),
              ),
            ),
            child: selected == sample
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _ChosenSign(isLoading: isLoading),
                  )
                : null,
          ),
        ),
      ),
    ),
  );
}

/// Pops up on a choice as soon as it is tapped: a tick, or a turning ring for
/// as long as the photo takes.
class _ChosenSign extends StatelessWidget {
  const _ChosenSign({required this.isLoading});

  final bool isLoading;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween(begin: 0.5, end: 1.0),
    duration: const Duration(milliseconds: 200),
    curve: Curves.easeOutBack,
    builder: (context, scale, child) =>
        Transform.scale(scale: scale, child: child),
    child: Container(
      width: 24,
      height: 24,
      margin: const EdgeInsets.all(2),
      decoration: const BoxDecoration(
        color: AppColors.accent,
        shape: BoxShape.circle,
      ),
      child: isLoading
          // Most photos are there before anyone sees it turn.
          ? TweenAnimationBuilder(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 400),
              curve: const Interval(0.5, 1),
              builder: (context, opacity, child) =>
                  Opacity(opacity: opacity, child: child),
              child: const Padding(
                padding: EdgeInsets.all(5),
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: AppColors.ink,
                ),
              ),
            )
          : const Icon(Icons.check_rounded, size: 18, color: AppColors.ink),
    ),
  );
}
