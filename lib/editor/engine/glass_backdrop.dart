import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:steamy_draw/editor/engine/glass_noise.dart';
import 'package:steamy_draw/editor/engine/steam_look.dart';

/// Untouched steam over one photo.
///
/// The slow part, blurring, happens once here. [paint] only stacks the results,
/// for any amount of fog.
class GlassBackdrop {
  /// [closeUp] enlarges the water, for a picture too small to show it.
  GlassBackdrop({
    required ui.Image photo,
    required SteamLook look,
    double closeUp = 1,
  }) : _size = Size(photo.width.toDouble(), photo.height.toDouble()),
       _style = look.style,
       _textureScale = look.style.textureScale * closeUp,
       _soft = _blurPhoto(photo, look.style, look.style.blur * 0.3),
       _deep = _blurPhoto(photo, look.style, look.style.blur),
       _relief = switch (look.texture) {
         null => null,
         final texture => _extractRelief(texture),
       };

  /// Blurred pictures hold no detail, so they are kept this small.
  static const _blurredLongSide = 640.0;

  /// How much of the steam is left at least, wherever it is thinnest.
  static const _haze = 0.3;

  final Size _size;
  final SteamStyle _style;
  final double _textureScale;

  /// The photo a little and fully out of focus, for thin and thick fog.
  final ui.Image _soft;
  final ui.Image _deep;

  /// Mid grey glass with lighter and darker water on it.
  final ui.Image? _relief;

  void paint(Canvas canvas, double fog) {
    final bounds = Offset.zero & _size;
    final gathered = _style.gather != 0;
    if (gathered) canvas.saveLayer(bounds, Paint());
    _paintPhoto(canvas, bounds, _soft, 1);
    _paintPhoto(canvas, bounds, _deep, fog * (2 - fog));
    _paintFog(canvas, bounds, fog);
    _paintRelief(canvas, bounds, fog);
    if (gathered) {
      _keepGathered(canvas, bounds, fog);
      canvas.restore();
    }
  }

  /// Leaves only a haze where [SteamStyle.gather] keeps the steam away. Without
  /// any, wiping there would show nothing.
  ///
  /// The mask is an oval gradient with clouds in it, sharpened, so that its
  /// border is ragged like the edge of a breath or of growing ice.
  void _keepGathered(Canvas canvas, Rect bounds, double fog) {
    final gather = _style.gather;
    // Thicker steam also covers more of the glass.
    final reach = ui.lerpDouble(0.75, 1.1, fog)!;
    final share = gather.abs();
    final thinnest = max(0.0, 1 - 1.7 * share);
    final added = max(0.0, (_haze - thinnest) / (1 - thinnest));
    canvas.saveLayer(bounds, Paint()..blendMode = BlendMode.dstIn);
    canvas.drawRect(bounds, Paint()..color = Color.fromRGBO(0, 0, 0, added));
    canvas.saveLayer(
      bounds,
      Paint()
        ..colorFilter = ColorFilter.matrix([
          ...[0, 0, 0, 0, 0],
          ...[0, 0, 0, 0, 0],
          ...[0, 0, 0, 0, 0],
          ...[2.4 * share, 0, 0, 0, (1 - 1.7 * share) * 255],
        ]),
    );
    canvas.save();
    canvas.translate(bounds.center.dx, bounds.center.dy);
    canvas.scale(bounds.width / 2, bounds.height / 2);
    const steamed = Color(0xFFFFFFFF), clear = Color(0xFF000000);
    canvas.drawRect(
      const Rect.fromLTRB(-1, -1, 1, 1),
      Paint()
        ..shader = gather < 0
            ? ui.Gradient.radial(
                Offset.zero,
                reach * 1.25,
                [steamed, clear],
                [0.4, 1],
              )
            : ui.Gradient.radial(
                Offset.zero,
                1.35,
                [clear, steamed],
                [max(0, 0.75 - 0.6 * reach), 1],
              ),
    );
    canvas.restore();
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = cloudShader(_size.shortestSide * 1.2)
        ..color = const Color(0x4D000000),
    );
    canvas.restore();
    canvas.restore();
  }

  void _paintPhoto(Canvas canvas, Rect bounds, ui.Image image, double opacity) {
    canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      bounds,
      Paint()
        ..color = Color.fromRGBO(0, 0, 0, opacity)
        ..filterQuality = FilterQuality.medium,
    );
  }

  void _paintFog(Canvas canvas, Rect bounds, double fog) {
    final amount = _style.density * ui.lerpDouble(0.14, 1, fog)!;
    // Patches close up as the glass steams over.
    final spread = _style.patchiness * _style.density * (0.32 - 0.14 * fog);
    final Color(:r, :g, :b) = _style.tint;
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = cloudShader(_size.shortestSide * 1.1)
        ..colorFilter = ColorFilter.matrix([
          ...[0, 0, 0, 0, r * 255],
          ...[0, 0, 0, 0, g * 255],
          ...[0, 0, 0, 0, b * 255],
          ...[spread, 0, 0, 0, (amount - spread * 0.5) * 255],
        ]),
    );
  }

  void _paintRelief(Canvas canvas, Rect bounds, double fog) {
    final relief = _relief;
    if (relief == null) return;
    final contrast = _style.textureStrength * ui.lerpDouble(0.7, 1.15, fog)!;
    final offset = 127.5 * (1 - contrast);
    // On very long photos the texture is mirrored on and on, because stretching
    // it over all of them would make the water huge.
    final across = _size.width / relief.width;
    final down = _size.height / relief.height;
    final scale =
        min(max(across, down), min(across, down) * 1.4) * _textureScale;
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = ui.ImageShader(
          relief,
          TileMode.mirror,
          TileMode.mirror,
          scaling(scale, scale),
          filterQuality: FilterQuality.medium,
        )
        ..colorFilter = ColorFilter.matrix([
          ...[contrast, 0, 0, 0, offset],
          ...[0, contrast, 0, 0, offset],
          ...[0, 0, contrast, 0, offset],
          ...[0, 0, 0, 1, 0],
        ])
        ..blendMode = BlendMode.hardLight,
    );
  }

  /// The photo in the light and colour of [style], blurred by [amount] of its
  /// shortest side.
  static ui.Image _blurPhoto(ui.Image photo, SteamStyle style, double amount) {
    final longSide = max(photo.width, photo.height);
    final scale = min(_blurredLongSide, longSide * 2) / longSide;
    final width = max(1, (photo.width * scale).round());
    final height = max(1, (photo.height * scale).round());
    final recorder = ui.PictureRecorder();
    _paintBlurred(
      Canvas(recorder),
      photo,
      Size(width.toDouble(), height.toDouble()),
      sigma: min(width, height) * amount,
      filter: _light(style),
    );
    return _toImage(recorder, width, height);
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
  static ui.Image _extractRelief(ui.Image texture) {
    final size = Size(texture.width.toDouble(), texture.height.toDouble());
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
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
    return _toImage(recorder, texture.width, texture.height);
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
          scaling(size.width / image.width, size.height / image.height),
          filterQuality: FilterQuality.medium,
        ),
    );
    canvas.restore();
  }

  static ui.Image _toImage(ui.PictureRecorder recorder, int width, int height) {
    final picture = recorder.endRecording();
    final image = picture.toImageSync(width, height);
    picture.dispose();
    return image;
  }

  void dispose() {
    _soft.dispose();
    _deep.dispose();
    _relief?.dispose();
  }
}
