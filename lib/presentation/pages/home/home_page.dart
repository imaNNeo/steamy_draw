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
import 'package:steamy_draw/editor/widgets/floating_styles.dart';
import 'package:steamy_draw/editor/widgets/photo_choices.dart';
import 'package:steamy_draw/presentation/pages/home/home_glass.dart';
import 'package:steamy_draw/resources.dart';
import 'package:steamy_draw/utils/images.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  AppDataEntity? _appData;

  /// Whether the user is choosing a photo, after the start.
  bool _choosing = false;

  /// The photo behind the glass, and the [Background] or [ImageSource] that it
  /// came from.
  ui.Image? _photo;
  Object? _choice;

  /// The sample that was tapped, while its photo is on its way.
  Background? _coming;
  int _lastLoad = 0;
  bool _picking = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    AppRepository().refreshInBackground();
    _loadAppData();
    _reopenLostPhoto();
  }

  @override
  void dispose() {
    _photo?.dispose();
    super.dispose();
  }

  Future<void> _loadAppData() async {
    final appData = await AppRepository().getAppData();
    if (!mounted) return;
    setState(() => _appData = appData);
    // This one comes with the app, so that it is there at once and also without
    // a connection.
    final first = appData.defaultBackgrounds
        .where((photo) => !photo.image.startsWith('http'))
        .firstOrNull;
    if (first != null && _photo == null) await _showSample(first);
  }

  /// Puts [photo] behind the glass. The page takes ownership.
  void _show(ui.Image photo, Object? choice) {
    _lastLoad++;
    final old = _photo;
    setState(() {
      _photo = photo;
      _choice = choice;
      _coming = null;
      _failed = false;
    });
    old?.dispose();
  }

  Future<void> _showSample(Background sample) async {
    if (sample == (_coming ?? _choice)) return;
    final load = ++_lastLoad;
    setState(() {
      _coming = sample;
      _failed = false;
    });
    try {
      final photo = await loadUiImage(sample.image);
      // Something else may have been chosen in the meantime.
      if (!mounted || load != _lastLoad) return photo.dispose();
      _show(photo, sample);
    } catch (_) {
      if (mounted && load == _lastLoad) _fail();
    }
  }

  Future<void> _showOwn(ImageSource source) async {
    if (_picking) return;
    _picking = true;
    try {
      final photo = await pickPhoto(source);
      if (photo == null) return;
      if (!mounted) return photo.dispose();
      _show(photo, source);
    } catch (_) {
      if (mounted) _fail();
    } finally {
      _picking = false;
    }
  }

  void _fail() => setState(() {
    _coming = null;
    _failed = true;
  });

  /// How much of the screen the words and the button take. Beside the heart,
  /// they leave it more than half of a small phone.
  static double _introWidth(Size size) =>
      _isSideBySide(size) ? min(360, size.width * 0.45) : 360;
  static const _introHeight = 220.0;

  /// How far the glass goes on behind the round corners of the choices.
  static const _corner = 32.0;

  static bool _isSideBySide(Size size) =>
      size.width > size.height && size.width >= 560;

  Rect _heartArea(Size size) {
    final padding = MediaQuery.paddingOf(context);
    final sideBySide = _isSideBySide(MediaQuery.sizeOf(context));
    final free = _choosing
        ? Rect.fromLTRB(
            sideBySide ? _corner : 0,
            padding.top,
            size.width,
            size.height - (sideBySide ? 0 : _corner),
          )
        : sideBySide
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
      child: PopScope(
        canPop: !_choosing,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) setState(() => _choosing = false);
        },
        child: Scaffold(
          body: LayoutBuilder(
            builder: (context, constraints) => _page(constraints.biggest),
          ),
        ),
      ),
    );
  }

  Widget _page(Size size) {
    final sideBySide = _isSideBySide(size);
    final photo = _photo;
    final steam = _appData?.steams.firstOrNull;
    return Stack(
      fit: StackFit.expand,
      children: [
        Flex(
          direction: sideBySide ? Axis.horizontal : Axis.vertical,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (photo != null && steam != null)
                    PositionedDirectional(
                      top: 0,
                      start: 0,
                      end: _choosing && sideBySide ? -_corner : 0,
                      bottom: _choosing && !sideBySide ? -_corner : 0,
                      child: HomeGlass(
                        photo: photo,
                        steam: steam,
                        // Thin enough to see which photo it is.
                        fog: _choosing ? 0.25 : 0.6,
                        heartArea: _heartArea,
                      ),
                    ),
                ],
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              alignment: AlignmentDirectional.topStart,
              child: _choosing ? _choices(size) : const SizedBox.shrink(),
            ),
          ],
        ),
        IgnorePointer(
          ignoring: _choosing,
          child: ExcludeSemantics(
            excluding: _choosing,
            child: AnimatedOpacity(
              opacity: _choosing ? 0 : 1,
              duration: const Duration(milliseconds: 200),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _Shade(sideBySide: sideBySide),
                  SafeArea(
                    minimum: const EdgeInsets.all(24),
                    child: Align(
                      alignment: sideBySide
                          ? AlignmentDirectional.centerEnd
                          : Alignment.bottomCenter,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: _introWidth(size),
                        ),
                        child: _Intro(
                          onStart: () => setState(() => _choosing = true),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _choices(Size size) {
    final sideBySide = _isSideBySide(size);
    return ConstrainedBox(
      constraints: sideBySide
          ? BoxConstraints.tightFor(
              width: _introWidth(size) + MediaQuery.paddingOf(context).left,
            )
          : BoxConstraints(maxHeight: size.height * 0.75),
      child: _ChoicePanel(
        sideBySide: sideBySide,
        corner: _corner,
        onBack: () => setState(() => _choosing = false),
        onGo: _photo == null || _coming != null ? null : _go,
        child: PhotoChoices(
          samples: _appData?.defaultBackgrounds ?? const [],
          canSelect: true,
          selected: _coming ?? _choice,
          failed: _failed,
          onSource: _showOwn,
          onSample: _showSample,
        ),
      ),
    );
  }

  /// The photo is on screen already, so the next page fades in over it.
  void _go() {
    final page = EditorPage(photo: _photo!.clone());
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 400),
        reverseTransitionDuration: const Duration(milliseconds: 250),
        pageBuilder: (_, _, _) => page,
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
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
    if (!mounted) return photo.dispose();
    _show(photo, null);
    setState(() => _choosing = true);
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
            style: _mainButton,
            onPressed: onStart,
            child: const Text(AppTexts.start),
          ),
        ],
      ),
    ),
  );
}

