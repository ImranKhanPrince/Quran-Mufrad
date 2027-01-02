import 'package:flutter/widgets.dart';

import '../../ui/theme/theme.dart';
import 'study_figures.dart';

/// Runs once from 0 to 1 in `AppMotion.grow` when the chart is first built;
/// with animations off it is at 1 at once. Later values are drawn at once.
mixin _GrowsOnce<T extends StatefulWidget> on State<T>, SingleTickerProviderStateMixin<T> {
  late final AnimationController grown = AnimationController(vsync: this, value: 1);
  late final CurvedAnimation growth = CurvedAnimation(parent: grown, curve: AppMotion.grow.curve);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final duration = AppMotion.grow.of(context);
    if (duration == Duration.zero) return;
    grown.duration = duration;
    grown.forward(from: 0);
  }

  @override
  void dispose() {
    growth.dispose();
    grown.dispose();
    super.dispose();
  }
}

/// Ten by ten squares, one for each percent of the words of the Quran: filled
/// in `t2` up to [known], in reading order, the last one partly from the
/// left; the further squares up to [whole] with a ring in `outline`. Silent
/// for screen readers: the sentences beside it say the numbers.
class QuranSquares extends StatefulWidget {
  const QuranSquares({super.key, required this.known, required this.whole});

  /// One square and the gap after it.
  static const double square = 10;
  static const double gap = 3;

  /// The width and the height: 127.
  static const double side = square * 10 + gap * 9;

  final double known;
  final double whole;

  @override
  State<QuranSquares> createState() => _QuranSquaresState();
}

class _QuranSquaresState extends State<QuranSquares>
    with SingleTickerProviderStateMixin, _GrowsOnce {
  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: const Size.square(QuranSquares.side),
          painter: QuranSquaresPainter(
            growth: growth,
            known: widget.known,
            whole: widget.whole,
            ground: c.divider,
            fill: c.t2,
            ring: c.outline,
            textDirection: Directionality.of(context),
          ),
        ),
      ),
    );
  }
}

/// Paints [QuranSquares]. Public for the tests.
@visibleForTesting
class QuranSquaresPainter extends CustomPainter {
  QuranSquaresPainter({
    required this.growth,
    required this.known,
    required this.whole,
    required this.ground,
    required this.fill,
    required this.ring,
    required this.textDirection,
  }) : super(repaint: growth);

  final Animation<double> growth;
  final double known;
  final double whole;
  final Color ground;
  final Color fill;
  final Color ring;
  final TextDirection textDirection;

  static const double _ring = 1.5;

  /// The share filled now.
  double get shown => known * growth.value;

  @override
  void paint(Canvas canvas, Size size) {
    const step = QuranSquares.square + QuranSquares.gap;
    final groundPaint = Paint()..color = ground;
    final fillPaint = Paint()..color = fill;
    final ringPaint = Paint()
      ..color = ring
      ..style = PaintingStyle.stroke
      ..strokeWidth = _ring;
    final reached = squaresReached(whole);
    final rtl = textDirection == TextDirection.rtl;
    for (var i = 0; i < 100; i++) {
      final column = i % 10;
      final x = (rtl ? 9 - column : column) * step;
      final rect = Rect.fromLTWH(x, (i ~/ 10) * step, QuranSquares.square, QuranSquares.square);
      canvas.drawRect(rect, groundPaint);
      final part = squareFill(shown, i);
      if (part > 0) {
        final width = QuranSquares.square * part;
        canvas.drawRect(
          rtl
              ? Rect.fromLTWH(rect.right - width, rect.top, width, rect.height)
              : Rect.fromLTWH(rect.left, rect.top, width, rect.height),
          fillPaint,
        );
      }
      if (i < reached && squareFill(known, i) < 1) {
        canvas.drawRect(rect.deflate(_ring / 2), ringPaint);
      }
    }
  }

  @override
  bool shouldRepaint(QuranSquaresPainter old) =>
      old.growth != growth ||
      old.known != known ||
      old.whole != whole ||
      old.ground != ground ||
      old.fill != fill ||
      old.ring != ring ||
      old.textDirection != textDirection;
}

