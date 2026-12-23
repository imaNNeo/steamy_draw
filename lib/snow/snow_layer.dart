import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:steamy_draw/editor/engine/glass_mark.dart';
import 'package:steamy_draw/editor/engine/picture_image.dart';
import 'package:steamy_draw/snow/snow_crumbs.dart';
import 'package:steamy_draw/snow/snow_field.dart';
import 'package:steamy_draw/snow/snow_look.dart';
import 'package:steamy_draw/snow/snow_pictures.dart';
import 'package:steamy_draw/snow/snow_water.dart';

/// The snow on one photo: what lies, what falls, and the finger in it.
///
/// It has a size of its own, about that of a phone, so that it looks the same
/// on any photo and screen. Whatever goes in is in photo pixels all the same.
class SnowLayer {
  SnowLayer({
    required ui.Image photo,
    required this.look,
    required double thickness,
    Random? random,
    double side = _side,
    this.onPicture,
  }) : _random = random ?? Random(),
       soft = _softened(photo) {
    final width = photo.width.toDouble(), height = photo.height.toDouble();
    // Long photos are shown smaller, so what lies on them has to be larger.
    scale = min(side / min(width, height), side * 2.4 / max(width, height));
    size = ui.Size(width, height) * scale;
    cell = max(_cellSize, sqrt(size.width * size.height / _mostCells));
    field = SnowField(
      (size.width / cell).ceil(),
      (size.height / cell).ceil(),
      kind,
      depth: _depthFor(kind, thickness),
      tallness: tallness / cell,
      seed: _random.nextInt(200),
    );
    _crumbs = SnowCrumbs(field, kind, _random);
    _water = SnowWater(
      random: _random,
      heightAt: (place) => field.at(place.dx / cell, place.dy / cell),
      size: size,
      wetness: kind.wetness,
    );
    _refresh();
  }

  /// The shortest side of a photo in the snow's own pixels.
  static const _side = 390.0;

  /// Phones manage more than browsers in every frame.
  static const _cellSize = kIsWeb ? 1.61 : 1.28;
  static const _mostCells = kIsWeb ? 120000 : 190000;

  final SnowLook look;
  SnowKind get kind => look.kind;

  final Random _random;

  /// Called when a picture is ready that no frame was waiting for.
  final VoidCallback? onPicture;

  /// Its own pixels for each pixel of the photo, and the size in them.
  late final double scale;
  late final ui.Size size;

  /// How many of them a cell of the [field] takes.
  late final double cell;
  late final SnowField field;
  late final SnowCrumbs _crumbs;
  late final SnowWater _water;

  /// The photo out of focus, for the light that comes through thin snow.
  final ui.Image soft;

  /// Shrinking to a few pixels and enlarging that smoothly is blur enough.
  static ui.Image _softened(ui.Image photo) => drawImageSync(
    24,
    24,
    (canvas) => canvas.drawImageRect(
      photo,
      wholeOf(photo),
      const ui.Rect.fromLTWH(0, 0, 24, 24),
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    ),
  );

  List<Crumb> get crumbs => _crumbs.all;
  Iterable<MeltDrop> get drops => _water.drops;

  /// How far snow of height 1 stands out from the glass.
  double get tallness => (size.shortestSide * 0.115).clamp(34.0, 64.0);

  /// How thick it lies, 0 to 1. At 0.4 it is as thick as is usual for its kind.
  set thickness(double value) {
    field.depth = _depthFor(kind, value);
    _refresh();
  }

  static double _depthFor(SnowKind kind, double thickness) =>
      kind.depth *
      (thickness < 0.4
          ? ui.lerpDouble(0.35, 1, thickness / 0.4)!
          : ui.lerpDouble(1, 1.6, (thickness - 0.4) / 0.6)!);

  /// How many times the usual water comes out of it.
  set flow(double value) => _water.flow = value;

  // Steps --------------------------------------------------------------------

  /// The snow before each step that was taken, and after each one undone.
  final List<SavedSnow> _before = [], _undone = [];

  void undo() {
    _undone.add(field.save());
    _goTo(_before.removeLast());
  }

  void redo() {
    _before.add(field.save());
    _goTo(_undone.removeLast());
  }

  void forgetUndone() => _undone.clear();

  /// Takes back the step in progress, as if it never happened.
  void cancel() => _goTo(_before.removeLast());

  /// Snows it all in again, as a step.
  void snowIn() {
    _before.add(field.save());
    field.lieDown();
    _afterJump();
  }

  void _goTo(SavedSnow saved) {
    field.restore(saved);
    _afterJump();
  }

