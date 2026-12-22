import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/data/entity/app_data_entity.dart';
import 'package:steamy_draw/editor/engine/steam_previews.dart';
import 'package:steamy_draw/resources.dart';

/// One steam to choose: how it looks on the user's photo, and its name.
class SteamTile extends StatefulWidget {
  const SteamTile({
    super.key,
    required this.steam,
    required this.selected,
    required this.loading,
    required this.previews,
    required this.onTap,
  });

  final Steam steam;
  final bool selected;
  final bool loading;
  final SteamPreviews previews;
  final VoidCallback onTap;

  static const _nameStyle = TextStyle(fontSize: 11, height: 1.5);
  static const _pictureSide = 54.0;

  static double heightIn(BuildContext context) =>
      _pictureSide +
      4 +
      (MediaQuery.textScalerOf(context).scale(_nameStyle.fontSize!) *
              _nameStyle.height!)
          .ceilToDouble();

  @override
  State<SteamTile> createState() => _SteamTileState();
}

class _SteamTileState extends State<SteamTile> {
  ui.Image? _preview;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _loadPreview();
  }

  @override
  void didUpdateWidget(SteamTile old) {
    super.didUpdateWidget(old);
    if (widget.previews == old.previews) return;
    // Those of the photo before are gone.
    _preview = null;
    _failed = false;
    _loadPreview();
  }

  Future<void> _loadPreview() async {
    final previews = widget.previews;
    final preview = await previews.of(widget.steam);
    if (!mounted || previews != widget.previews) return;
    setState(() {
      _preview = preview;
      _failed = preview == null;
    });
  }

  void _choose() {
    if (_failed) _loadPreview();
    widget.onTap();
    Scrollable.of(context).position.ensureVisible(
      context.findRenderObject()!,
      alignment: 0.5,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final selected = widget.selected;
    return Semantics(
      button: true,
      selected: selected,
      label: widget.steam.name,
      value: widget.loading ? AppTexts.steamLoading : null,
      excludeSemantics: true,
      onTap: _choose,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _choose,
        child: Column(
          children: [
            Container(
              width: SteamTile._pictureSide,
              height: SteamTile._pictureSide,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  width: 3,
                  color: selected ? colors.primary : Colors.transparent,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: ColoredBox(
                  color: colors.surfaceContainerHighest,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _failed && !widget.loading
                          ? const Icon(Icons.cloud_off, size: 20)
                          : RawImage(
                              image: _preview,
                              fit: BoxFit.cover,
                              filterQuality: FilterQuality.medium,
                            ),
                      if (widget.loading) const _LoadingSign(),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            // Long names shrink a little before they are cut off.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 96),
                  child: Text(
                    widget.steam.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: SteamTile._nameStyle.copyWith(
                      color: selected ? colors.primary : colors.onSurface,
                      fontWeight: selected ? FontWeight.bold : null,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Appears only after a moment, so that quick loads don't flicker.
class _LoadingSign extends StatelessWidget {
  const _LoadingSign();

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween<double>(begin: 0, end: 1),
    duration: const Duration(milliseconds: 500),
    curve: const Interval(0.5, 1),
    builder: (context, opacity, child) =>
        Opacity(opacity: opacity, child: child),
    child: const ColoredBox(
      color: Colors.black54,
      child: Center(
        child: SizedBox.square(
          dimension: 24,
          child: CircularProgressIndicator(strokeWidth: 3),
        ),
      ),
    ),
  );
}
