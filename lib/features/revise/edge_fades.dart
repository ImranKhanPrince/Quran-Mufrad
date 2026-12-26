import 'package:flutter/widgets.dart';

import '../../ui/theme/theme.dart';

/// Lets a scrolling [child] fade into the page at an edge where it goes on,
/// so that a line cut in half does not look like the end.
class EdgeFades extends StatefulWidget {
  const EdgeFades({super.key, this.bottom = true, required this.child});

  /// Height of a fade.
  static const double height = 24;

  /// Whether the bottom edge fades at all.
  final bool bottom;
  final Widget child;

  @override
  State<EdgeFades> createState() => _EdgeFadesState();
}

class _EdgeFadesState extends State<EdgeFades> {
  bool _above = false;
  bool _below = false;

  bool _look(ScrollMetrics metrics) {
    final above = metrics.extentBefore > 1;
    final below = metrics.extentAfter > 1;
    if (above != _above || below != _below) {
      setState(() {
        _above = above;
        _below = below;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollMetricsNotification>(
    onNotification: (n) => n.depth == 0 && _look(n.metrics),
    child: NotificationListener<ScrollUpdateNotification>(
      onNotification: (n) => n.depth == 0 && _look(n.metrics),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          _fade(top: true, shown: _above),
          _fade(top: false, shown: _below && widget.bottom),
        ],
      ),
    ),
  );

  Widget _fade({required bool top, required bool shown}) {
    final bg = AppColors.of(context).bg;
    return Positioned(
      left: 0,
      right: 0,
      top: top ? 0 : null,
      bottom: top ? null : 0,
      height: EdgeFades.height,
      child: IgnorePointer(
        child: AnimatedOpacity(
          opacity: shown ? 1 : 0,
          duration: AppMotion.control.of(context),
          curve: AppMotion.control.curve,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: top ? Alignment.topCenter : Alignment.bottomCenter,
                end: top ? Alignment.bottomCenter : Alignment.topCenter,
                colors: [bg, bg.withValues(alpha: 0)],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
