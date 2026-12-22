import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/data/repository/app_repository.dart';
import 'package:steamy_draw/editor/editor_page.dart';
import 'package:steamy_draw/editor/engine/photo_loader.dart';
import 'package:steamy_draw/presentation/pages/home/home_glass.dart';
import 'package:steamy_draw/presentation/pages/home/start_card.dart';
import 'package:steamy_draw/resources.dart';
import 'package:steamy_draw/utils/images.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  AppDataEntity? _appData;

  @override
  void initState() {
    super.initState();
    AppRepository().refreshInBackground();
    _loadAppData();
    _reopenLostPhoto();
  }

  Future<void> _loadAppData() async {
    final appData = await AppRepository().getAppData();
    if (mounted) setState(() => _appData = appData);
  }

  /// How much of the screen the card takes.
  static const _cardWidth = 380.0;
  static const _cardHeight = 300.0;

  static bool _isSideBySide(Size size) =>
      size.width > size.height && size.width >= 560;

  Rect _heartArea(Size size) {
    final padding = MediaQuery.paddingOf(context);
    final free = _isSideBySide(size)
        // The card is at the left, where reading ends.
        ? Rect.fromLTRB(_cardWidth + 24, 56, size.width, size.height)
        : Rect.fromLTRB(
            0,
            padding.top + 72,
            size.width,
            size.height - padding.bottom - _cardHeight - 24,
          );
    final side = (free.shortestSide * 0.62).clamp(80.0, 320.0);
    return Rect.fromCenter(center: free.center, width: side, height: side);
  }

  @override
  Widget build(BuildContext context) {
    final appData = _appData;
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        body: LayoutBuilder(
          builder: (context, constraints) => Stack(
            fit: StackFit.expand,
            children: [
              if (appData != null &&
                  appData.defaultBackgrounds.isNotEmpty &&
                  appData.steams.isNotEmpty)
                HomeGlass(
                  photo: appData.defaultBackgrounds.last,
                  steam: appData.steams.first,
                  heartArea: _heartArea,
                ),
              SafeArea(
                minimum: const EdgeInsets.all(12),
                child: Stack(
                  children: [
                    const Align(
                      alignment: AlignmentDirectional.topStart,
                      child: _Brand(),
                    ),
                    Align(
                      alignment: _isSideBySide(constraints.biggest)
                          ? AlignmentDirectional.centerEnd
                          : Alignment.bottomCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: _cardWidth),
                        child: StartCard(
                          samples: appData?.defaultBackgrounds ?? const [],
                          onSample: (sample) =>
                              _openEditor(() => loadUiImage(sample.image)),
                          onGallery: () => _pick(ImageSource.gallery),
                          onCamera: () => _pick(ImageSource.camera),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pick(ImageSource source) => _openEditor(() async {
    final file = await ImagePicker().pickImage(source: source);
    return file == null ? null : decodePhoto(await file.readAsBytes());
  });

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
}

/// The app's icon and name.
class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.3,
    child: Material(
      color: AppColors.ink,
      shape: const StadiumBorder(),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(6, 6, 18, 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 10,
          children: [
            ClipOval(
              child: Image.asset(
                'assets/icon/icon.png',
                width: 36,
                height: 36,
                cacheWidth: 144,
                excludeFromSemantics: true,
              ),
            ),
            const Text(
              AppTexts.appName,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    ),
  );
}
