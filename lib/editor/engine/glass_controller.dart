import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:steamy_draw/editor/engine/drop.dart';
import 'package:steamy_draw/editor/engine/finger_text.dart';
import 'package:steamy_draw/editor/engine/glass_backdrop.dart';
import 'package:steamy_draw/editor/engine/glass_mark.dart';
import 'package:steamy_draw/editor/engine/steam_look.dart';

/// Tells that something moved on the glass, which happens in every frame.
class Movement extends ChangeNotifier {
  void _happened() => notifyListeners();
}

/// The state of one steamy photo: what is drawn on it and what is running down.
class GlassController extends ChangeNotifier {
  GlassController({required this._photo, Random? random})
    : _random = random ?? Random();

  ui.Image _photo;
  final Random _random;

  /// Tells of the finger moving on and the water running. Only the glass needs
  /// to know, so the buttons and sliders are left alone meanwhile.
  final Movement movement = Movement();

  final List<GlassMark> _marks = [];

  /// The drawings that were started over from. Starting over leaves the glass
  /// empty, so with nothing left to undo on it, that is the last step taken.
  final List<List<GlassMark>> _startedOver = [];

  /// What a redo puts back, last undone last. Null is starting over.
  final List<GlassMark?> _undone = [];

  StrokeMark? _activeStroke;
  TextMark? _textDraft;

  SteamLook? _look;
  GlassBackdrop? _backdrop;
  double _fog = 0.6;
  double _brushSize = 0.5;
  Offset _gravity = const Offset(0, 1);

  ui.Image get photo => _photo;
  Size get photoSize => Size(photo.width.toDouble(), photo.height.toDouble());

  List<GlassMark> get marks => List.unmodifiable(_marks);

  bool get canUndo => _marks.isNotEmpty || _startedOver.isNotEmpty;
  bool get canRedo =>
      _undone.isNotEmpty && _activeStroke == null && _textDraft == null;

  SteamLook? get look => _look;
  set look(SteamLook? value) {
    _look = value;
    _backdrop?.dispose();
    _backdrop = value == null ? null : GlassBackdrop(photo: photo, look: value);
    notifyListeners();
  }

  /// The steam of [look] over [photo], before anything is wiped.
  GlassBackdrop? get backdrop => _backdrop;

  /// How large the drawing is now, compared to when it was made.
  double _drawingScale = 1;

  /// Puts another [photo] behind the glass, or the same one turned. [look]
  /// takes the place of the steam that is there, which suited the old photo.
  ///
  /// The drawing stays upright and in the middle, at the size it was made in,
  /// or smaller if that does not fit. The controller owns both pictures.
  void changePhoto(ui.Image photo, {SteamLook? look}) {
    endStroke();
    cancelText();
    final old = photoSize;
    final oldPhoto = _photo, oldLook = _look;
    _photo = photo;
    _look = look;
    _backdrop?.dispose();
    _backdrop = look == null ? null : GlassBackdrop(photo: photo, look: look);
    visibleArea = Offset.zero & photoSize;
    _moveDrawing(old, photoSize);
    notifyListeners();
    oldLook?.dispose();
    oldPhoto.dispose();
  }

