import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:steamy_draw/snow/snow_crumbs.dart';
import 'package:steamy_draw/snow/snow_field.dart';
import 'package:steamy_draw/snow/snow_kind.dart';
import 'package:steamy_draw/snow/snow_pictures.dart';
import 'package:steamy_draw/snow/snow_water.dart';
import 'package:steamy_draw/snow/sound/snow_sound.dart';

/// Tells the painter that a new frame is due.
class _Frames extends ChangeNotifier {
  void next() => notifyListeners();
}

/// The snow on one screen: what lies, what falls, and the finger in it.
class SnowController extends ChangeNotifier {
  SnowController({Random? random, SnowSound? sound})
    : _random = random ?? Random(),
      _sound = sound ?? SnowSound();

  final Random _random;
  final SnowSound _sound;

  /// Every frame of moving snow. Only the picture listens to it, not buttons.
  final _Frames _frames = _Frames();
  Listenable get frames => _frames;

  /// About as many cells as a phone can move about in every frame.
  static const _cells = kIsWeb ? 120000 : 190000;
  static const _mostUndo = 20;

  SnowKind _kind = SnowKind.powder;
  SnowField? _field;
  SnowCrumbs? _crumbs;
  SnowWater? _water;
  ui.Size _size = ui.Size.zero;
  double _cell = 1;
  int _seed = 1;

  SnowKind get kind => _kind;
  ui.Size get size => _size;

  /// Screen pixels that a cell takes.
  double get cell => _cell;
  List<Crumb> get crumbs => _crumbs?.all ?? const [];
  Iterable<MeltDrop> get drops => _water?.drops ?? const [];

  /// Screen pixels that snow of height 1 stands out from the glass.
  double get tallness => (_size.shortestSide * 0.115).clamp(34.0, 64.0);

  /// The field as a picture, and its highest snow. It may be a frame behind.
  ({ui.Image field, double most})? get picture => _picture;
  ({ui.Image field, double most})? _picture;
  bool _isDrawingPicture = false;
  static bool _canShowAtOnce = !kIsWeb;

  final List<Uint16List> _before = [];
  bool get canUndo => _before.isNotEmpty;

  /// Radius of the fingertip in screen pixels, from 0 (thin) to 1 (thick).
  double brush = 0.45;
  double get _radius => ui.lerpDouble(7, 34, brush)! / _cell;

  bool get hasSound => _sound.isAvailable;
  bool _isLoud = true;
  bool get isLoud => _isLoud;
  set isLoud(bool value) {
    _isLoud = value;
    if (!value) _sound.stop();
    notifyListeners();
  }

  double get depth => _field?.depth ?? _kind.depth;
  set depth(double value) {
    _field?.depth = value;
    _refresh();
    notifyListeners();
  }

  /// Snows in the whole screen again.
  void snowIn({SnowKind? kind, ui.Size? size}) {
    if (size != null) {
      // Rounding of pixels is no reason to lose a drawing.
      if ((size.width - _size.width).abs() < 1 &&
              (size.height - _size.height).abs() < 1 ||
          size.isEmpty) {
        return;
      }
      _size = size;
      _cell = sqrt(size.width * size.height / _cells);
    }
    if (kind != null) _kind = kind;
    if (_size.isEmpty) return;
    _finger = null;
    _before.clear();
    final field = _field = SnowField(
      (_size.width / _cell).ceil(),
      (_size.height / _cell).ceil(),
      _kind,
      tallness: tallness / _cell,
      seed: _seed++,
    );
    // The last cells may stick out, which nobody can see.
    _crumbs = SnowCrumbs(field, _kind, _random);
    _water = SnowWater(
      random: _random,
      heightAt: (place) => field.at(place.dx / _cell, place.dy / _cell),
      size: _size,
      wetness: _kind.wetness,
    );
    _refresh();
  }

  /// The same, told to everybody. Not while building.
  void startOver({SnowKind? kind}) {
    snowIn(kind: kind);
    notifyListeners();
  }

