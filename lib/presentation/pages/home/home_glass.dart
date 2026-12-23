import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_shaders.dart';
import 'package:steamy_draw/editor/engine/steam_look.dart';
import 'package:steamy_draw/editor/widgets/glass_canvas.dart';
import 'package:steamy_draw/editor/widgets/gravity_listener.dart';

/// A steamed up window on which a heart draws itself, to show what the app does.
/// The heart stays when another photo comes behind it, and moves along when the
/// window gets another size.
class HomeGlass extends StatefulWidget {
  const HomeGlass({
    super.key,
    required this.photo,
    required this.look,
    required this.fog,
    required this.heartArea,
  });

  /// Stays with the owner, who may dispose it once another one is given.
  final ui.Image photo;

  /// The steam on it. Stays with the owner too.
  final SteamLook look;

  /// How thick the steam is, 0 to 1.
  final double fog;

  /// Where on the widget the heart goes, given the size of the widget. It
  /// depends on nothing else.
  final Rect Function(Size size) heartArea;

  @override
  State<HomeGlass> createState() => _HomeGlassState();
}

class _HomeGlassState extends State<HomeGlass>
    with SingleTickerProviderStateMixin {
  static const _drawingTime = Duration(milliseconds: 1600);

  /// Longest side of the photo here, in pixels. It is only looked at.
  static const _photoSide = 1600;

  GlassController? _glass;

  /// What is behind the glass now, as the owner knows it.
  ui.Image? _shownPhoto;
  SteamLook? _shownLook;

  /// The window as it was before the last change of photo, fading out.
  ui.Image? _before;
  final GlobalKey _window = GlobalKey();

  late final Ticker _finger = createTicker(_drawHeart);
  List<Offset> _heart = const [];
  int _drawn = 0;

  /// Where the heart was put.
  _Placing? _placing;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(HomeGlass old) {
    super.didUpdateWidget(old);
    if (widget.photo != old.photo) _load();
    if (widget.fog != old.fog) _glass?.fog = widget.fog;
    if (widget.look != old.look) {
      // The glass may not change while the page is being built.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _changeLook();
      });
    }
  }

  @override
  void dispose() {
    _finger.dispose();
    _glass?.dispose();
    _before?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final photo = widget.photo;
    final small = await _scaledDown(photo.clone());
    if (GlassShaders.ready == null) await GlassShaders.load();
    // Now the window can be copied, as nothing waits to be painted.
    await SchedulerBinding.instance.endOfFrame;
    // Yet another photo may have come in the meantime.
    if (!mounted || photo != widget.photo) return small.dispose();
    final look = widget.look;
    final glass = _glass;
    setState(() {
      if (glass == null) {
        _glass = GlassController(photo: small, isTouched: false)
          ..look = look.clone()
          ..fog = widget.fog;
      } else {
        _before?.dispose();
        _before = _picture();
        glass.changePhoto(small, look.clone());
        if (_placing case final placing?) _moveHeart(placing.view);
      }
    });
    _shownPhoto = photo;
    _shownLook = look;
  }

  ui.Image _picture() =>
      (_window.currentContext!.findRenderObject()! as RenderRepaintBoundary)
          .toImageSync(pixelRatio: MediaQuery.devicePixelRatioOf(context));

  void _changeLook() {
    final look = widget.look;
    // With another photo on its way, the steam comes with that.
    if (look == _shownLook || widget.photo != _shownPhoto) return;
    final glass = _glass!;
    final old = glass.look;
    glass.look = look.clone();
    old?.dispose();
    _shownLook = look;
  }

  /// [photo] at the size it is needed in here, in place of the original.
  static Future<ui.Image> _scaledDown(ui.Image photo) async {
    final scale = _photoSide / max(photo.width, photo.height);
    if (scale >= 1) return photo;
    final size = Size(
      (photo.width * scale).ceilToDouble(),
      (photo.height * scale).ceilToDouble(),
    );
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawImageRect(
      photo,
      Offset.zero & Size(photo.width.toDouble(), photo.height.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(size.width.toInt(), size.height.toInt());
    } finally {
      picture.dispose();
      photo.dispose();
    }
  }

  void _startHeart() {
    final glass = _glass;
    if (!mounted || glass == null || _placing != null) return;
    final view = context.size!;
    final placing = _placing = _place(view);
    _heart = [
      for (final point in heartIn(placing.area)) placing.onPhoto(point),
    ];
    glass
      ..brushSize = (placing.area.shortestSide * 0.15 - 8) / 52
      ..startStroke(_heart.first);
    _drawn = 1;
    if (MediaQuery.disableAnimationsOf(context)) {
      _heart.skip(1).forEach(glass.extendStroke);
      glass.endStroke();
    } else {
      _finger.start();
    }
  }

  _Placing _place(Size view) => _Placing(
    view: view,
    photo: _glass!.photoSize,
    area: widget.heartArea(view),
  );

  /// Keeps the heart, also one that is still being drawn, where it belongs on a
  /// window of size [view], with the photo that is there now.
  void _moveHeart(Size view) {
    final from = _placing!, to = _place(view);
    final growth = to.area.width / from.area.width;
    Offset move(Offset point) => to.onPhoto(
      to.area.center + (from.onView(point) - from.area.center) * growth,
    );
    _placing = to;
    _heart = _heart.map(move).toList();
    _glass!.moveDrawing(move, growth * from.scale / to.scale);
  }

  void _drawHeart(Duration elapsed) {
    final glass = _glass!;
    final share = min(1, elapsed.inMicroseconds / _drawingTime.inMicroseconds);
    final until = (Curves.easeInOut.transform(share.toDouble()) * _heart.length)
        .floor();
    while (_drawn < until) {
      glass.extendStroke(_heart[_drawn++]);
    }
    if (share == 1) {
      _finger.stop();
      glass.endStroke();
    }
  }

  @override
  Widget build(BuildContext context) {
    final glass = _glass;
    final before = _before;
    return AnimatedOpacity(
      opacity: glass == null ? 0 : 1,
      duration: const Duration(milliseconds: 500),
      onEnd: _startHeart,
      child: glass == null
          ? const SizedBox.expand()
          : IgnorePointer(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(
                    key: _window,
                    child: GravityListener(
                      glass: glass,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final view = constraints.biggest;
                          if (_placing case final placing?
                              when view != placing.view && !view.isEmpty) {
                            _moveHeart(view);
                          }
                          return GlassCanvas(
                            key: ObjectKey(glass.photo),
                            glass: glass,
                            fill: true,
                          );
                        },
                      ),
                    ),
                  ),
                  if (before != null)
                    TweenAnimationBuilder(
                      key: ObjectKey(before),
                      tween: Tween(begin: 1.0, end: 0.0),
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOut,
                      onEnd: () => setState(() {
                        _before?.dispose();
                        _before = null;
                      }),
                      // A RawImage does not repaint for another opacity.
                      builder: (context, opacity, child) =>
                          Opacity(opacity: opacity, child: child),
                      child: RawImage(image: before, fit: BoxFit.cover),
                    ),
                ],
              ),
            ),
    );
  }
}

/// How a photo fills a window, and where on that the heart goes.
class _Placing {
  _Placing({required this.view, required Size photo, required this.area})
    : scale = max(view.width / photo.width, view.height / photo.height),
      _photoCenter = photo.center(Offset.zero);

  final Size view;
  final Rect area;

  /// Window pixels per photo pixel.
  final double scale;
  final Offset _photoCenter;

  Offset onView(Offset point) =>
      view.center(Offset.zero) + (point - _photoCenter) * scale;

  Offset onPhoto(Offset point) =>
      _photoCenter + (point - view.center(Offset.zero)) / scale;
}

/// A heart as a finger draws it, from the notch round and back, as large as
/// fits in [area].
List<Offset> heartIn(Rect area) {
  const steps = 72;
  final unit = min(area.width / 32, area.height / 29);
  return [
    for (var i = 0; i <= steps; i++)
      if (i / steps * 2 * pi case final t)
        area.center +
            Offset(
                  16 * pow(sin(t), 3).toDouble(),
                  -2.5 -
                      (13 * cos(t) -
                          5 * cos(2 * t) -
                          2 * cos(3 * t) -
                          cos(4 * t)),
                ) *
                unit,
  ];
}
