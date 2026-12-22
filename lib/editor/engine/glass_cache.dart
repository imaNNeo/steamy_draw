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

  final GlassController _glass;

  ui.Image? _steam;
  GlassBackdrop? _steamBackdrop;
  double? _steamFog;
  bool _savingSteam = false;

  ui.Image? _cleared;
  ui.Image? _beads;

  /// The marks and drops that [cleared] and [beads] show.
  final Set<Object> _settled = Set.identity();
  bool _savingMarks = false;

  bool _disposed = false;

  /// The unwiped steam.
  ui.Image? get steam => _steam;

  /// Where settled marks cleared the glass, as opacity.
  ui.Image? get cleared => _cleared;

  /// The settled drops themselves.
  ui.Image? get beads => _beads;

  /// Whether [piece], a [GlassMark] or a [Drop], is in the pictures already.
  bool holds(Object piece) => _settled.contains(piece);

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
    final image = await _draw((canvas) => backdrop.paint(canvas, fog));
    _savingSteam = false;
    if (_disposed || _steamBackdrop != backdrop || _steamFog != fog) {
      image.dispose();
    } else {
      _steam = image;
    }
  }

  Future<void> _updateMarks(GlassRenderer renderer) async {
    final settled = Set<Object>.identity();
    for (final mark in _glass.marks) {
      if (mark != _glass.activeStroke && mark != _glass.textDraft) {
        settled.add(mark);
      }
      settled.addAll(mark.drops.where((drop) => !drop.isRunning));
    }
    if (!settled.containsAll(_settled)) {
      _settled.clear();
      _replaceMarks(null, null);
    }
    if (_savingMarks || settled.length == _settled.length) return;
    _savingMarks = true;
    final from = (_cleared, _beads);
    final added = settled.difference(_settled);
    final cleared = await _draw((canvas) {
      _drawSaved(canvas, from.$1);
      renderer.paintAllCleared(canvas, _glass, only: added.contains);
    });
    final beads = await _draw((canvas) {
      _drawSaved(canvas, from.$2);
      renderer.paintBeads(canvas, _glass, only: added.contains);
    });
    _savingMarks = false;
    // An undo in the meantime made these pictures worthless.
    if (_disposed || from != (_cleared, _beads)) {
      cleared.dispose();
      beads.dispose();
    } else {
      _settled.addAll(added);
      _replaceMarks(cleared, beads);
    }
  }

  void _replaceMarks(ui.Image? cleared, ui.Image? beads) {
    _cleared?.dispose();
    _beads?.dispose();
    _cleared = cleared;
    _beads = beads;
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

  /// [paint] works in photo pixels, whatever size the picture gets.
  Future<ui.Image> _draw(void Function(Canvas canvas) paint) async {
    final size = _glass.photoSize;
    final scale = _longSide / size.longestSide;
    final width = max(1, (size.width * scale).round());
    final height = max(1, (size.height * scale).round());
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(width / size.width, height / size.height);
    paint(canvas);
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
    _replaceMarks(null, null);
  }
}
