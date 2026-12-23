import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/editor/widgets/floating_styles.dart';
import 'package:steamy_draw/editor/widgets/labelled_slider.dart';
import 'package:steamy_draw/resources.dart';

/// What is in the settings card: the size of the pen, how many drops run down,
/// and a button to write a text. The photo and the steam were chosen before.
class EditorSettings extends StatefulWidget {
  const EditorSettings({super.key, required this.glass, required this.onWrite});

  final GlassController glass;
  final VoidCallback onWrite;

  @override
  State<EditorSettings> createState() => _EditorSettingsState();
}

class _EditorSettingsState extends State<EditorSettings> {
  /// The widest line.
  static const _widest = 60.0;

  /// How many drops there were before they were turned off with the button.
  late double _lastWetness = max(widget.glass.wetness, 0.5);

  GlassController get _glass => widget.glass;

  void _setWetness(double value) {
    if (value > 0) _lastWetness = value;
    _glass.wetness = value;
  }

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.4,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final signWidth = constraints.maxWidth < 270 ? 44.0 : _widest;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 4,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                _writeButton(),
                // The button that hides the card floats here.
                const SizedBox.square(dimension: FloatingStyles.size),
              ],
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: _glass,
                builder: (context, _) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _setting(
                      sign: SizedBox(
                        width: signWidth,
                        height: _widest,
                        child: FittedBox(fit: BoxFit.scaleDown, child: _line()),
                      ),
                      label: AppTexts.brushSize,
                      value: _glass.brushSize,
                      onChanged: (value) => _glass.brushSize = value,
                    ),
                    // Dry snow has no water in it.
                    if (_glass.look?.snow?.kind.wetness != 0)
                      _setting(
                        sign: SizedBox(width: signWidth, child: _dropsSwitch()),
                        label: AppTexts.drops,
                        value: _glass.wetness,
                        onChanged: _setWetness,
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    ),
  );

  Widget _setting({
    required Widget sign,
    required String label,
    required double value,
    required ValueChanged<double> onChanged,
  }) => Row(
    children: [
      sign,
      Expanded(
        child: LabelledSlider(label: label, value: value, onChanged: onChanged),
      ),
    ],
  );

  /// A dot as wide as the line will be.
  Widget _line() => Container(
    width: _glass.strokeWidth * _glass.viewScale,
    height: _glass.strokeWidth * _glass.viewScale,
    decoration: const BoxDecoration(
      color: AppColors.accent,
      shape: BoxShape.circle,
    ),
  );

  /// Shows how many drops there will be, and turns them off and on.
  Widget _dropsSwitch() {
    final isOn = _glass.wetness > 0;
    return IconButton(
      tooltip: isOn ? AppTexts.drops : AppTexts.noDrops,
      isSelected: isOn,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(FloatingStyles.size),
        padding: EdgeInsets.zero,
        foregroundColor: AppColors.quiet,
      ),
      onPressed: () => _glass.wetness = isOn ? 0 : _lastWetness,
      icon: CustomPaint(
        size: const Size(36, 30),
        painter: _DropsSign(_glass.wetness),
      ),
    );
  }

  Widget _writeButton() => Tooltip(
    message: AppTexts.writeText,
    child: FilledButton.tonal(
      style: FilledButton.styleFrom(
        fixedSize: const Size.square(FloatingStyles.size),
        minimumSize: const Size.square(FloatingStyles.size),
        padding: const EdgeInsets.all(4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      onPressed: widget.onWrite,
      child: const FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.text_fields, size: 20),
            Text(AppTexts.text, style: TextStyle(fontSize: 12, height: 1.5)),
          ],
        ),
      ),
    ),
  );
}

/// Up to three drops, one after the other growing with the [wetness], or an
/// empty one that is crossed out.
class _DropsSign extends CustomPainter {
  const _DropsSign(this.wetness);

  final double wetness;

  static Path _drop(Offset top, double size) => Path()
    ..moveTo(top.dx, top.dy)
    ..cubicTo(
      top.dx + size * 0.1,
      top.dy + size * 0.3,
      top.dx + size * 0.38,
      top.dy + size * 0.45,
      top.dx + size * 0.38,
      top.dy + size * 0.65,
    )
    ..arcToPoint(
      Offset(top.dx - size * 0.38, top.dy + size * 0.65),
      radius: Radius.circular(size * 0.38),
    )
    ..cubicTo(
      top.dx - size * 0.38,
      top.dy + size * 0.45,
      top.dx - size * 0.1,
      top.dy + size * 0.3,
      top.dx,
      top.dy,
    );

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.width / 2;
    if (wetness == 0) {
      final line = Paint()
        ..color = AppColors.quiet
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2;
      canvas
        ..drawPath(_drop(Offset(middle, 4), 22), line)
        ..drawLine(Offset(middle - 12, 5), Offset(middle + 12, 27), line);
      return;
    }
    final water = Paint()..color = AppColors.accent;
    for (final (i, (x, y, most)) in const [
      (0.0, 6.0, 20.0),
      (-12.0, 1.0, 14.0),
      (12.0, 13.0, 14.0),
    ].indexed) {
      final share = (wetness * 3 - i).clamp(0.0, 1.0);
      if (share == 0) break;
      canvas.drawPath(
        _drop(Offset(middle + x, y), most * (0.5 + share / 2)),
        water,
      );
    }
  }

  @override
  bool shouldRepaint(_DropsSign old) => old.wetness != wetness;
}
