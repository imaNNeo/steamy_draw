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
import 'package:steamy_draw/editor/engine/steam_look.dart';
import 'package:steamy_draw/editor/engine/steam_previews.dart';
import 'package:steamy_draw/editor/widgets/labelled_slider.dart';
import 'package:steamy_draw/editor/widgets/steam_strip.dart';
import 'package:steamy_draw/presentation/pages/home/home_glass.dart';
import 'package:steamy_draw/presentation/pages/home/photo_choices.dart';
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

  /// What the user is choosing, after the start.
  StartStep? _step;

  /// The photo behind the glass, and the [Background] or [ImageSource] that it
  /// came from.
  ui.Image? _photo;
  Object? _choice;

  /// The sample that was tapped, while its photo is on its way.
  Background? _coming;
  int _lastLoad = 0;
  bool _isPicking = false;
  bool _failed = false;

  /// The steam on the photo, and the one on its way. Until that is there, the
  /// old one stays.
  Steam? _steam;
  SteamLook? _look;
  Steam? _comingSteam;

  /// Thin enough to see which photo it is.
  double _fog = 0.4;
  SteamPreviews? _previews;

  @override
  void initState() {
    super.initState();
    AppRepository().refreshInBackground();
    _loadAppData();
    _reopenLostPhoto();
  }

  @override
  void dispose() {
    _previews?.dispose();
    _look?.dispose();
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
    if (first != null && _lastLoad == 0) await _showSample(first);
  }

  /// Puts [photo] behind the glass, together with its steam, unless something
  /// else is chosen meanwhile. The page takes ownership.
  Future<void> _show(ui.Image photo, Object? choice) async {
    final load = ++_lastLoad;
    final old = _photo;
    SteamLook? look;
    if (old == null || _isLandscape(old) != _isLandscape(photo)) {
      try {
        look = await _lookFor(photo);
      } catch (_) {
        photo.dispose();
        rethrow;
      }
      if (!mounted || load != _lastLoad) {
        look.dispose();
        return photo.dispose();
      }
    }
    setState(() {
      _photo = photo;
      _choice = choice;
      _coming = null;
      _failed = false;
      _previews?.dispose();
      _previews = _step == StartStep.steam ? SteamPreviews(photo) : null;
      if (look != null) {
        _look?.dispose();
        _look = look;
      }
    });
    old?.dispose();
  }

  /// The chosen steam for [photo], or the first one if that can't be had.
  Future<SteamLook> _lookFor(ui.Image photo) async {
    final landscape = _isLandscape(photo);
    final first = (await AppRepository().getAppData()).steams.first;
    if (_steam case final steam? when steam.slug != first.slug) {
      try {
        return await SteamLook.load(steam, landscape: landscape);
      } catch (_) {
        _steam = null;
      }
    }
    return SteamLook.load(first, landscape: landscape);
  }

  static bool _isLandscape(ui.Image photo) => photo.width >= photo.height;

  Future<void> _selectSteam(Steam steam) async {
    final photo = _photo;
    if (photo == null) return;
    if (steam.slug == _look?.slug) {
      return setState(() => _comingSteam = null);
    }
    setState(() => _comingSteam = steam);
    // A later tap may win while this one is loading.
    bool isWanted() => _comingSteam == steam && _photo == photo;
    try {
      final look = await SteamLook.load(steam, landscape: _isLandscape(photo));
      if (!mounted || !isWanted()) return look.dispose();
      _look?.dispose();
      setState(() {
        _look = look;
        _steam = steam;
        _comingSteam = null;
      });
    } catch (_) {
      if (!mounted || !isWanted()) return;
      setState(() => _comingSteam = null);
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(const SnackBar(content: Text(AppTexts.steamLoadFailed)));
    }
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
      await _show(photo, sample);
    } catch (_) {
      if (mounted && sample == _coming) _fail();
    }
  }

  Future<void> _showOwn(ImageSource source) async {
    if (_isPicking) return;
    _isPicking = true;
    try {
      final photo = await pickPhoto(source);
      if (photo == null) return;
      if (!mounted) return photo.dispose();
      await _show(photo, source);
    } catch (_) {
      if (mounted) _fail();
    } finally {
      _isPicking = false;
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

  static bool _isSideBySide(Size size) =>
      size.width > size.height && size.width >= 560;

  /// The middle of what is free on a glass of size [glass]: beside the words
  /// and the card, or above them. As the card opens, it moves along.
  Rect _heartArea(Size glass) {
    final page = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final free = _isSideBySide(page)
        // The words are at the left, where reading ends.
        ? Rect.fromLTRB(
            max(
              glass.width < page.width ? StartCard.corner : 0,
              _introWidth(page) + 24 - (page.width - glass.width),
            ),
            0,
            glass.width,
            glass.height,
          )
        : Rect.fromLTRB(
            0,
            padding.top,
            glass.width,
            min(
              glass.height - StartCard.corner,
              page.height - padding.bottom - _introHeight,
            ),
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
        canPop: _step == null,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _back();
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
    final photo = _photo, look = _look;
    final choosing = _step != null;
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
                  if (photo != null && look != null)
                    PositionedDirectional(
                      top: 0,
                      start: 0,
                      end: choosing && sideBySide ? -StartCard.corner : 0,
                      bottom: choosing && !sideBySide ? -StartCard.corner : 0,
                      child: HomeGlass(
                        photo: photo,
                        look: look,
                        fog: _fog,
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
              child: switch (_step) {
                null => const SizedBox.shrink(),
                final step => _choices(size, step),
              },
            ),
          ],
        ),
        IgnorePointer(
          ignoring: choosing,
          child: ExcludeSemantics(
            excluding: choosing,
            child: AnimatedOpacity(
              opacity: choosing ? 0 : 1,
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
                          onStart: () =>
                              setState(() => _step = StartStep.photo),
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

  Widget _choices(Size size, StartStep step) {
    final sideBySide = _isSideBySide(size);
    return ConstrainedBox(
      constraints: sideBySide
          ? BoxConstraints.tightFor(
              width: _introWidth(size) + MediaQuery.paddingOf(context).left,
            )
          : BoxConstraints(maxHeight: size.height * 0.75),
      child: StartCard(
        step: step,
        isBesidePhoto: sideBySide,
        onBack: _back,
        onNext: switch (step) {
          StartStep.photo => _photo == null || _coming != null ? null : _next,
          StartStep.steam =>
            _look == null || _comingSteam != null ? null : _draw,
        },
        photos: PhotoChoices(
          samples: _appData?.defaultBackgrounds ?? const [],
          selected: _coming ?? _choice,
          failed: _failed,
          onSource: _showOwn,
          onSample: _showSample,
        ),
        steams: _steams(),
      ),
    );
  }

  Widget _steams() => Directionality(
    textDirection: TextDirection.ltr,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_previews case final previews?)
          SteamStrip(
            steams: _appData?.steams ?? const [],
            selected: _look?.slug,
            loading: _comingSteam?.slug,
            previews: previews,
            onSelected: _selectSteam,
          ),
        const SizedBox(height: 16),
        LabelledSlider(
          label: AppTexts.fog,
          value: _fog,
          onChanged: (value) => setState(() => _fog = value),
        ),
      ],
    ),
  );

  void _back() =>
      setState(() => _step = _step == StartStep.steam ? StartStep.photo : null);

  void _next() => setState(() {
    _step = StartStep.steam;
    _previews ??= SteamPreviews(_photo!);
  });

  /// The photo is on screen already, so the next page fades in over it.
  void _draw() {
    final page = EditorPage(
      photo: _photo!.clone(),
      look: _look!.clone(),
      fog: _fog,
    );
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
    try {
      await _show(photo, null);
    } catch (_) {
      return; // Without any steam, there is nothing to go on with.
    }
    if (mounted) setState(() => _step = StartStep.photo);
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

final _mainButton = FilledButton.styleFrom(
  minimumSize: const Size(0, 56),
  textStyle: const TextStyle(
    fontFamily: 'Vazirmatn',
    fontSize: 18,
    fontWeight: FontWeight.w700,
  ),
);
