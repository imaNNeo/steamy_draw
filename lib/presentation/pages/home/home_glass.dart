import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_shaders.dart';
import 'package:steamy_draw/editor/engine/steam_look.dart';
import 'package:steamy_draw/editor/widgets/floating_styles.dart';
import 'package:steamy_draw/editor/widgets/glass_canvas.dart';
import 'package:steamy_draw/editor/widgets/gravity_listener.dart';
import 'package:steamy_draw/resources.dart';
import 'package:steamy_draw/utils/images.dart';

/// A steamed up window to play with. A heart draws itself on it first.
class HomeGlass extends StatefulWidget {
  const HomeGlass({
    super.key,
    required this.photo,
    required this.steam,
    required this.heartArea,
  });

  final Background photo;
  final Steam steam;

  /// Where on the widget the heart goes, given the size of the widget.
  final Rect Function(Size size) heartArea;

  @override
  State<HomeGlass> createState() => _HomeGlassState();
}

class _HomeGlassState extends State<HomeGlass>
    with SingleTickerProviderStateMixin {
  static const _drawingTime = Duration(milliseconds: 1600);

  GlassController? _glass;
  late final Ticker _finger = createTicker(_drawHeart);
  List<Offset> _heart = const [];
  int _drawn = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _finger.dispose();
    _glass?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final ui.Image photo;
    try {
      photo = await loadUiImage(widget.photo.image);
    } catch (_) {
      return; // The page works without.
    }
    if (GlassShaders.ready == null) await GlassShaders.load();
    if (!mounted) return photo.dispose();
    final glass = GlassController(photo: photo)..brushSize = 0.6;
    setState(() => _glass = glass);
    try {
      final look = await SteamLook.load(
        widget.steam,
        landscape: photo.width >= photo.height,
      );
      if (!mounted) return look.dispose();
      glass.look = look;
    } catch (_) {
      return;
    }
    SchedulerBinding.instance.addPostFrameCallback((_) => _startHeart());
  }

  void _startHeart() {
    final glass = _glass;
    if (!mounted || glass == null || glass.marks.isNotEmpty) return;
    final view = context.size!;
    final area = widget.heartArea(view);
    final corner = glass.visibleArea.topLeft;
    _heart = [
      for (final point in heartIn(area)) corner + point / glass.viewScale,
    ];
    // The line suits the size of the heart. Later ones are a fingertip wide.
    final fingertip = glass.brushSize;
    glass
      ..brushSize = (area.shortestSide * 0.15 - 8) / 52
      ..startStroke(_heart.first)
      ..brushSize = fingertip;
    _drawn = 1;
    if (MediaQuery.disableAnimationsOf(context)) {
      _heart.skip(1).forEach(glass.extendStroke);
      glass.endStroke();
    } else {
      _finger.start();
    }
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

  /// The user takes over: the heart stays as far as it got.
  void _onTouch(PointerDownEvent event) {
    if (_finger.isActive) _finger.stop();
  }

  @override
  Widget build(BuildContext context) {
    final glass = _glass;
    return AnimatedOpacity(
      opacity: glass == null ? 0 : 1,
      duration: const Duration(milliseconds: 400),
      child: glass == null
          ? const SizedBox.expand()
          : Listener(
              onPointerDown: _onTouch,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  GravityListener(
                    glass: glass,
                    child: GlassCanvas(glass: glass, fill: true),
                  ),
                  SafeArea(
                    minimum: const EdgeInsets.all(12),
                    child: Align(
                      alignment: AlignmentDirectional.topEnd,
                      child: _steamUpButton(glass),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  /// Appears once the user has drawn something next to the heart.
  Widget _steamUpButton(GlassController glass) => ListenableBuilder(
    listenable: glass,
    builder: (context, _) => glass.marks.length < 2
        ? const SizedBox.shrink()
        : IconButton(
            tooltip: AppTexts.startOver,
            style: FloatingStyles.round,
            icon: const Icon(Icons.refresh),
            onPressed: glass.clear,
          ),
  );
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
