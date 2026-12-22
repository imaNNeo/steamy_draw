import 'dart:ui' as ui;

/// The two programs that paint the glass on the GPU.
class GlassShaders {
  GlassShaders._(ui.FragmentProgram steam, ui.FragmentProgram glass)
    : steam = steam.fragmentShader(),
      glass = glass.fragmentShader();

  /// Untouched steam, see `shaders/steam.frag`.
  final ui.FragmentShader steam;

  /// Steam with the marks wiped out of it, see `shaders/glass.frag`.
  final ui.FragmentShader glass;

  /// Null until [load] is done, and on a phone that cannot run them. The glass
  /// is then painted in a plainer way.
  static GlassShaders? get ready => _ready;
  static GlassShaders? _ready;

  static Future<void>? _loading;

  /// [works] tries the shaders out on the phone at hand. They are in use while
  /// it does, because a slow phone is no reason to do without them.
  static Future<void> load({Future<bool> Function()? works}) =>
      _loading ??= _load(works);

  static Future<void> _load(Future<bool> Function()? works) async {
    try {
      _ready = GlassShaders._(
        await ui.FragmentProgram.fromAsset('shaders/steam.frag'),
        await ui.FragmentProgram.fromAsset('shaders/glass.frag'),
      );
      if (works == null) return;
      if (!await works()) _ready = null;
    } catch (_) {
      _ready = null;
    }
  }
}
