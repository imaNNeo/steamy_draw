import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter/scheduler.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/editor/engine/bead_painter.dart';
import 'package:steamy_draw/editor/engine/glass_backdrop.dart';
import 'package:steamy_draw/editor/engine/glass_mark.dart';
import 'package:steamy_draw/editor/engine/glass_shaders.dart';
import 'package:steamy_draw/editor/engine/steam_look.dart';
import 'package:steamy_draw/snow/snow_layer.dart';
import 'package:steamy_draw/snow/snow_look.dart';
import 'package:steamy_draw/snow/snow_painter.dart';

/// Small pictures of each steam over the user's own photo.
///
/// Each is made once, when first asked for, and one after the other between
/// frames, so that opening the editor and scrolling stay smooth.
class SteamPreviews {
  SteamPreviews(ui.Image photo)
    : _photo = _middleOf(photo),
      _original = photo.clone();

  /// Side of a preview in pixels.
  static const _side = 176;

  /// Water shown at its true size would be too small to see.
  static const _closeUp = 2.4;

  static const _fog = 0.6;

  final ui.Image _photo;

  /// Its shape decides on the picture of the steam.
  final ui.Image _original;
  final Map<String, Future<ui.Image?>> _previews = {};
  Future<void> _lastJob = Future.value();
  bool _disposed = false;

  /// The preview of [steam], or null if its texture cannot be loaded now.
  /// These pictures belong to this object.
  Future<ui.Image?> of(Steam steam) =>
      _previews.putIfAbsent(steam.slug, () => _make(steam));

  Future<ui.Image?> _make(Steam steam) async {
    try {
      final look = await SteamLook.load(
        steam,
        photo: _original,
        textureSize: _side * 3,
      );
      // Queued only now, so that a slow download does not hold up the others.
      final job = _lastJob.then((_) => _draw(look));
      _lastJob = job.then((_) {}, onError: (_) {});
      return await job;
    } catch (_) {
      // Asking again later tries again.
      _previews.remove(steam.slug);
      return null;
    }
  }

  Future<ui.Image?> _draw(SteamLook look) async {
    await SchedulerBinding.instance.endOfFrame;
    if (_disposed) {
      look.dispose();
      return null;
    }
    if (look.snow case final snow?) return _drawSnow(snow);
    final backdrop = GlassBackdrop(
      photo: _photo,
      look: look,
      closeUp: _closeUp,
    );
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..drawImage(_photo, Offset.zero, Paint());
    backdrop.paintSteam(
      canvas,
      const Rect.fromLTWH(0, 0, _side + 0.0, _side + 0.0),
      _fog,
      shaders: GlassShaders.ready,
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(_side, _side);
    picture.dispose();
    backdrop.dispose();
    look.dispose();
    return image;
  }

  /// Fresh snow would be a white tile, so a finger has been in this.
  Future<ui.Image> _drawSnow(SnowLook look) async {
    final snow = SnowLayer(
      photo: _photo,
      look: look,
      thickness: 0.4,
      side: 120,
      random: Random(7),
    );
    final line = StrokeMark(
      width: _side * 0.3,
      start: const Offset(_side * 0.22, _side * 0.66),
    );
    for (var i = 1; i <= 12; i++) {
      line.extendTo(
        Offset(
          _side * (0.22 + 0.56 * i / 12),
          _side * (0.66 - 0.32 * i / 12 + 0.07 * sin(i / 12 * 2 * pi)),
        ),
      );
    }
    snow.repeat(line);
    await snow.settled;
    final recorder = ui.PictureRecorder();
    final view = makeBeadView(_photo);
    paintSnow(
      Canvas(recorder),
      snow,
      photo: _photo,
      beadView: () => view,
      part: const Rect.fromLTWH(0, 0, _side + 0.0, _side + 0.0),
      scale: 1,
      forSaving: true,
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(_side, _side);
    picture.dispose();
    view.dispose();
    snow.dispose();
    return image;
  }

  /// The largest square in the middle of [photo], made small.
  static ui.Image _middleOf(ui.Image photo) {
    final side = min(photo.width, photo.height).toDouble();
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImageRect(
      photo,
      Rect.fromCenter(
        center: Offset(photo.width / 2, photo.height / 2),
        width: side,
        height: side,
      ),
      Rect.fromLTWH(0, 0, _side.toDouble(), _side.toDouble()),
      Paint()..filterQuality = FilterQuality.medium,
    );
    final picture = recorder.endRecording();
    final image = picture.toImageSync(_side, _side);
    picture.dispose();
    return image;
  }

  void dispose() {
    _disposed = true;
    for (final preview in _previews.values) {
      preview.then((image) => image?.dispose());
    }
    _lastJob.whenComplete(_photo.dispose);
    _original.dispose();
  }
}