  void _moveDrawing(Size from, Size to) {
    final all = [
      ..._marks,
      ..._startedOver.expand((marks) => marks),
      ..._undone.nonNulls,
    ];
    if (all.isEmpty) {
      _drawingScale = 1;
      return;
    }
    final oldMiddle = from.center(Offset.zero);
    final middle = to.center(Offset.zero);
    // How far the drawing reaches from the middle, at most to the edges.
    var reachX = 0.0, reachY = 0.0;
    for (final mark in all) {
      final area = mark.bounds.intersect(Offset.zero & from);
      if (area.isEmpty) continue;
      reachX = max(
        reachX,
        max(oldMiddle.dx - area.left, area.right - oldMiddle.dx),
      );
      reachY = max(
        reachY,
        max(oldMiddle.dy - area.top, area.bottom - oldMiddle.dy),
      );
    }
    final unit = to.shortestSide / from.shortestSide;
    final scale = min(
      unit / _drawingScale,
      min(middle.dx / max(reachX, 1), middle.dy / max(reachY, 1)),
    );
    Offset place(Offset point) => middle + (point - oldMiddle) * scale;
    GlassMark moved(GlassMark mark) => mark.moved(place, scale);

    _drawingScale *= scale / unit;
    _marks.setAll(0, _marks.map(moved).toList());
    for (final marks in _startedOver) {
      marks.setAll(0, marks.map(moved).toList());
    }
    _undone.setAll(0, [
      for (final mark in _undone) mark == null ? null : moved(mark),
    ]);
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

  /// Screen pixels per photo pixel, as the photo is shown now.
  double viewScale = 1;

  /// The part of the photo that is on screen now, in photo pixels.
  late Rect visibleArea = Offset.zero & photoSize;

  /// Width of the next stroke in photo pixels. Always a fingertip on screen, so
  /// zooming in allows finer writing.
  double get strokeWidth => ui.lerpDouble(8, 60, _brushSize)! / viewScale;

  /// Unit vector pointing down on the glass.
  Offset get gravity => _gravity;
  set gravity(Offset value) {
    if (value.distance > 0) {
      _gravity = value / value.distance;
    }
  }

  // Drawing ------------------------------------------------------------------

  /// The stroke still under the finger.
  StrokeMark? get activeStroke => _activeStroke;

  void startStroke(Offset point) {
    endStroke();
    final stroke = StrokeMark(width: strokeWidth, start: point);
    _marks.add(_activeStroke = stroke);
    _untilDrip = 0;
    _dripFromFinger(stroke);
    notifyListeners();
  }

  void extendStroke(Offset point) {
    final stroke = _activeStroke;
    if (stroke == null || !point.isFinite) return;
    final way = (point - stroke.points.last).distance;
    stroke.extendTo(point);
    _untilDrip -= way;
    _dripFromFinger(stroke);
    movement._happened();
  }

  void endStroke() {
    final stroke = _activeStroke;
    if (stroke == null) return;
    if (!stroke.bounds.overlaps(Offset.zero & photoSize)) {
      // Entirely beside the photo: nothing to see, so nothing to undo.
      cancelStroke();
      return;
    }
    _activeStroke = null;
    _undone.clear();
    if (stroke.drops.isEmpty) startDripping(stroke);
    notifyListeners();
  }

  /// Takes back the stroke in progress, as if it never happened.
  void cancelStroke() {
    if (_marks.remove(_activeStroke)) {
      _activeStroke = null;
      notifyListeners();
    }
  }

  /// Adds a finished [mark] in one step.
  void addMark(GlassMark mark) {
    endStroke();
    _undone.clear();
    _marks.add(mark);
    startDripping(mark);
    notifyListeners();
  }

  // Typed text ---------------------------------------------------------------

  /// The text that is still being placed. It is on the glass already, but not
  /// dripping, and moving it is no undo step.
  TextMark? get textDraft => _textDraft;

  /// How far inside the view the middle of the text stays, in screen pixels.
  static const _grip = 24.0;

  /// Puts [shape] in the middle of what is on screen, at a size to suit, or in
  /// the place of the text that is being placed.
  void draftText(TextShape shape) {
    endStroke();
    final area = visibleArea;
    moveText(
      _textDraft?.copyWith(shape: shape) ??
          TextMark(
            shape: shape,
            center: area.center,
            width: shape.widthFor(area.size, viewScale),
          ),
    );
  }

  /// Shows the text being placed as [draft], kept on the photo and in sight.
  void moveText(TextMark draft) {
    _marks.remove(_textDraft);
    _marks.add(
      _textDraft = draft
          .keptIn(visibleArea, margin: _grip / viewScale)
          .keptOn(photoSize),
    );
    notifyListeners();
  }

  /// Leaves the text where it is, as one undo step.
  void confirmText() {
    final draft = _textDraft;
    if (draft == null) return;
    _textDraft = null;
    _undone.clear();
    startDripping(draft);
    notifyListeners();
  }

  /// Takes the text being placed away, as if it never happened.
  void cancelText() {
    if (_marks.remove(_textDraft)) {
      _textDraft = null;
      notifyListeners();
    }
  }

  void undo() {
    endStroke();
    if (_textDraft != null) return cancelText();
    if (!canUndo) return;
    if (_marks.isEmpty) {
      _marks.addAll(_startedOver.removeLast());
      _undone.add(null);
    } else {
      _undone.add(_marks.removeLast());
    }
    notifyListeners();
  }

  void redo() {
    if (!canRedo) return;
    if (_undone.removeLast() case final mark?) {
      _marks.add(mark);
    } else {
      _steamUp();
    }
    notifyListeners();
  }

  /// Steams the whole glass up again, as one undo step.
  void clear() {
    endStroke();
    cancelText();
    if (_marks.isEmpty) return;
    _undone.clear();
    _steamUp();
    notifyListeners();
  }

  void _steamUp() {
    _startedOver.add([..._marks]);
    _marks.clear();
  }

  // Water --------------------------------------------------------------------

  /// More than this many at once are not started while drawing, however long
  /// the finger scribbles.
  static const _mostRunning = 16;

  /// How much further the finger wipes before the next drop runs down.
  double _untilDrip = 0;

  /// The [gravity] that the water feels. It follows a turn of the phone gently,
  /// because sensors tremble.
  Offset _pull = const Offset(0, 1);

  Iterable<Drop> get _runningDrops =>
      _marks.expand((mark) => mark.drops).where((drop) => drop.isRunning);

  bool get hasRunningDrops => _runningDrops.isNotEmpty;

  /// Every now and then, a drop comes out from right under the finger.
  void _dripFromFinger(StrokeMark stroke) {
    final finger = stroke.points.last;
    if (_untilDrip > 0 ||
        _runningDrops.length >= _mostRunning ||
        !(Offset.zero & photoSize).contains(finger)) {
      return;
    }
    _untilDrip = photoSize.shortestSide * (0.22 + _random.nextDouble() * 0.3);
    _addDrop(stroke, finger);
  }

  /// Lets water run down from all over the finished [mark].
  void startDripping(GlassMark mark) {
    final sources = mark.dripSources(_gravity);
    if (sources.isEmpty) return;
    final unit = photoSize.shortestSide;
    var length = 0.0;
    for (var i = 1; i < sources.length; i++) {
      length += (sources[i] - sources[i - 1]).distance;
    }
    final count = min(7, 1 + (length / (unit * 0.35)).floor());
    for (final source in ([...sources]..shuffle(_random)).take(count)) {
      _addDrop(mark, source + _gravity * mark.dripOffset, latest: 0.7);
    }
    notifyListeners();
  }

  /// The drop shows up within [latest] seconds.
  void _addDrop(GlassMark mark, Offset start, {double latest = 0}) {
    final unit = photoSize.shortestSide;
    // Fine lines, written while zoomed in, carry less water.
    final water = (mark.dripOffset / (unit * 0.025)).clamp(0.15, 1.0);
    if (!hasRunningDrops) _pull = _gravity;
    final size = _random.nextDouble();
    mark.drops.add(
      Drop(
        start: start,
        radius: water * unit * (0.007 + size * 0.007),
        // Large drops tend to make it to the bottom.
        distance:
            water * unit * (0.3 + size * 0.5 + _random.nextDouble() * 0.5),
        phase: _random.nextDouble() * 2 * pi,
        delay: _random.nextDouble() * latest,
      ),
    );
  }

  /// Moves the water on by [seconds].
  void tick(double seconds) {
    final running = _runningDrops.toList();
    if (running.isEmpty) return;
    _pull = turnedTo(_gravity, from: _pull, share: 1 - exp(-seconds / 0.12));
    final unit = photoSize.shortestSide;
    final bounds = (Offset.zero & photoSize).inflate(unit * 0.04);
    for (final drop in running) {
      drop.move(seconds, down: _pull, unit: unit, bounds: bounds);
    }
    movement._happened();
  }

  @override
  void dispose() {
    _backdrop?.dispose();
    _look?.dispose();
    photo.dispose();
    movement.dispose();
    super.dispose();
  }
}
