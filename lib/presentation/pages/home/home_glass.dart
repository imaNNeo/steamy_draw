import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_shaders.dart';
import 'package:steamy_draw/editor/engine/steam_look.dart';
import 'package:steamy_draw/editor/widgets/glass_canvas.dart';
import 'package:steamy_draw/editor/widgets/gravity_listener.dart';

/// A steamed up window on which a heart draws itself, to show what the app does.
/// Another [photo] first shows clear, and then steams up.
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

  /// The steam on it, if it is there yet. Stays with the owner too.
  final SteamLook? look;

  /// How thick the steam is, 0 to 1.
  final double fog;

  /// Where on the widget the heart goes, given the size of the widget.
  final Rect Function(Size size) heartArea;

  @override
  State<HomeGlass> createState() => _HomeGlassState();
}

class _HomeGlassState extends State<HomeGlass> {
  /// The photo on show is last. Those before it are still being covered.
  late final List<ui.Image> _photos = [widget.photo];

  @override
  void didUpdateWidget(HomeGlass old) {
    super.didUpdateWidget(old);
    if (widget.photo != old.photo) _photos.add(widget.photo);
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      for (final photo in _photos)
        _Window(
          key: ObjectKey(photo),
          photo: photo,
          // What is being covered stays as it is.
          look: photo == widget.photo ? widget.look : null,
          fog: widget.fog,
          heartArea: widget.heartArea,
          onCovering: () =>
              setState(() => _photos.removeRange(0, _photos.indexOf(photo))),
        ),
    ],
  );
}

class _Window extends StatefulWidget {
  const _Window({
    super.key,
    required this.photo,
    required this.look,
    required this.fog,
    required this.heartArea,
    required this.onCovering,
  });

  final ui.Image photo;
  final SteamLook? look;
  final double fog;
  final Rect Function(Size size) heartArea;

  /// Called when nothing behind the window can be seen any more.
  final VoidCallback onCovering;

  @override
  State<_Window> createState() => _WindowState();
}

class _WindowState extends State<_Window> with SingleTickerProviderStateMixin {
  static const _drawingTime = Duration(milliseconds: 1600);

  /// Longest side of the photo here, in pixels. It is only looked at.
  static const _photoSide = 1600;

  GlassController? _glass;
  SteamLook? _shownLook;
  bool _steamed = false;
  late final Ticker _finger = createTicker(_drawHeart);
  List<Offset> _heart = const [];
  int _drawn = 0;

  /// What the widget measured when the heart was drawn.
  Size? _heartView;
  Timer? _redraw;

  @override
  void initState() {
    super.initState();
    _load(widget.photo.clone());
  }

  @override
  void didUpdateWidget(_Window old) {
    super.didUpdateWidget(old);
    if (widget.fog != old.fog) _glass?.fog = widget.fog;
    if (widget.look != old.look) {
      // The glass may not change while the page is being built.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _steamUp();
      });
    }
  }

  @override
  void dispose() {
    _redraw?.cancel();
    _finger.dispose();
    _glass?.dispose();
    super.dispose();
  }

  Future<void> _load(ui.Image original) async {
    final photo = await _scaledDown(original);
    if (GlassShaders.ready == null) await GlassShaders.load();
    if (!mounted) return photo.dispose();
    setState(() => _glass = GlassController(photo: photo)..fog = widget.fog);
    // The clear photo has to be on screen before the steam can come over it.
    await SchedulerBinding.instance.endOfFrame;
    if (mounted) _steamUp();
  }

  void _steamUp() {
    final glass = _glass, look = widget.look;
    if (glass == null || look == null || _shownLook == look) return;
    final old = glass.look;
    glass.look = look.clone();
    old?.dispose();
    _shownLook = look;
    if (!_steamed) setState(() => _steamed = true);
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
    if (!mounted || glass == null || glass.marks.isNotEmpty) return;
    final view = context.size!;
    _heartView = view;
    final area = widget.heartArea(view);
    final corner = glass.visibleArea.topLeft;
    _heart = [
      for (final point in heartIn(area)) corner + point / glass.viewScale,
    ];
    glass
      ..brushSize = (area.shortestSide * 0.15 - 8) / 52
      ..startStroke(_heart.first);
    _drawn = 1;
    if (MediaQuery.disableAnimationsOf(context)) {
      _heart.skip(1).forEach(glass.extendStroke);
      glass.endStroke();
    } else {
      _finger.start();
    }
  }

  /// Draws the heart anew where it belongs now that the widget got another size,
  /// as soon as that stays.
  void _onResized() {
    if (!mounted || context.size == _heartView) return;
    _heartView = context.size;
    _finger.stop();
    _glass!
      ..cancelStroke()
      ..clear();
    _redraw?.cancel();
    _redraw = Timer(const Duration(milliseconds: 200), _startHeart);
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
    return AnimatedOpacity(
      opacity: glass == null ? 0 : 1,
      duration: const Duration(milliseconds: 350),
      onEnd: widget.onCovering,
      child: glass == null
          ? const SizedBox.expand()
          : IgnorePointer(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RawImage(image: glass.photo, fit: BoxFit.cover),
                  AnimatedOpacity(
                    opacity: _steamed ? 1 : 0,
                    duration: const Duration(milliseconds: 900),
                    curve: const Interval(0.4, 1, curve: Curves.easeInOut),
                    onEnd: _startHeart,
                    child: GravityListener(
                      glass: glass,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          if (_heartView case final view?
                              when view != constraints.biggest) {
                            SchedulerBinding.instance.addPostFrameCallback(
                              (_) => _onResized(),
                            );
                          }
                          return GlassCanvas(glass: glass, fill: true);
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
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
