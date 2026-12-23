import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:steamy_draw/editor/engine/glass_noise.dart';
import 'package:steamy_draw/editor/engine/glass_shaders.dart';
import 'package:steamy_draw/editor/engine/picture_image.dart';
import 'package:steamy_draw/editor/engine/steam_look.dart';

/// Untouched steam over one photo.
///
/// The slow part, blurring, happens once, when it is first painted.
/// [paintSteam] only puts the results together, for any amount of fog.
class GlassBackdrop {
  /// [closeUp] enlarges the water, for a picture too small to show it.
  GlassBackdrop({required this._photo, required this._look, double closeUp = 1})
    : _textureScale = _look.style.textureScale * closeUp;

  /// Blurred pictures hold no detail, so they are kept this small.
  static const _blurredLongSide = 640.0;

  /// How much of the steam is left at least, wherever it is thinnest.
  static const _haze = 0.3;

  final ui.Image _photo;
  final SteamLook _look;
  final double _textureScale;

  late final Size _size = wholeOf(_photo).size;
  SteamStyle get _style => _look.style;

  /// The photo a little and fully out of focus, for thin and thick fog.
  ui.Image? _soft;
  ui.Image? _deep;

  /// Mid grey glass with lighter and darker water on it.
  ui.Image? _relief;

  /// Takes the water from [old] if it is the same, as making it takes long.
  void takeWaterFrom(GlassBackdrop old) {
    final texture = _look.texture, oldTexture = old._look.texture;
    if (texture == null || oldTexture == null) return;
    if (!texture.isCloneOf(oldTexture)) return;
    _relief = old._relief;
    old._relief = null;
  }

  void _prepare() {
    if (_deep != null) return;
    _soft = _blurPhoto(_photo, _style, _style.blur * 0.3);
    _deep = _blurPhoto(_photo, _style, _style.blur);
    if (_look.texture case final texture?) _relief ??= _extractRelief(texture);
  }

  /// Paints the [part] of the steam in photo pixels.
  ///
  /// Without [shaders] it is an even sheet of fog over the blurred photo.
  void paintSteam(
    Canvas canvas,
    Rect part,
    double fog, {
    required GlassShaders? shaders,
  }) {
    _prepare();
    final amount = _style.density * ui.lerpDouble(0.14, 1, fog)!;
    if (shaders == null) {
      canvas.drawImageRect(
        _deep!,
        wholeOf(_deep!),
        Offset.zero & _size,
        Paint()..filterQuality = FilterQuality.low,
      );
      canvas.drawRect(
        part,
        Paint()..color = _style.tint.withValues(alpha: amount),
      );
      return;
    }
    // Patches close up as the glass steams over.
    final spread = _style.patchiness * _style.density * (0.32 - 0.14 * fog);
    final water = _waterSize;
    final Color(:r, :g, :b) = _style.tint;
    final (gatherFrom, gatherTo) = _gatherRadii(fog);
    var i = 0;
    for (final value in [
      ...[_size.width, _size.height],
      _size.shortestSide * 1.1,
      fog * (2 - fog),
      ...[r, g, b],
      ...[amount - spread * 0.5, spread],
      _relief == null
          ? 0.0
          : _style.textureStrength * ui.lerpDouble(0.7, 1.15, fog)!,
      ...[water.width, water.height],
      ...[_style.gather, gatherFrom, gatherTo, _hazeAdded],
    ]) {
      shaders.steam.setFloat(i++, value);
    }
    for (final (i, image) in [
      _soft!,
      _deep!,
      _relief ?? clouds,
      clouds,
    ].indexed) {
      shaders.steam.setImageSampler(i, image, filterQuality: FilterQuality.low);
    }
    canvas.drawRect(part, Paint()..shader = shaders.steam);
  }

  /// Between which distances from the middle the steam starts to gather or
  /// ends, where 1 is halfway a side. Thicker steam covers more of the glass.
  (double, double) _gatherRadii(double fog) {
    final reach = ui.lerpDouble(0.75, 1.1, fog)!;
    return _style.gather < 0
        ? (reach * 0.5, reach * 1.25)
        : (1.35 * max(0, 0.75 - 0.6 * reach), 1.35);
  }

