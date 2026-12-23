import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/data/repository/app_repository.dart';
import 'package:steamy_draw/editor/widgets/photo_choices.dart';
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
                PhotoChoices(
                  samples: _samples,
                  failed: _failed,
                  onSource: (source) => _choose(() => pickPhoto(source)),
                  onSample: (sample) =>
                      _choose(() => loadUiImage(sample.image)),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