/// Holds the choices of a photo and the button to go on with it.
class _ChoicePanel extends StatelessWidget {
  const _ChoicePanel({
    required this.sideBySide,
    required this.corner,
    required this.onBack,
    required this.onGo,
    required this.child,
  });

  /// Whether the photo is beside the panel instead of above it.
  final bool sideBySide;
  final double corner;
  final VoidCallback onBack;
  final VoidCallback? onGo;
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.ink,
    borderRadius: sideBySide
        ? BorderRadius.horizontal(right: Radius.circular(corner))
        : BorderRadius.vertical(top: Radius.circular(corner)),
    child: SafeArea(
      top: sideBySide,
      right: !sideBySide,
      minimum: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: Center(
        heightFactor: sideBySide ? null : 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.4,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  textDirection: TextDirection.ltr,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: BackButton(
                        style: FloatingStyles.round,
                        onPressed: onBack,
                      ),
                    ),
                    const Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          AppTexts.choosePhotoTitle,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Flexible(child: SingleChildScrollView(child: child)),
                const SizedBox(height: 14),
                FilledButton(
                  style: _mainButton,
                  onPressed: onGo,
                  child: const Text(AppTexts.letsGo),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

final _mainButton = FilledButton.styleFrom(
  minimumSize: const Size(0, 56),
  textStyle: const TextStyle(
    fontFamily: 'Vazirmatn',
    fontSize: 18,
    fontWeight: FontWeight.w700,
  ),
);
