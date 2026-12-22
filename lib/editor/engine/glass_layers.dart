import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:steamy_draw/editor/engine/bead_painter.dart';
import 'package:steamy_draw/editor/engine/glass_backdrop.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/engine/glass_shaders.dart';
import 'package:steamy_draw/editor/engine/picture_image.dart';
import 'package:steamy_draw/editor/engine/wipe_mask.dart';

/// The pictures that the glass is put together from in each frame. What did
/// not change since the last one is used again.
class GlassLayers {
  /// Without shaders, or those turned off, it is plain but works.
  GlassLayers(
    this._glass, {
    this._withShaders = true,
    void Function()? onPiecePainted,
  }) : _mask = WipeMask(_glass, onPiecePainted: onPiecePainted);

  /// The most pixels a picture gets. Steam is out of focus and the mask is
  /// smooth, so neither needs all that a screen or a photo has.
  static const _mostSteam = 1.6e6, _mostMask = 1.0e6;

  /// The same for a picture that is saved, which nobody waits a frame for.
  static const _mostSaved = 3.2e6;

  final GlassController _glass;
  final bool _withShaders;
  final WipeMask _mask;

  ui.Image? _steam;
  (GlassBackdrop, double, Rect, (int, int), GlassShaders?)? _steamIsOf;

  ui.Image? _beadView;

  /// The untouched steam over [part] of the photo. [scale] is how many real
  /// pixels a photo pixel takes. Valid until the next call.
  ui.Image steamOn(
    GlassBackdrop backdrop,
    Rect part, {
    required double scale,
    required bool forSaving,
  }) {
    final size = _sizeOf(part, scale, forSaving ? _mostSaved : _mostSteam);
    final isOf = (backdrop, _glass.fog, part, size, shaders);
    if (_steam case final steam? when _steamIsOf == isOf) return steam;
    _steam?.dispose();
    _steamIsOf = isOf;
    final (width, height) = size;
    return _steam = drawImageSync(width, height, (canvas) {
      canvas.scale(width / part.width, height / part.height);
      canvas.translate(-part.left, -part.top);
      backdrop.paintSteam(canvas, part, _glass.fog, shaders: shaders);
    });
  }

  /// The same for the mask of what was wiped off.
  ui.Image maskOn(Rect part, {required double scale, required bool forSaving}) {
    final (width, height) = _sizeOf(
      part,
      scale,
      forSaving ? _mostSaved : _mostMask,
    );
    return _mask.update(part, width, height);
  }

  GlassShaders? get shaders => _withShaders ? GlassShaders.ready : null;

  static (int, int) _sizeOf(Rect part, double scale, double mostPixels) {
    final full = part.size * scale;
    final less = min(1.0, sqrt(mostPixels / (full.width * full.height)));
    return (
      max(1, (full.width * less).round()),
      max(1, (full.height * less).round()),
    );
  }

  /// The photo as it is seen through a bead.
  ui.Image get beadView => _beadView ??= makeBeadView(_glass.photo);

  /// Frees all pictures. The next frame makes them anew.
  void forgetPictures() {
    _steam?.dispose();
    _steam = null;
    _beadView?.dispose();
    _beadView = null;
    _mask.forgetPictures();
  }

  void dispose() {
    forgetPictures();
    _mask.dispose();
  }
}
