import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:steamy_draw/editor/engine/glass_backdrop.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_mark.dart';
import 'package:steamy_draw/editor/engine/glass_renderer.dart';

/// Pictures of what no longer changes on the glass, so that a frame costs the
/// same after one stroke and after a hundred.
///
/// Only the screen uses it. Pictures are made in the background, and until one
/// is ready the renderer simply draws the real thing.
class GlassCache {
  GlassCache(this._glass);

  static const _longSide = 2048.0;

  /// How many marks a checkpoint stays behind, and how many until the next.
  static const _undoReserve = 8;

  static const _keptCheckpoints = 2;

  final GlassController _glass;

  ui.Image? _steam;
  GlassBackdrop? _steamBackdrop;
  double? _steamFog;
  bool _savingSteam = false;

  _SavedMarks? _latest;

  /// All but the last few marks, so that an undo need not start over. Oldest
  /// first, and kept while undone, because a redo may need them again.
  final List<_SavedMarks> _checkpoints = [];

  /// The newest of [_checkpoints] that shows only what is on the glass.
  _SavedMarks? _checkpoint;
  bool _savingMarks = false;

  bool _disposed = false;

  /// The unwiped steam.
  ui.Image? get steam => _steam;

  _SavedMarks? get _saved => _latest ?? _checkpoint;

  /// The [WipeMask]s of all settled marks.
  ui.Image? get masks => _saved?.masks;

  /// The settled drops themselves.
  ui.Image? get beads => _saved?.beads;

  /// Whether [piece], a [GlassMark] or a [Drop], is in the pictures already.
  bool holds(Object piece) => _saved?.pieces.contains(piece) ?? false;

  /// Drops what is out of date and starts saving what has settled since.
  ///
  /// Completes when that is done. Painting needs no waiting for it.
  Future<void> update(GlassRenderer renderer) =>
      Future.wait([_updateSteam(), _updateMarks(renderer)]);

  Future<void> _updateSteam() async {
    final backdrop = _glass.backdrop;
    final fog = _glass.fog;
    if (_steamBackdrop != backdrop || _steamFog != fog) {
      // While the slider moves every frame differs, so the first one with new
      // settings is not worth saving.
      _steamBackdrop = backdrop;
      _steamFog = fog;
      _steam?.dispose();
      _steam = null;
      return;
    }
    if (backdrop == null || _steam != null || _savingSteam) return;
    _savingSteam = true;
    try {
      final image = await _draw((canvas, _) => backdrop.paint(canvas, fog));
      if (_disposed || _steamBackdrop != backdrop || _steamFog != fog) {
        image.dispose();
      } else {
        _steam = image;
      }
    } finally {
      _savingSteam = false;
    }
  }

  Future<void> _updateMarks(GlassRenderer renderer) async {
    _dropUndone();
    if (_savingMarks) return;
    _savingMarks = true;
    try {
      while (!_disposed && await _saveSettled(renderer)) {}
    } finally {
      _savingMarks = false;
    }
  }

  /// Settled pieces never change, so a picture is right for as long as all
  /// that it shows is still on the glass.
  void _dropUndone() {
    final settled = _settledIn(_glass.marks);
    if (_latest case final latest? when !settled.containsAll(latest.pieces)) {
      latest.dispose();
      _latest = null;
    }
    _checkpoint = _checkpoints
        .where((checkpoint) => settled.containsAll(checkpoint.pieces))
        .lastOrNull;
  }

  Set<Object> _settledIn(Iterable<GlassMark> marks) => Set.identity()
    ..addAll([
      for (final mark in marks) ...[
        if (mark != _glass.activeStroke && mark != _glass.textDraft) mark,
        ...mark.drops.where((drop) => !drop.isRunning),
      ],
    ]);

  /// Saves the next picture, or returns false if none is needed.
  Future<bool> _saveSettled(GlassRenderer renderer) async {
    final marks = _glass.marks;
    final early = marks.take(max(0, marks.length - _undoReserve));
    final checkpoint = _checkpoint;
    final moveCheckpoint = checkpoint == null
        ? early.isNotEmpty
        : early.where((m) => !checkpoint.pieces.contains(m)).length >=
              _undoReserve;
    final from = moveCheckpoint ? checkpoint : _saved;
    final added = _settledIn(moveCheckpoint ? early : marks);
    if (from != null) added.removeAll(from.pieces);
    if (added.isEmpty) return false;

    // Both are recorded before anything is awaited, so an undo in the meantime
    // can neither change them nor dispose of what they are made from.
    final [masks, beads] = await Future.wait([
      _draw((canvas, scale) {
        canvas.drawPaint(Paint());
        _drawSaved(canvas, from?.masks);
        renderer.paintMasks(
          canvas,
          _glass,
          WipeMask.values,
          scale: scale,
          only: added.contains,
        );
      }),
      _draw((canvas, scale) {
        _drawSaved(canvas, from?.beads);
        renderer.paintBeads(canvas, _glass, scale: scale, only: added.contains);
      }),
    ], cleanUp: (image) => image.dispose());
    final saved = _SavedMarks({...?from?.pieces, ...added}, masks, beads);
    if (_disposed || !_settledIn(_glass.marks).containsAll(saved.pieces)) {
      saved.dispose();
    } else if (moveCheckpoint) {
      _checkpoints.add(_checkpoint = saved);
      if (_checkpoints.length > _keptCheckpoints) {
        _checkpoints.removeAt(0).dispose();
      }
    } else {
      _latest?.dispose();
      _latest = saved;
    }
    return true;
  }

  void _drawSaved(Canvas canvas, ui.Image? image) {
    if (image == null) return;
    canvas.save();
    canvas.scale(
      _glass.photoSize.width / image.width,
      _glass.photoSize.height / image.height,
    );
    canvas.drawImage(image, Offset.zero, Paint());
    canvas.restore();
  }

  /// [paint] works in photo pixels, whatever size the picture gets. One of
  /// them takes `scale` real ones.
  Future<ui.Image> _draw(
    void Function(Canvas canvas, double scale) paint,
  ) async {
    final size = _glass.photoSize;
    final scale = _longSide / size.longestSide;
    final width = max(1, (size.width * scale).round());
    final height = max(1, (size.height * scale).round());
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(width / size.width, height / size.height);
    paint(canvas, scale);
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(width, height);
    } finally {
      picture.dispose();
    }
  }

  void dispose() {
    _disposed = true;
    _steam?.dispose();
    _latest?.dispose();
    for (final checkpoint in _checkpoints) {
      checkpoint.dispose();
    }
  }
}

/// Pictures of [pieces], which are [GlassMark]s and [Drop]s.
class _SavedMarks {
  _SavedMarks(Iterable<Object> pieces, this.masks, this.beads)
    : pieces = Set.identity()..addAll(pieces);

  final Set<Object> pieces;
  final ui.Image masks;
  final ui.Image beads;

  void dispose() {
    masks.dispose();
    beads.dispose();
  }
}
