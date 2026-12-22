import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/data/repository/app_repository.dart';
import 'package:steamy_draw/editor/editor_page.dart';
import 'package:steamy_draw/editor/engine/photo_loader.dart';
import 'package:steamy_draw/presentation/pages/bg_chooser/bg_chooser_dialog.dart';
import 'package:steamy_draw/presentation/pages/widget/main_button.dart';
import 'package:steamy_draw/resources.dart';
import 'package:steamy_draw/utils/images.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  late AnimationController pageStartController;
  late Animation<Offset> firstButtonAnim;
  late Animation<Offset> secondButtonAnim;

  @override
  void initState() {
    super.initState();
    AppRepository().refreshInBackground();
    pageStartController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    firstButtonAnim =
        Tween<Offset>(begin: const Offset(1.5, 0.0), end: Offset.zero).animate(
          CurvedAnimation(
            parent: pageStartController,
            curve: const Interval(0.1, 0.3, curve: Curves.ease),
          ),
        );
    secondButtonAnim =
        Tween<Offset>(begin: const Offset(-1.5, 0.0), end: Offset.zero).animate(
          CurvedAnimation(
            parent: pageStartController,
            curve: const Interval(0.2, 0.4, curve: Curves.ease),
          ),
        );
    pageStartController.forward();
    _reopenLostPhoto();
  }

  @override
  void dispose() {
    pageStartController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset("assets/images/home_background.jpg", fit: BoxFit.cover),
          Align(
            alignment: const Alignment(0.0, 0.4),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SlideTransition(
                    position: firstButtonAnim,
                    child: MainButton(
                      text: AppTexts.startWithAppImages,
                      icon: Icons.collections,
                      onTap: _startWithAppImage,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SlideTransition(
                    position: secondButtonAnim,
                    child: MainButton(
                      text: AppTexts.startWithOwnPhoto,
                      icon: Icons.camera,
                      iconOnRight: false,
                      onTap: _startWithOwnPhoto,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _startWithAppImage() async {
    final appData = await AppRepository().getAppData();
    if (!mounted) return;
    final background = await _showChooseBgDialog(appData.defaultBackgrounds);
    if (background == null) return;
    await _openEditor(() => loadUiImage(background.image));
  }

  Future<void> _startWithOwnPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text(AppTexts.gallery),
              onTap: () => Navigator.of(context).pop(ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text(AppTexts.camera),
              onTap: () => Navigator.of(context).pop(ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    await _openEditor(() async {
      final file = await ImagePicker().pickImage(source: source);
      return file == null ? null : decodePhoto(await file.readAsBytes());
    });
  }

  /// Android may close the app while the camera or the gallery is open. What was
  /// chosen there then waits here.
  Future<void> _reopenLostPhoto() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final XFile? file;
    try {
      file = (await ImagePicker().retrieveLostData()).file;
    } catch (_) {
      return;
    }
    if (file == null || !mounted) return;
    final lost = file;
    await _openEditor(() async => decodePhoto(await lost.readAsBytes()));
  }

  Future<void> _openEditor(Future<ui.Image?> Function() loadPhoto) async {
    final ui.Image? photo;
    try {
      photo = await loadPhoto();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text(AppTexts.imageLoadFailed)));
      }
      return;
    }
    if (photo == null) return;
    if (!mounted) {
      photo.dispose();
      return;
    }
    final loaded = photo;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => EditorPage(photo: loaded)));
  }

  Future<Background?> _showChooseBgDialog(List<Background> backgrounds) {
    return showGeneralDialog<Background>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (_, _, _) => BgChooserDialog(backgrounds: backgrounds),
      transitionBuilder: (_, animation, _, child) => ScaleTransition(
        scale: CurvedAnimation(parent: animation, curve: Curves.easeInOut),
        child: child,
      ),
    );
  }
}