  void _afterJump() {
    _finger = null;
    _crumbs.all.clear();
    _water.coverUp();
    _refresh();
  }

  // The finger ---------------------------------------------------------------

  /// Where the finger is, where it was wiping last, and how fast it goes, in
  /// cells and seconds.
  ui.Offset? _finger;
  ui.Offset _speed = ui.Offset.zero;
  double _radius = 1;
  double _untilTick = 0, _untilMelt = 0;
  final List<ui.Offset> _way = [];
  final Stopwatch _sinceMove = Stopwatch();

  /// Up to where the snow is wiped: halfway to the last place of the finger.
  ui.Offset _wiped = ui.Offset.zero;

  double get _cellsPerPixel => scale / cell;

  /// Starts a line of a [width] at a place, as a step.
  void touch(ui.Offset at, {required double width}) {
    _before.add(field.save());
    // Less than this would fall through between the cells.
    _radius = max(2.2, width / 2 * _cellsPerPixel);
    final finger = _finger = _wiped = at * _cellsPerPixel;
    _speed = ui.Offset.zero;
    _way
      ..clear()
      ..add(finger);
    _sinceMove
      ..reset()
      ..start();
    field.wipe(finger.dx, finger.dy, finger.dx, finger.dy, _radius);
    _lookFrom(at);
    _refresh();
  }

  /// Wipes on to a place. With [isFelt] the phone answers to the finger.
  void wipe(ui.Offset at, {bool isFelt = false}) {
    final from = _finger;
    if (from == null) return;
    final to = at * _cellsPerPixel;
    final way = to - from;
    if (way.distance < 0.2) return;
    final seconds = max(_sinceMove.elapsedMicroseconds / 1e6, 0.004);
    _sinceMove.reset();
    _speed = ui.Offset.lerp(_speed, way / seconds, 0.5)!;
    final ahead = to + way / way.distance * _radius * 0.8;
    final snow = (field.at(ahead.dx, ahead.dy) / field.depth).clamp(0.0, 1.0);
    final loose = _wipeRound(from, to);
    _crumbs.fly(to.dx, to.dy, _speed.dx, _speed.dy, _radius, loose);
    _finger = to;
    if ((to - _way.last).distance > _radius) _way.add(to);
    _untilMelt -= way.distance * cell;
    if (_untilMelt < 0) {
      _untilMelt = 9;
      _water.melt(to * cell, _radius * cell);
    }
    _untilTick -= way.distance * cell;
    if (isFelt && _untilTick < 0 && snow > 0.3) {
      _untilTick = 26;
      HapticFeedback.selectionClick();
    }
    _lookFrom(at);
  }

  /// Wipes on in a curve, bent at [corner]. A quick finger is only seen at a
  /// few places, and straight lines between them would show.
  double _wipeRound(ui.Offset corner, ui.Offset to) {
    final start = _wiped, end = (corner + to) / 2;
    final way = (corner - start).distance + (end - corner).distance;
    final parts = (way / 6).ceil().clamp(1, 40);
    var loose = 0.0;
    for (var i = 1; i <= parts; i++) {
      final t = i / parts;
      final next =
          start * ((1 - t) * (1 - t)) +
          corner * (2 * t * (1 - t)) +
          end * (t * t);
      loose += field.wipe(_wiped.dx, _wiped.dy, next.dx, next.dy, _radius);
      _wiped = next;
    }
    return loose;
  }

  void lift() {
    final finger = _finger;
    if (finger == null) return;
    _finger = null;
    field.wipe(_wiped.dx, _wiped.dy, finger.dx, finger.dy, _radius);
    _loosen(_way, _radius);
  }

  /// Some of what was piled up along [way] is too heavy to stay.
  void _loosen(List<ui.Offset> way, double radius) {
    _water.drip([for (final place in way) place * cell]);
    final count = min(3, 1 + way.length ~/ 16);
    for (final place in ([...way]..shuffle(_random)).take(count)) {
      if (crumbs.where((c) => c.sort == CrumbSort.clump).length >= 5) break;
      // Down to the pile under the line.
      for (var down = 0.9; down < 1.6; down += 0.15) {
        final y = place.dy + radius * down;
        if (field.at(place.dx, y) > field.depth * 1.1) {
          _crumbs.drop(place.dx, y, radius);
          break;
        }
      }
    }
  }

  // Text ---------------------------------------------------------------------

  /// Presses the letters of [text] into the snow, as a step.
  void write(TextMark text) {
    _before.add(field.save());
    _press(text);
  }

