import 'package:flutter/widgets.dart';

import '../theme/theme.dart';

/// A line that is filled to [share] of its width from the left, on a track in
/// `divider`: the lines of the summary and of Statistics (design spec,
/// section 2).
///
/// It grows from nothing when it is first built, [index] times
/// `AppMotion.growStagger` later than the first line, so that lines under each
/// other grow one after the other. A later [share] is reached in the same time.
/// With animations off it is drawn at once. Square ends; silent for screen
/// readers, as the text beside it says the numbers.
class GrowLine extends StatefulWidget {
  const GrowLine({
    super.key,
    required this.share,
    required this.color,
    this.index = 0,
    this.height = 2,
  });

  /// 0 to 1. Anything else, 0/0 too, is held to that.
  final double share;
  final Color color;

  /// Which line this is in a group, 0 for the first.
  final int index;
  final double height;

  @override
  State<GrowLine> createState() => _GrowLineState();
}

class _GrowLineState extends State<GrowLine> with SingleTickerProviderStateMixin {
  late final AnimationController _run = AnimationController(vsync: this, value: 1);
  late CurvedAnimation _curve = CurvedAnimation(parent: _run, curve: Curves.linear);
  bool _started = false;

  /// Where the line grows from and to.
  double _from = 0;
  late double _to = _share;

  double get _share {
    final share = widget.share;
    return share.isFinite ? share.clamp(0.0, 1.0) : 0;
  }

  /// The share drawn now.
  double get _shown => _from + (_to - _from) * _curve.value;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The first run, once the duration can be read.
    if (!_started) {
      _started = true;
      _start(delay: widget.index * AppMotion.growStagger);
    }
  }

  @override
  void didUpdateWidget(GrowLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_share != _to) {
      _from = _shown;
      _to = _share;
      _start(delay: 0);
    }
  }

  /// Runs from [_from] to [_to], after [delay] milliseconds.
  void _start({required int delay}) {
    final grow = AppMotion.grow.of(context);
    if (grow == Duration.zero) {
      _run.value = 1;
      return;
    }
    final total = grow + Duration(milliseconds: delay);
    _curve.dispose();
    _curve = CurvedAnimation(
      parent: _run,
      curve: Interval(delay / total.inMilliseconds, 1, curve: AppMotion.grow.curve),
    );
    _run.duration = total;
    _run.forward(from: 0);
  }

  @override
  void dispose() {
    _curve.dispose();
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: double.infinity,
      height: widget.height,
      child: CustomPaint(
        painter: GrowLinePainter(
          share: _curve,
          from: _from,
          to: _to,
          color: widget.color,
          track: AppColors.of(context).divider,
        ),
      ),
    ),
  );
}

/// Paints a [GrowLine]. Public for the tests, which read [shown].
@visibleForTesting
class GrowLinePainter extends CustomPainter {
  GrowLinePainter({
    required this.share,
    required this.from,
    required this.to,
    required this.color,
    required this.track,
  }) : super(repaint: share);

  /// How far the run from [from] to [to] has come, 0 to 1.
  final Animation<double> share;
  final double from;
  final double to;
  final Color color;
  final Color track;

  /// The share of the width that is filled now.
  double get shown => from + (to - from) * share.value;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = track);
    final width = size.width * shown;
    if (width > 0) {
      canvas.drawRect(Rect.fromLTWH(0, 0, width, size.height), Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(GrowLinePainter old) =>
      old.share != share ||
      old.from != from ||
      old.to != to ||
      old.color != color ||
      old.track != track;
}