/// One bar for each of the last [weekDays] study days, oldest left. A tap
/// chooses the nearest counted day, or the chosen one again lets it go; a tap
/// elsewhere lets it go too. Silent for screen readers: the block has one
/// sentence for it.
class DayBars extends StatefulWidget {
  const DayBars({super.key, required this.weeks, required this.chosen, required this.onChoose});

  /// The tallest bar.
  static const double tallest = 56;

  /// The height of the chart, and of its touch target.
  static const double height = 72;

  /// Between the foot of the bars and the line of today.
  static const double _todayGap = 3;

  final LastWeeks weeks;

  /// The index of the chosen day, or null.
  final int? chosen;
  final ValueChanged<int?> onChoose;

  @override
  State<DayBars> createState() => _DayBarsState();
}

class _DayBarsState extends State<DayBars> with SingleTickerProviderStateMixin, _GrowsOnce {
  void _tap(TapUpDetails details, double width) {
    final slot = width / weekDays;
    final day = widget.weeks.nearestCounted((details.localPosition.dx / slot).floor());
    widget.onChoose(day == null || day == widget.chosen ? null : day);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return ExcludeSemantics(
      child: TapRegion(
        onTapOutside: (_) {
          if (widget.chosen != null) widget.onChoose(null);
        },
        child: LayoutBuilder(
          builder: (context, box) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) => _tap(details, box.maxWidth),
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size(box.maxWidth, DayBars.height),
                painter: DayBarsPainter(
                  growth: growth,
                  weeks: widget.weeks,
                  chosen: widget.chosen,
                  bar: c.t2,
                  chosenBar: c.t1,
                  base: c.border,
                  today: c.gold,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints [DayBars]. Public for the tests.
@visibleForTesting
class DayBarsPainter extends CustomPainter {
  DayBarsPainter({
    required this.growth,
    required this.weeks,
    required this.chosen,
    required this.bar,
    required this.chosenBar,
    required this.base,
    required this.today,
  }) : super(repaint: growth);

  final Animation<double> growth;
  final LastWeeks weeks;
  final int? chosen;
  final Color bar;
  final Color chosenBar;
  final Color base;
  final Color today;

  /// Where the bars stand: the base line is under it.
  static const double foot = 8 + DayBars.tallest;

  /// The width of a day, and of its bar.
  static double slotOf(double width) => width / weekDays;
  static double barOf(double width) => (slotOf(width) - 3).clamp(1.0, 14.0);

  /// The bar of day [index] in a chart [width] wide, fully grown.
  static Rect barRect(LastWeeks weeks, int index, double width) {
    final slot = slotOf(width);
    final w = barOf(width);
    final h = weeks.barHeight(index, DayBars.tallest);
    return Rect.fromLTWH(slot * index + (slot - w) / 2, foot - h, w, h);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final slot = slotOf(size.width);
    final first = weeks.firstCounted;
    if (first != null) {
      canvas.drawRect(
        Rect.fromLTWH(slot * first, foot, size.width - slot * first, 1),
        Paint()..color = base,
      );
    }
    final t = growth.value;
    for (var i = 0; i < weekDays; i++) {
      final full = barRect(weeks, i, size.width);
      if (full.height <= 0) continue;
      final h = full.height * t;
      if (h <= 0) continue;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(full.left, foot - h, full.width, h),
          topLeft: const Radius.circular(2),
          topRight: const Radius.circular(2),
        ),
        Paint()..color = i == chosen ? chosenBar : bar,
      );
    }
    // Under the bar of today, and inside the chart.
    final w = barOf(size.width);
    final left = (slot * (weekDays - 1) + (slot - 2 * w) / 2).clamp(0.0, size.width - 2 * w);
    canvas.drawRect(
      Rect.fromLTWH(left, foot + 1 + DayBars._todayGap, 2 * w, 2),
      Paint()..color = today,
    );
  }

  @override
  bool shouldRepaint(DayBarsPainter old) =>
      old.growth != growth ||
      old.weeks != weeks ||
      old.chosen != chosen ||
      old.bar != bar ||
      old.chosenBar != chosenBar ||
      old.base != base ||
      old.today != today;
}
