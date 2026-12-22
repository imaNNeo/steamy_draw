import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter/scheduler.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/editor/engine/glass_backdrop.dart';
import 'package:steamy_draw/editor/engine/glass_shaders.dart';
import 'package:steamy_draw/editor/engine/steam_look.dart';

/// Small pictures of each steam over the user's own photo.
///
/// Each is made once, when first asked for, and one after the other between
/// frames, so that opening the editor and scrolling stay smooth.
class SteamPreviews {
  SteamPreviews(ui.Image photo)
    : _photo = _middleOf(photo),
      _landscape = photo.width >= photo.height;

  /// Side of a preview in pixels.
  static const _side = 176;

  /// Water shown at its true size would be too small to see.
  static const _closeUp = 2.4;

  static const _fog = 0.6;

  final ui.Image _photo;
  final bool _landscape;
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
        landscape: _landscape,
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
  }
}
