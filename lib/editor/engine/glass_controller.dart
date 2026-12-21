import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:steamy_draw/editor/engine/glass_mark.dart';
import 'package:steamy_draw/editor/engine/steam_look.dart';

/// The state of one steamy photo: what is drawn on it and what is running down.
class GlassController extends ChangeNotifier {
  GlassController({required this.photo, Random? random})
    : _random = random ?? Random();

  final ui.Image photo;
  final Random _random;

  final List<GlassMark> _marks = [];
  final List<GlassMark> _undone = [];

  SteamLook? _look;
  double _fog = 0.75;
  double _brushSize = 0.5;
  Offset _gravity = const Offset(0, 1);

  Size get photoSize => Size(photo.width.toDouble(), photo.height.toDouble());

  List<GlassMark> get marks => List.unmodifiable(_marks);

  bool get canUndo => _marks.isNotEmpty;
  bool get canRedo => _undone.isNotEmpty;

  SteamLook? get look => _look;
  set look(SteamLook? value) {
    _look = value;
    notifyListeners();
  }

  /// How thick the steam is, 0 to 1.
  double get fog => _fog;
  set fog(double value) {
    _fog = value.clamp(0, 1);
    notifyListeners();
  }

  /// Fingertip size, 0 (thin) to 1 (thick).
  double get brushSize => _brushSize;
  set brushSize(double value) {
    _brushSize = value.clamp(0, 1);
    notifyListeners();
  }

  /// Width of the next stroke in photo pixels.
  double get strokeWidth =>
      photoSize.shortestSide * ui.lerpDouble(0.02, 0.14, _brushSize)!;

  /// Unit vector pointing down on the glass.
  Offset get gravity => _gravity;
  set gravity(Offset value) {
    if (value.distance > 0) {
      _gravity = value / value.distance;
    }
  }

  // Drawing ------------------------------------------------------------------

  void startStroke(Offset point) {
    _undone.clear();
    _marks.add(StrokeMark(width: strokeWidth, start: point));
    notifyListeners();
  }

  void extendStroke(Offset point) {
    final mark = _marks.lastOrNull;
    if (mark is! StrokeMark) return;
    if ((point - mark.points.last).distance < photoSize.shortestSide * 0.002) {
      return;
    }
    mark.points.add(point);
    notifyListeners();
  }

  void endStroke() {
    final mark = _marks.lastOrNull;
    if (mark is StrokeMark) {
      startDripping(mark);
    }
  }

  /// Takes back the stroke in progress, as if it never happened.
  void cancelStroke() {
    if (_marks.lastOrNull is StrokeMark) {
      _marks.removeLast();
      notifyListeners();
    }
  }

  /// Adds a finished [mark] in one step.
  void addMark(GlassMark mark) {
    _undone.clear();
    _marks.add(mark);
    startDripping(mark);
    notifyListeners();
  }

  void undo() {
    if (!canUndo) return;
    _undone.add(_marks.removeLast());
    notifyListeners();
  }

  void redo() {
    if (!canRedo) return;
    _marks.add(_undone.removeLast());
    notifyListeners();
  }

  /// Steams the whole glass up again.
  void clear() {
    _marks.clear();
    _undone.clear();
    notifyListeners();
  }

  // Water --------------------------------------------------------------------

  bool get hasRunningDrops =>
      _marks.any((m) => m.drops.any((d) => d.isRunning));

  void startDripping(GlassMark mark) {
    final sources = mark.dripSources;
    if (sources.isEmpty) return;
    final unit = photoSize.shortestSide;
    var length = 0.0;
    for (var i = 1; i < sources.length; i++) {
      length += (sources[i] - sources[i - 1]).distance;
    }
    final count = min(7, 1 + (length / (unit * 0.35)).floor());
    for (var i = 0; i < count; i++) {
      final source = sources[_random.nextInt(sources.length)];
      mark.drops.add(
        Drop(
          start: source + _gravity * mark.dripOffset,
          radius: unit * (0.006 + _random.nextDouble() * 0.008),
          distanceLeft: unit * (0.08 + _random.nextDouble() * 0.5),
        )..pause = _random.nextDouble() * 1.2,
      );
    }
    notifyListeners();
  }

  /// Moves the water on by [seconds].
  void tick(double seconds) {
    final unit = photoSize.shortestSide;
    final bounds = (Offset.zero & photoSize).inflate(unit * 0.03);
    var moved = false;
    for (final mark in _marks) {
      for (final drop in mark.drops) {
        if (!drop.isRunning) continue;
        moved = true;
        if (drop.pause > 0) {
          drop.pause -= seconds;
          continue;
        }
        // Drops stick, gather and let go again rather than fall evenly.
        if (_random.nextDouble() < seconds * 0.9) {
          drop.pause = 0.1 + _random.nextDouble() * 0.6;
          drop.speed *= 0.3;
          continue;
        }
        drop.speed = min(unit * 0.45, drop.speed + unit * 0.5 * seconds);
        final step = min(drop.speed * seconds, drop.distanceLeft);
        final sway =
            Offset(-_gravity.dy, _gravity.dx) *
            ((_random.nextDouble() - 0.5) * step * 0.35);
        drop.trail.add(drop.head + _gravity * step + sway);
        drop.distanceLeft -= step;
        if (drop.distanceLeft < 0.01 || !bounds.contains(drop.head)) {
          drop.distanceLeft = 0;
        }
      }
    }
    if (moved) notifyListeners();
  }

  @override
  void dispose() {
    _look?.dispose();
    photo.dispose();
    super.dispose();
  }
}