  void undo() {
    if (_before.isEmpty) return;
    _finger = null;
    _field!.restore(_before.removeLast());
    _crumbs!.all.clear();
    _water!.coverUp();
    _refresh();
    notifyListeners();
  }

  // The finger ---------------------------------------------------------------

  /// Where the finger is, where it was wiping last, and how fast it goes, in
  /// cells and seconds.
  ui.Offset? _finger;
  ui.Offset _speed = ui.Offset.zero;
  double _untilTick = 0, _untilMelt = 0;
  final List<ui.Offset> _way = [];

  void touch(ui.Offset at) {
    final field = _field;
    if (field == null) return;
    _before.add(field.save());
    if (_before.length > _mostUndo) _before.removeAt(0);
    final finger = _finger = at / _cell;
    _speed = ui.Offset.zero;
    _wiped = finger;
    _way
      ..clear()
      ..add(finger);
    if (_isLoud) _sound.start(_kind);
    field.wipe(finger.dx, finger.dy, finger.dx, finger.dy, _radius);
    lookFrom(at);
    notifyListeners();
  }

  void wipe(ui.Offset at, double seconds) {
    final field = _field, from = _finger;
    if (field == null || from == null) return;
    final to = at / _cell;
    final way = to - from;
    if (way.distance < 0.2) return;
    _speed = ui.Offset.lerp(_speed, way / max(seconds, 0.004), 0.5)!;
    final radius = _radius;
    final ahead = to + way / way.distance * radius * 0.8;
    final snow = (field.at(ahead.dx, ahead.dy) / field.depth).clamp(0.0, 1.0);
    final loose = _wipeRound(from, to, radius);
    _crumbs!.fly(to.dx, to.dy, _speed.dx, _speed.dy, radius, loose);
    _finger = to;
    if ((to - _way.last).distance > radius) _way.add(to);
    _untilMelt -= way.distance * _cell;
    if (_untilMelt < 0) {
      _untilMelt = 9;
      _water!.melt(at, radius * _cell);
    }
    if (_isLoud) {
      _sound.rub(_speed.distance * _cell / 900, snow);
    }
    _untilTick -= way.distance * _cell;
    if (_untilTick < 0 && snow > 0.3) {
      _untilTick = 26;
      HapticFeedback.selectionClick();
    }
    lookFrom(at);
  }

  /// Up to where the snow is wiped: halfway to the last place of the finger.
  ui.Offset _wiped = ui.Offset.zero;

  /// Wipes on in a curve, bent at [corner]. A quick finger is only seen at a
  /// few places, and straight lines between them would show.
  double _wipeRound(ui.Offset corner, ui.Offset to, double radius) {
    final start = _wiped, end = (corner + to) / 2;
    final way = (corner - start).distance + (end - corner).distance;
    final parts = (way / 6).ceil().clamp(1, 12);
    var loose = 0.0;
    for (var i = 1; i <= parts; i++) {
      final t = i / parts;
      final next =
          start * ((1 - t) * (1 - t)) +
          corner * (2 * t * (1 - t)) +
          end * (t * t);
      loose += _field!.wipe(_wiped.dx, _wiped.dy, next.dx, next.dy, radius);
      _wiped = next;
    }
    return loose;
  }

  void lift() {
    final finger = _finger;
    if (finger == null) return;
    _finger = null;
    _sound.stop();
    _field!.wipe(_wiped.dx, _wiped.dy, finger.dx, finger.dy, _radius);
    _water!.drip([for (final place in _way) place * _cell]);
    // Some of what was piled up is too heavy to stay.
    final field = _field!, crumbs = _crumbs!;
    final radius = _radius;
    final count = min(3, 1 + _way.length ~/ 16);
    for (final place in ([..._way]..shuffle(_random)).take(count)) {
      if (crumbs.all.where((c) => c.sort == CrumbSort.clump).length >= 5) break;
      // Down to the pile under the line.
      for (var down = 0.9; down < 1.6; down += 0.15) {
        final y = place.dy + radius * down;
        if (field.at(place.dx, y) > field.depth * 1.1) {
          crumbs.drop(place.dx, y, radius);
          break;
        }
      }
    }
  }

