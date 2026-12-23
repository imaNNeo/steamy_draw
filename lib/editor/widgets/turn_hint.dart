import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:steamy_draw/editor/engine/glass_controller.dart';
import 'package:steamy_draw/resources.dart';

/// Tells gently that the photo would be larger with the phone turned. A tap
/// turns the screen, also when the phone does not do that by itself. It is gone
/// for good once the user draws.
class TurnHint extends StatefulWidget {
  const TurnHint({super.key, required this.glass});

  final GlassController glass;

  /// Whether a [photo] gets clearly larger by turning a phone with a [screen].
  /// Tablets have room enough, and may not let apps turn the screen.
  static bool helps({required Size photo, required Size screen}) {
    if (screen.shortestSide >= 600) return false;
    double fit(Size screen) =>
        min(screen.width / photo.width, screen.height / photo.height);
    return fit(screen.flipped) > fit(screen) * 1.3;
  }

  /// Gives the direction of the screen back to the phone.
  static void letGo() => SystemChrome.setPreferredOrientations(const []);

  @override
  State<TurnHint> createState() => _TurnHintState();
}

class _TurnHintState extends State<TurnHint>
    with SingleTickerProviderStateMixin {
  /// The phone in the hint turns there and back, this many times.
  static const _turns = 3;

  late final AnimationController _turning = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  );
  late final Timer _entrance;
  bool _isDone = false;
  bool _isIn = false;

  @override
  void initState() {
    super.initState();
    widget.glass.addListener(_onGlassChanged);
    // First, the page itself gets the attention.
    _entrance = Timer(const Duration(milliseconds: 1200), () {
      setState(() => _isIn = true);
      _turning.repeat(count: _turns);
    });
  }

  @override
  void dispose() {
    widget.glass.removeListener(_onGlassChanged);
    _entrance.cancel();
    _turning.dispose();
    super.dispose();
  }

  void _onGlassChanged() {
    if (!_isDone && widget.glass.marks.isNotEmpty) {
      setState(() => _isDone = true);
    }
  }

  void _turn() {
    // Browsers keep the screen as it is.
    if (kIsWeb) return setState(() => _isDone = true);
    final photo = widget.glass.photoSize;
    SystemChrome.setPreferredOrientations(
      photo.width > photo.height
          ? const [
              DeviceOrientation.landscapeLeft,
              DeviceOrientation.landscapeRight,
            ]
          : const [DeviceOrientation.portraitUp],
    );
  }

  @override
  Widget build(BuildContext context) {
    final shown =
        _isIn &&
        !_isDone &&
        TurnHint.helps(
          photo: widget.glass.photoSize,
          screen: MediaQuery.sizeOf(context),
        );
    return IgnorePointer(
      ignoring: !shown,
      child: ExcludeSemantics(
        excluding: !shown,
        child: AnimatedOpacity(
          opacity: shown ? 1 : 0,
          duration: const Duration(milliseconds: 500),
          child: Material(
            color: AppColors.ink.withValues(alpha: 0.8),
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _turn,
              child: SizedBox(
                height: 48,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 10,
                    children: [
                      _phone(),
                      const Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            AppTexts.turnPhone,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(fontSize: 13, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Turns from how the phone is held now to how it is better held.
  Widget _phone() {
    final upright = MediaQuery.orientationOf(context) == Orientation.portrait;
    return RotationTransition(
      turns: _turning.drive(
        TweenSequence([
          TweenSequenceItem(tween: ConstantTween(0.0), weight: 20),
          TweenSequenceItem(
            tween: Tween(
              begin: 0.0,
              end: 0.25,
            ).chain(CurveTween(curve: Curves.easeInOutCubic)),
            weight: 25,
          ),
          TweenSequenceItem(tween: ConstantTween(0.25), weight: 30),
          TweenSequenceItem(
            tween: Tween(
              begin: 0.25,
              end: 0.0,
            ).chain(CurveTween(curve: Curves.easeInOutCubic)),
            weight: 25,
          ),
        ]),
      ),
      child: Icon(
        upright ? Icons.stay_current_portrait : Icons.stay_current_landscape,
        color: AppColors.accent,
        size: 24,
      ),
    );
  }
}
