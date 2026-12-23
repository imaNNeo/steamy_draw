import 'dart:math';
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/widgets/floating_styles.dart';
import 'package:steamy_draw/resources.dart';

/// A small round button in the corner that grows into a card, and back.
class SettingsCard extends StatefulWidget {
  const SettingsCard({
    super.key,
    required this.open,
    required this.onToggle,
    required this.child,
  });

  final bool open;
  final VoidCallback onToggle;

  /// What the card holds. It leaves room in its corner at the bottom start,
  /// where the button is, [FloatingStyles.size] wide and high, inside
  /// [padding].
  final Widget child;

  static const double padding = 12;

  @override
  State<SettingsCard> createState() => _SettingsCardState();
}

class _SettingsCardState extends State<SettingsCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _growth = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    reverseDuration: const Duration(milliseconds: 240),
    value: widget.open ? 1 : 0,
  );
  late final Animation<double> _size = CurvedAnimation(
    parent: _growth,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
  late final Animation<double> _content = CurvedAnimation(
    parent: _growth,
    curve: const Interval(0.35, 1),
  );

  @override
  void didUpdateWidget(SettingsCard old) {
    super.didUpdateWidget(old);
    if (widget.open != old.open) {
      widget.open ? _growth.forward() : _growth.reverse();
    }
  }

  @override
  void dispose() {
    _growth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return AnimatedBuilder(
      animation: _growth,
      builder: (context, child) => ClipRRect(
        clipper: _GrowingClipper(_size, atRight: rtl),
        child: Material(
          color: AppColors.ink,
          child: Stack(
            alignment: AlignmentDirectional.bottomStart,
            children: [
              if (!_growth.isDismissed)
                Padding(
                  padding: const EdgeInsets.all(SettingsCard.padding),
                  child: IgnorePointer(
                    ignoring: !widget.open,
                    child: FadeTransition(opacity: _content, child: child),
                  ),
                ),
              Padding(
                padding: EdgeInsets.all(SettingsCard.padding * _size.value),
                child: IconButton(
                  tooltip: widget.open
                      ? AppTexts.hideSettings
                      : AppTexts.settings,
                  style: IconButton.styleFrom(
                    fixedSize: const Size.square(FloatingStyles.size),
                    foregroundColor: Colors.white,
                    backgroundColor: Color.lerp(
                      AppColors.ink,
                      AppColors.raised,
                      _size.value,
                    ),
                  ),
                  icon: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      widget.open ? Icons.keyboard_arrow_down : Icons.tune,
                      key: ValueKey(widget.open),
                    ),
                  ),
                  onPressed: widget.onToggle,
                ),
              ),
            ],
          ),
        ),
      ),
      child: widget.child,
    );
  }
}

/// From a circle in the bottom corner to all of the card.
class _GrowingClipper extends CustomClipper<RRect> {
  _GrowingClipper(this.growth, {required this.atRight}) : super(reclip: growth);

  final Animation<double> growth;
  final bool atRight;

  @override
  RRect getClip(Size size) {
    const small = FloatingStyles.size;
    final width = lerpDouble(min(small, size.width), size.width, growth.value)!;
    final height = lerpDouble(
      min(small, size.height),
      size.height,
      growth.value,
    )!;
    return RRect.fromRectAndRadius(
      Rect.fromLTWH(
        atRight ? size.width - width : 0,
        size.height - height,
        width,
        height,
      ),
      Radius.circular(lerpDouble(small / 2, 32, growth.value)!),
    );
  }

  @override
  bool shouldReclip(_GrowingClipper old) =>
      old.growth != growth || old.atRight != atRight;
}