  // Time ---------------------------------------------------------------------

  /// Where the eye is, and where it goes. Seeing the sides of the snow shift is
  /// what makes it look thick.
  ui.Offset eye = ui.Offset.zero;
  ui.Offset _eyeGoal = ui.Offset.zero;

  /// Looks a bit from the side of [at], a place on the screen.
  void lookFrom(ui.Offset at) {
    if (_size.isEmpty) return;
    _eyeGoal = ui.Offset(
      (0.5 - at.dx / _size.width) * 0.5,
      (0.5 - at.dy / _size.height) * 0.5,
    );
  }

  /// How far snow of height 1 seems to be moved at a place. As in
  /// `shaders/snow.frag`.
  ui.Offset _leanAt(ui.Offset place) => ui.Offset(
    ((place.dx / _size.width - 0.5) * 0.55 + eye.dx) * tallness,
    ((place.dy / _size.height - 0.5) * 0.55 + eye.dy) * tallness,
  );

  /// Share of the pixels that the phone can keep up with, 0.3 to 1.
  double get quality => _quality;
  double _quality = 1;
  double _lateness = 0;
  int _framesTimed = 0;

  /// Snow that lags behind the finger feels worse than snow that is less sharp.
  void _keepUp(double seconds) {
    _framesTimed++;
    // The first frames are slow on any phone.
    if (_framesTimed < 20 || _quality <= 0.3) return;
    _lateness = ui.lerpDouble(_lateness, seconds, 0.08)!;
    if (_lateness > 0.027) {
      _quality = max(0.3, _quality * 0.72);
      _lateness = 0;
      _framesTimed = 0;
    }
  }

  /// Whether there is anything for [tick] to do.
  bool get isMoving =>
      !(_field?.isResting ?? true) ||
      crumbs.isNotEmpty ||
      (_water?.isMoving ?? false) ||
      (eye - _eyeGoal).distance > 0.002;

  /// Moves everything on after a frame that took this long. Does nothing at all
  /// once the snow lies still.
  void tick(double frameSeconds) {
    final field = _field;
    if (field == null || !isMoving) return;
    _keepUp(min(frameSeconds, 0.1));
    // After a pause, the snow goes on from where it was.
    final seconds = frameSeconds.clamp(0.001, 0.04);
    eye = ui.Offset.lerp(eye, _eyeGoal, 1 - exp(-seconds / 0.35))!;
    if (_finger != null) {
      // A finger that rests makes no sound.
      _speed *= exp(-seconds / 0.08);
      if (_isLoud && _speed.distance * _cell < 60) _sound.stop();
    }
    _crumbs!.move(seconds);
    _water!.move(seconds, _leanAt);
    field.settle();
    _refresh();
    _frames.next();
  }

  Future<void> _refresh() async {
    final field = _field;
    if (field == null || !field.hasChanged || _isDrawingPicture) return;
    field.paint();
    final most = field.most;
    if (_canShowAtOnce) {
      // In this very frame, so that the snow keeps up with the finger.
      try {
        final image = ui.decodeImageFromPixelsSync(
          field.pixels,
          field.width,
          field.height * 2,
          ui.PixelFormat.rgba8888,
        );
        return _show(image, most);
      } catch (_) {
        // Only Impeller can, and some old phones don't paint with it.
        _canShowAtOnce = false;
      }
    }
    _isDrawingPicture = true;
    final image = await imageFromPixels(
      field.pixels,
      field.width,
      field.height * 2,
    );
    _isDrawingPicture = false;
    if (_isDisposed) return image.dispose();
    _show(image, most);
    // Whatever happened meanwhile.
    return _refresh();
  }

  void _show(ui.Image image, double most) {
    _picture?.field.dispose();
    _picture = (field: image, most: most);
    _frames.next();
  }

  bool _isDisposed = false;

  @override
  void dispose() {
    _isDisposed = true;
    _picture?.field.dispose();
    _sound.dispose();
    _frames.dispose();
    super.dispose();
  }
}
