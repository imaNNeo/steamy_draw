import 'dart:async';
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

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  AppDataEntity? _appData;

  /// What the user is choosing, after the start.
  StartStep? _step;

  /// The card opens with this, and everything else on the page moves along.
  late final AnimationController _opening = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
    reverseDuration: const Duration(milliseconds: 280),
  );
  late final Animation<double> _openness = CurvedAnimation(
    parent: _opening,
    curve: Curves.easeInOutCubic,
  );

  /// The photo behind the glass, and the [Background] or [ImageSource] that it
  /// came from.
  ui.Image? _photo;
  Object? _choice;

  /// The sample that was tapped, or where a photo was picked, while that photo
  /// is on its way.
  Object? _coming;
  int _lastLoad = 0;
  bool _isPicking = false;
  bool _failed = false;

  /// The steam on the photo, and the one on its way. Until that is there, the
  /// old one stays.
  Steam? _steam;
  SteamLook? _look;
  Steam? _comingSteam;

  /// The slugs of the steams that were on the glass, now or before.
  Set<String> _tried = const {};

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
    _opening.dispose();
    _previews?.dispose();
    _look?.dispose();
    _photo?.dispose();
    super.dispose();
  }

  Future<void> _loadAppData() async {
    final appData = await AppRepository().getAppData();
    final tried = await AppRepository().getTried();
    if (!mounted) return;
    setState(() {
      _appData = appData;
      _tried = tried;
    });
    // This one comes with the app, so that it is there at once and also without
    // a connection.
    final first = appData.defaultBackgrounds
        .where((photo) => !photo.image.startsWith('http'))
        .firstOrNull;
    if (first != null && _lastLoad == 0) await _showSample(first);
    // The card should open with its pictures in place.
    for (final sample in appData.defaultBackgrounds.take(PhotoChoices.most)) {
      if (!mounted) return;
      await precacheImage(
        PhotoChoices.smallPictureOf(sample),
        context,
        onError: (_, _) {},
      );
    }
    // Opened ahead, a photo and its steam are there as soon as it is tapped.
    final steam = appData.steams.first;
    for (final image in [
      for (final sample in appData.defaultBackgrounds.take(PhotoChoices.most))
        sample.image,
      ?steam.portrait,
      ?steam.landscape,
    ]) {
      if (!mounted) return;
      await precacheImage(imageProviderFor(image), context, onError: (_, _) {});
    }
  }

  /// Puts [photo] behind the glass, together with its steam, unless something
  /// else is chosen meanwhile. The page takes ownership.
  Future<void> _show(ui.Image photo, Object? choice) async {
    final load = ++_lastLoad;
    final old = _photo;
    SteamLook? look;
    if (old == null ||
        _look?.snow != null ||
        _isLandscape(old) != _isLandscape(photo)) {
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
    final first = (await AppRepository().getAppData()).steams.first;
    if (_steam case final steam? when steam.slug != first.slug) {
      try {
        return await SteamLook.load(steam, photo: photo);
      } catch (_) {
        _steam = null;
      }
    }
    return SteamLook.load(first, photo: photo);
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
      final look = await SteamLook.load(steam, photo: photo);
      if (!mounted || !isWanted()) return look.dispose();
      _look?.dispose();
      setState(() {
        _look = look;
        _steam = steam;
        _comingSteam = null;
        _tried = {..._tried, steam.slug};
      });
      unawaited(AppRepository().saveTried(_tried));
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
    var load = _lastLoad;
    try {
      final photo = await pickPhoto(
        source,
        onPicked: () {
          if (!mounted) return;
          load = ++_lastLoad;
          setState(() {
            _coming = source;
            _failed = false;
          });
        },
      );
      if (photo == null) return;
      // A sample may have been tapped while it was opened.
      if (!mounted || load != _lastLoad) return photo.dispose();
      await _show(photo, source);
    } catch (_) {
      if (mounted && load == _lastLoad) _fail();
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

  /// About how high the card is where it comes from below.
  static const _cardHeight = 350.0;

  /// Where the heart is before the card opens: in the middle of what the words
  /// leave free. It is small enough to stay in sight above the card.
  Rect _heartArea(Size page) {
    final padding = MediaQuery.paddingOf(context);
    final sideBySide = _isSideBySide(page);
    final free = sideBySide
        // The words are at the left, where reading ends, and so is the card.
        ? Rect.fromLTRB(
            _introWidth(page) + max(24, padding.left),
            0,
            page.width,
            page.height,
          )
        : Rect.fromLTRB(
            0,
            padding.top,
            page.width,
            page.height - padding.bottom - _introHeight,
          );
    final aboveCard = page.height - padding.vertical - _cardHeight;
    final side = min(
      free.shortestSide * 0.62,
      sideBySide ? double.infinity : aboveCard * 0.8,
    ).clamp(80.0, 360.0);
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
    return CustomMultiChildLayout(
      delegate: _CardOpening(
        openness: _openness,
        isBeside: sideBySide,
        cardWidth: _introWidth(size) + MediaQuery.paddingOf(context).left,
        heart: _heartArea(size).center,
        top: MediaQuery.paddingOf(context).top,
      ),
      children: [
        if (photo != null && look != null)
          LayoutId(
            id: _Part.glass,
            child: RepaintBoundary(
              child: HomeGlass(
                photo: photo,
                look: look,
                fog: _fog,
                heartArea: _heartArea,
              ),
            ),
          ),
        LayoutId(id: _Part.words, child: _words(size)),
        LayoutId(
          id: _Part.card,
          child: AnimatedBuilder(
            animation: _opening,
            builder: (context, _) => _opening.isDismissed
                ? const SizedBox.shrink()
                : _card(sideBySide),
          ),
        ),
      ],
    );
  }

  /// The app's name on its shade. They are gone before the card gets there.
  Widget _words(Size size) {
    final sideBySide = _isSideBySide(size);
    return IgnorePointer(
      ignoring: _step != null,
      child: ExcludeSemantics(
        excluding: _step != null,
        child: Stack(
          fit: StackFit.expand,
          children: [
            FadeTransition(
              opacity: ReverseAnimation(_openness),
              child: _Shade(sideBySide: sideBySide),
            ),
            FadeTransition(
              opacity: ReverseAnimation(
                CurvedAnimation(
                  parent: _opening,
                  curve: const Interval(0, 0.4),
                ),
              ),
              child: SafeArea(
                minimum: const EdgeInsets.all(24),
                child: Align(
                  alignment: sideBySide
                      ? AlignmentDirectional.centerEnd
                      : Alignment.bottomCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: _introWidth(size)),
                    child: _Intro(onStart: _open),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(bool sideBySide) {
    // While it closes, the card stays as it was.
    final step = _step ?? StartStep.photo;
    return IgnorePointer(
      ignoring: _step == null,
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
          isLoading: _coming != null,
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
            steams: _appData?.choices ?? const [],
            newOnes: _appData?.newChoices(tried: _tried) ?? const {},
            selected: _look?.slug,
            loading: _comingSteam?.slug,
            previews: previews,
            onSelected: _selectSteam,
          ),
        const SizedBox(height: 16),
        LabelledSlider(
          label: _look?.snow == null ? AppTexts.fog : AppTexts.snowDepth,
          value: _fog,
          onChanged: (value) => setState(() => _fog = value),
        ),
      ],
    ),
  );

  void _open() {
    setState(() => _step = StartStep.photo);
    _opening.forward();
  }

  void _back() {
    if (_step == StartStep.steam) {
      setState(() => _step = StartStep.photo);
    } else {
      setState(() => _step = null);
      _opening.reverse();
    }
  }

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
    if (mounted) _open();
  }
}

enum _Part { glass, words, card }

/// Lets the card in from below, or from the left beside the photo. The glass
/// keeps its size, so that photo, steam and heart move up as one picture, until
/// the heart is in the middle of what the card leaves free.
class _CardOpening extends MultiChildLayoutDelegate {
  _CardOpening({
    required this.openness,
    required this.isBeside,
    required this.cardWidth,
    required this.heart,
    required this.top,
  }) : super(relayout: openness);

  final Animation<double> openness;
  final bool isBeside;

  /// How wide the card is beside the photo.
  final double cardWidth;

  /// The middle of the heart before the card opens.
  final Offset heart;

  /// Where the bar of the system ends.
  final double top;

  @override
  void performLayout(Size size) {
    final card = layoutChild(
      _Part.card,
      isBeside
          ? BoxConstraints(
              maxWidth: cardWidth,
              minHeight: size.height,
              maxHeight: size.height,
            )
          : BoxConstraints(
              minWidth: size.width,
              maxWidth: size.width,
              maxHeight: size.height * 0.75,
            ),
    );
    final share = openness.value;
    positionChild(
      _Part.card,
      isBeside
          ? Offset(-card.width * (1 - share), 0)
          : Offset(0, size.height - card.height * share),
    );
    layoutChild(_Part.words, BoxConstraints.tight(size));
    positionChild(_Part.words, Offset.zero);
    if (!hasChild(_Part.glass)) return;
    layoutChild(_Part.glass, BoxConstraints.tight(size));
    final middle = (top + size.height - card.height) / 2;
    final rise = isBeside ? 0.0 : (heart.dy - middle).clamp(0.0, card.height);
    positionChild(_Part.glass, Offset(0, -rise * share));
  }

  @override
  bool shouldRelayout(_CardOpening old) =>
      old.openness != openness ||
      old.isBeside != isBeside ||
      old.cardWidth != cardWidth ||
      old.heart != heart ||
      old.top != top;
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