  /// What keeps a haze where [SteamStyle.gather] keeps the steam away. Without
  /// any, wiping there would show nothing.
  double get _hazeAdded {
    final thinnest = max(0.0, 1 - 1.7 * _style.gather.abs());
    return thinnest >= _haze ? 0 : (_haze - thinnest) / (1 - thinnest);
  }

  /// How large one copy of the water is. On very long photos it is mirrored on
  /// and on, because stretching it over all of them would make it huge.
  Size get _waterSize {
    final relief = _relief;
    if (relief == null) return _size;
    final across = _size.width / relief.width;
    final down = _size.height / relief.height;
    final scale =
        min(max(across, down), min(across, down) * 1.4) * _textureScale;
    return wholeOf(relief).size * scale;
  }

  /// The photo in the light and colour of [style], blurred by [amount] of its
  /// shortest side.
  static ui.Image _blurPhoto(ui.Image photo, SteamStyle style, double amount) {
    final longSide = max(photo.width, photo.height);
    final scale = min(_blurredLongSide, longSide * 2) / longSide;
    final width = max(1, (photo.width * scale).round());
    final height = max(1, (photo.height * scale).round());
    return drawImageSync(
      width,
      height,
      (canvas) => _paintBlurred(
        canvas,
        photo,
        Size(width.toDouble(), height.toDouble()),
        sigma: min(width, height) * amount,
        filter: _light(style),
      ),
    );
  }

  static ColorFilter _light(SteamStyle style) {
    final light = style.brightness;
    final gain = 1 - light.abs();
    final offset = max(0, light) * 255.0;
    final s = style.saturation;
    List<double> row(double r, double g, double b) => [
      gain * (0.2126 * (1 - s) + r * s),
      gain * (0.7152 * (1 - s) + g * s),
      gain * (0.0722 * (1 - s) + b * s),
      0,
      offset,
    ];
    return ColorFilter.matrix([
      ...row(1, 0, 0),
      ...row(0, 1, 0),
      ...row(0, 0, 1),
      ...[0, 0, 0, 1, 0],
    ]);
  }

  /// [texture] in grey, less its own blur: only the beads remain, whatever
  /// colour and light the glass was photographed in.
  static ui.Image _extractRelief(ui.Image texture) => drawImageSync(
    texture.width,
    texture.height,
    (canvas) => _paintRelief(canvas, texture),
  );

  static void _paintRelief(Canvas canvas, ui.Image texture) {
    final size = wholeOf(texture).size;
    const r = 0.2126, g = 0.7152, b = 0.0722;
    canvas.drawImage(
      texture,
      Offset.zero,
      Paint()
        ..colorFilter = const ColorFilter.matrix([
          ...[r, g, b, 0, 0],
          ...[r, g, b, 0, 0],
          ...[r, g, b, 0, 0],
          ...[0, 0, 0, 1, 0],
        ]),
    );
    _paintBlurred(
      canvas,
      texture,
      size,
      sigma: size.shortestSide * 0.03,
      filter: const ColorFilter.matrix([
        ...[-r, -g, -b, 0, 255],
        ...[-r, -g, -b, 0, 255],
        ...[-r, -g, -b, 0, 255],
        ...[0, 0, 0, 0.5, 0],
      ]),
    );
  }

  /// Fills [size] with [image], blurred without going dark at the sides.
  static void _paintBlurred(
    Canvas canvas,
    ui.Image image,
    Size size, {
    required double sigma,
    required ColorFilter filter,
  }) {
    canvas.saveLayer(
      null,
      Paint()
        ..imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma)
        ..colorFilter = filter,
    );
    canvas.drawRect(
      (Offset.zero & size).inflate(sigma * 3 + 1),
      Paint()
        ..shader = ui.ImageShader(
          image,
          TileMode.mirror,
          TileMode.mirror,
          (Matrix4.identity()..scaleByDouble(
                size.width / image.width,
                size.height / image.height,
                1,
                1,
              ))
              .storage,
          filterQuality: FilterQuality.medium,
        ),
    );
    canvas.restore();
  }

  void dispose() {
    _soft?.dispose();
    _deep?.dispose();
    _relief?.dispose();
  }
}