  /// The same for text that has just been written, but is now elsewhere.
  void rewrite(TextMark text) {
    field.restore(_before.last);
    _water.coverUp();
    _press(text);
  }

  void _press(TextMark text) {
    field.pressIn([
      for (final outline in text.shape.outlines)
        [for (final point in outline) text.toPhoto(point) * _cellsPerPixel],
    ], text.width / 2 * _cellsPerPixel);
    _refresh();
  }

  /// The text is there to stay, so snow and water come off it.
  void leave(TextMark text) {
    final radius = max(2.2, text.width / 2 * _cellsPerPixel);
    final low = [
      for (final place in text.dripSources(const ui.Offset(0, 1)))
        place * _cellsPerPixel,
    ];
    if (low.isEmpty) return;
    for (final place in low) {
      _water.melt(place * cell, radius * cell);
    }
    _loosen(low, radius);
  }

  /// Does again, at once, what was done on another layer. [isGoingOn] leaves
  /// the finger where the line ends.
  void repeat(GlassMark mark, {bool isGoingOn = false}) {
    switch (mark) {
      case StrokeMark(:final points, :final width):
        touch(points.first, width: width);
        for (final point in points.skip(1)) {
          final to = point * _cellsPerPixel;
          _wipeRound(_finger!, to);
          _finger = to;
        }
        if (isGoingOn) return _refresh();
        final end = _finger!;
        field.wipe(_wiped.dx, _wiped.dy, end.dx, end.dy, _radius);
        _finger = null;
      case TextMark():
        write(mark);
    }
    while (!field.isResting) {
      field.settle();
    }
    _refresh();
  }

  // Time ---------------------------------------------------------------------

  /// Where the eye is, and where it goes. Seeing the sides of the snow shift is
  /// what makes it look thick.
  ui.Offset eye = ui.Offset.zero;
  ui.Offset _eyeGoal = ui.Offset.zero;

  /// Looks a bit from the side of [at], a place on the photo.
  void _lookFrom(ui.Offset at) {
    double aside(double share) => (0.5 - share).clamp(-0.5, 0.5) * 0.5;
    _eyeGoal = ui.Offset(
      aside(at.dx * scale / size.width),
      aside(at.dy * scale / size.height),
    );
  }

  /// How far snow of height 1 seems to be moved at a place. As in
  /// `shaders/snow.frag`.
  ui.Offset _leanAt(ui.Offset place) => ui.Offset(
    ((place.dx / size.width - 0.5) * 0.55 + eye.dx) * tallness,
    ((place.dy / size.height - 0.5) * 0.55 + eye.dy) * tallness,
  );

  /// Share of the pixels that this phone can keep up with, 0.3 to 1.
  static double get quality => _quality;
  static double _quality = 1;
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
      !field.isResting ||
      crumbs.isNotEmpty ||
      _water.isMoving ||
      (eye - _eyeGoal).distance > 0.002;

  /// Moves everything on after a frame that took this long.
  void tick(double frameSeconds) {
    if (!isMoving) return;
    _keepUp(frameSeconds);
    // After a pause, the snow goes on from where it was.
    final seconds = frameSeconds.clamp(0.001, 0.04);
    eye = ui.Offset.lerp(eye, _eyeGoal, 1 - exp(-seconds / 0.35))!;
    _crumbs.move(seconds);
    _water.move(seconds, _leanAt);
    field.settle();
    _refresh();
  }

  // The picture --------------------------------------------------------------

  /// The [field] as a picture, and its highest snow. It may be a frame behind,
  /// and there is none at first.
  ({ui.Image field, double most})? get picture => _picture;
  ({ui.Image field, double most})? _picture;
  bool _isDrawingPicture = false;
  static bool _canShowAtOnce = !kIsWeb;

  /// Done once the [picture] shows all that has happened so far.
  Future<void> get settled async {
    while (_isDrawingPicture || field.hasChanged) {
      _refresh();
      await _drawing;
    }
  }

  Future<void>? _drawing;

  void _refresh() {
    if (!field.hasChanged || _isDrawingPicture || _isDisposed) return;
    _drawing = _draw();
  }

  Future<void> _draw() async {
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
    onPicture?.call();
    // Whatever happened meanwhile.
    _refresh();
  }

  void _show(ui.Image image, double most) {
    _picture?.field.dispose();
    _picture = (field: image, most: most);
  }

  bool _isDisposed = false;

  void dispose() {
    _isDisposed = true;
    _picture?.field.dispose();
    soft.dispose();
  }
}
