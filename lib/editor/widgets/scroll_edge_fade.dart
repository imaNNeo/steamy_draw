import 'package:material_ui/material_ui.dart';

/// Fades out the ends of a [child] that scrolls along [axis] where it goes on.
class ScrollEdgeFade extends StatefulWidget {
  const ScrollEdgeFade({
    super.key,
    this.axis = Axis.horizontal,
    required this.child,
  });

  final Axis axis;

  final Widget child;

  @override
  State<ScrollEdgeFade> createState() => _ScrollEdgeFadeState();
}

class _ScrollEdgeFadeState extends State<ScrollEdgeFade> {
  static const _length = 28.0;

  bool _moreBefore = false;
  bool _moreAfter = false;

  bool _update(ScrollMetrics metrics) {
    final before = metrics.extentBefore > 1;
    final after = metrics.extentAfter > 1;
    if (before != _moreBefore || after != _moreAfter) {
      setState(() {
        _moreBefore = before;
        _moreAfter = after;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final sideways = widget.axis == Axis.horizontal;
    const solid = Color(0xFF000000), clear = Color(0x00000000);
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (notification) => _update(notification.metrics),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (notification) => _update(notification.metrics),
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) {
            final share = (_length / (sideways ? bounds.width : bounds.height))
                .clamp(0.0, 0.5);
            return LinearGradient(
              begin: sideways
                  ? AlignmentDirectional.centerStart
                  : Alignment.topCenter,
              end: sideways
                  ? AlignmentDirectional.centerEnd
                  : Alignment.bottomCenter,
              colors: [
                _moreBefore ? clear : solid,
                solid,
                solid,
                _moreAfter ? clear : solid,
              ],
              stops: [0, share, 1 - share, 1],
            ).createShader(bounds, textDirection: Directionality.of(context));
          },
          child: widget.child,
        ),
      ),
    );
  }
}
