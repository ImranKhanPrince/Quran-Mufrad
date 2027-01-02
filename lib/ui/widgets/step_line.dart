import 'package:flutter/widgets.dart';

import '../../core/core.dart' show intervalDays;
import '../theme/theme.dart';

/// Where a word stands on the ladder of revision: eight equal parts across
/// the column, those up to [step] in gold (design spec, section 2).
///
/// It takes 1 of height, like the `Hairline` it stands in for; the gold parts
/// are 2 high and reach 1 above it. When [fills] turns true, the next part
/// fills from the left, and it empties again when [fills] turns false. A line
/// built with [fills] true is drawn full at once, and so is every change while
/// animations are off, or when [step] itself changes.
///
/// Silent for screen readers: the text beside it says the step.
class StepLine extends StatefulWidget {
  const StepLine({super.key, required this.step, this.fills = false});

  /// 0 to 8: the rung of the word (`Sched.box`).
  final int step;

  /// Whether the part after [step] is filled, as when every answer is known.
  /// Nothing fills on the top step.
  final bool fills;

  /// How many parts there are.
  static int get parts => intervalDays.length - 1;

  @override
  State<StepLine> createState() => _StepLineState();
}

class _StepLineState extends State<StepLine> with SingleTickerProviderStateMixin {
  late final AnimationController _fill = AnimationController(vsync: this, value: _target);

  double get _target => widget.fills && widget.step < StepLine.parts ? 1 : 0;

  @override
  void didUpdateWidget(StepLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = _target;
    final duration = AppMotion.stepUp.of(context);
    if (oldWidget.step != widget.step || duration == Duration.zero) {
      _fill.value = target;
    } else if (target != _fill.value) {
      _fill.animateTo(target, duration: duration, curve: AppMotion.stepUp.curve);
    }
  }

  @override
  void dispose() {
    _fill.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return ExcludeSemantics(
      child: SizedBox(
        width: double.infinity,
        height: 1,
        child: CustomPaint(
          painter: StepLinePainter(step: widget.step, fill: _fill, gold: c.gold, border: c.border),
        ),
      ),
    );
  }
}

/// Paints a [StepLine]. Public for the tests, which read [filled].
@visibleForTesting
class StepLinePainter extends CustomPainter {
  StepLinePainter({
    required this.step,
    required this.fill,
    required this.gold,
    required this.border,
  }) : super(repaint: fill);

  final int step;

  /// How much of the part after [step] is gold, 0 to 1.
  final Animation<double> fill;
  final Color gold;
  final Color border;

  /// The gap between two parts.
  static const double gap = 3;

  /// How many parts are gold, the one that fills counted by its share.
  double get filled => step.clamp(0, StepLine.parts) + fill.value;

  @override
  void paint(Canvas canvas, Size size) {
    final parts = StepLine.parts;
    final width = (size.width - gap * (parts - 1)) / parts;
    if (width <= 0) return;
    final goldPaint = Paint()..color = gold;
    final borderPaint = Paint()..color = border;
    for (var i = 0; i < parts; i++) {
      final left = i * (width + gap);
      // Part i is gold up to this share of its width.
      final share = (filled - i).clamp(0.0, 1.0);
      final split = left + width * share;
      if (share > 0) canvas.drawRect(Rect.fromLTRB(left, -1, split, 1), goldPaint);
      if (share < 1) canvas.drawRect(Rect.fromLTRB(split, 0, left + width, 1), borderPaint);
    }
  }

  @override
  bool shouldRepaint(StepLinePainter old) =>
      old.step != step || old.fill != fill || old.gold != gold || old.border != border;
}
