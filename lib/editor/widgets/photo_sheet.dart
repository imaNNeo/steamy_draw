import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/data/repository/app_repository.dart';
import 'package:steamy_draw/editor/engine/photo_loader.dart';
import 'package:steamy_draw/resources.dart';
import 'package:steamy_draw/utils/images.dart';

/// Asks for a photo from the gallery, the camera or the samples. Null if the
/// user goes back. The caller owns the image.
Future<ui.Image?> choosePhoto(BuildContext context) =>
    showModalBottomSheet<ui.Image>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 480),
      backgroundColor: AppColors.ink,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (_) => Theme(data: AppThemes.night, child: const PhotoSheet()),
    );

class PhotoSheet extends StatefulWidget {
  const PhotoSheet({super.key});

  @override
  State<PhotoSheet> createState() => _PhotoSheetState();
}

class _PhotoSheetState extends State<PhotoSheet> {
  List<Background> _samples = const [];
  bool _loading = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _loadSamples();
  }

  Future<void> _loadSamples() async {
    final appData = await AppRepository().getAppData();
    if (mounted) setState(() => _samples = appData.defaultBackgrounds);
  }

  Future<ui.Image?> _pick(ImageSource source) async {
    final file = await ImagePicker().pickImage(source: source);
    return file == null ? null : decodePhoto(await file.readAsBytes());
  }

  /// Closes the sheet with the photo of [load]. Without one, it stays open to
  /// choose again.
  Future<void> _choose(Future<ui.Image?> Function() load) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    ui.Image? photo;
    var failed = false;
    try {
      photo = await load();
    } catch (_) {
      failed = true;
    }
    // The user may have closed the sheet in the meantime.
    if (!mounted || !ModalRoute.of(context)!.isCurrent) {
      return photo?.dispose();
    }
    if (photo != null) return Navigator.of(context).pop(photo);
    setState(() {
      _loading = false;
      _failed = failed;
    });
  }

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.4,
    child: SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: AbsorbPointer(
        absorbing: _loading,
        child: AnimatedOpacity(
          opacity: _loading ? 0.5 : 1,
          duration: const Duration(milliseconds: 150),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  AppTexts.choosePhotoTitle,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 16),
                Row(
                  spacing: 10,
                  children: [
                    _Source(
                      icon: Icons.photo_library_outlined,
                      label: AppTexts.gallery,
                      isMain: true,
                      onTap: () => _choose(() => _pick(ImageSource.gallery)),
                    ),
                    _Source(
                      icon: Icons.photo_camera_outlined,
                      label: AppTexts.camera,
                      onTap: () => _choose(() => _pick(ImageSource.camera)),
                    ),
                  ],
                ),
                if (_failed)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      AppTexts.imageLoadFailed,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                if (_samples.isNotEmpty) ...[
                  const SizedBox(height: 20),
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
                        for (final sample in _samples.take(5))
                          Expanded(child: _sample(sample)),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _sample(Background sample) => Semantics(
    button: true,
    label: '${AppTexts.samplePhoto} ${sample.name}',
    child: Material(
      color: AppColors.raised,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Ink.image(
        image: ResizeImage(imageProviderFor(sample.image), height: 252),
        fit: BoxFit.cover,
        onImageError: (_, _) {},
        child: InkWell(onTap: () => _choose(() => loadUiImage(sample.image))),
      ),
    ),
  );
}

class _Source extends StatelessWidget {
  const _Source({
    required this.icon,
    required this.label,
    this.isMain = false,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isMain;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: FilledButton(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 104),
        padding: const EdgeInsets.all(8),
        backgroundColor: isMain ? null : AppColors.raised,
        foregroundColor: isMain ? null : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      onPressed: onTap,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [Icon(icon, size: 30), Text(label)],
        ),
      ),
    ),
  );
}
