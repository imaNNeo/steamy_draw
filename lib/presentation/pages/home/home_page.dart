import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/data/repository/app_repository.dart';
import 'package:steamy_draw/editor/editor_page.dart';
import 'package:steamy_draw/editor/engine/photo_loader.dart';
import 'package:steamy_draw/editor/widgets/photo_sheet.dart';
import 'package:steamy_draw/presentation/pages/home/home_glass.dart';
import 'package:steamy_draw/resources.dart';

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

  /// How much of the screen the words and the button take. Beside the heart,
  /// they leave it more than half of a small phone.
  static double _introWidth(Size size) =>
      _isSideBySide(size) ? min(360, size.width * 0.45) : 360;
  static const _introHeight = 220.0;

  /// The photo and the steam to show. The photo comes with the app, so that it
  /// is there at once and also without a connection.
  static (Background, Steam)? _windowOf(AppDataEntity? appData) {
    final photo = appData?.defaultBackgrounds
        .where((photo) => !photo.image.startsWith('http'))
        .firstOrNull;
    final steam = appData?.steams.firstOrNull;
    return photo == null || steam == null ? null : (photo, steam);
  }

  static bool _isSideBySide(Size size) =>
      size.width > size.height && size.width >= 560;

  Rect _heartArea(Size size) {
    final padding = MediaQuery.paddingOf(context);
    final free = _isSideBySide(size)
        // The words are at the left, where reading ends.
        ? Rect.fromLTRB(_introWidth(size) + 24, 0, size.width, size.height)
        : Rect.fromLTRB(
            0,
            padding.top,
            size.width,
            size.height - padding.bottom - _introHeight,
          );
    final side = (free.shortestSide * 0.62).clamp(80.0, 360.0);
    return Rect.fromCenter(center: free.center, width: side, height: side);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        body: LayoutBuilder(
          builder: (context, constraints) {
            final sideBySide = _isSideBySide(constraints.biggest);
            return Stack(
              fit: StackFit.expand,
              children: [
                if (_windowOf(_appData) case (final photo, final steam))
                  HomeGlass(photo: photo, steam: steam, heartArea: _heartArea),
                _Shade(sideBySide: sideBySide),
                SafeArea(
                  minimum: const EdgeInsets.all(24),
                  child: Align(
                    alignment: sideBySide
                        ? AlignmentDirectional.centerEnd
                        : Alignment.bottomCenter,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: _introWidth(constraints.biggest),
                      ),
                      child: _Intro(onStart: _start),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _start() async {
    final photo = await choosePhoto(context);
    if (photo != null) await _openEditor(photo);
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
    if (file == null) return;
    final ui.Image photo;
    try {
      photo = await decodePhoto(await file.readAsBytes());
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text(AppTexts.imageLoadFailed)));
      }
      return;
    }
    await _openEditor(photo);
  }

  Future<void> _openEditor(ui.Image photo) async {
    if (!mounted) return photo.dispose();
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => EditorPage(photo: photo)));
  }
}

/// Night falls over the part of the window that the words are on.
class _Shade extends StatelessWidget {
  const _Shade({required this.sideBySide});

  final bool sideBySide;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: sideBySide
              ? AlignmentDirectional.centerEnd
              : Alignment.bottomCenter,
          end: sideBySide
              ? AlignmentDirectional.centerStart
              : Alignment.topCenter,
          colors: [
            AppColors.ink,
            AppColors.ink.withValues(alpha: 0.92),
            AppColors.ink.withValues(alpha: 0),
          ],
          stops: sideBySide ? const [0, 0.36, 0.62] : const [0, 0.24, 0.52],
        ),
      ),
    ),
  );
}

/// The app's name, what it does and the way in.
class _Intro extends StatelessWidget {
  const _Intro({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.4,
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              AppTexts.appName,
              style: TextStyle(
                fontSize: 38,
                height: 1.4,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            AppTexts.homeMessage,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: AppColors.quiet),
          ),
          const SizedBox(height: 24),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 60),
              textStyle: const TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            onPressed: onStart,
            child: const Text(AppTexts.start),
          ),
        ],
      ),
    ),
  );
}
