import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Short centred text whose lines come out about equally long: the width is
/// narrowed until one more line would be needed (spec 12, `text-wrap:
/// balance`).
class BalancedText extends StatelessWidget {
  const BalancedText(
    this.text, {
    super.key,
    required this.style,
    this.textAlign = TextAlign.center,
  });

  final String text;
  final TextStyle style;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.hasBoundedWidth
          ? balancedWidth(
              text,
              DefaultTextStyle.of(context).style.merge(style),
              constraints.maxWidth,
              MediaQuery.textScalerOf(context),
            )
          : null;
      return SizedBox(
        width: width,
        child: Text(text, style: style, textAlign: textAlign),
      );
    },
  );
}

/// The narrowest width at which [text] still takes as few lines as it does
/// at [maxWidth], without breaking a word.
double balancedWidth(String text, TextStyle style, double maxWidth, TextScaler scaler) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  );
  final width = balancePainter(painter, maxWidth);
  painter.dispose();
  return width;
}

/// The same for a [painter] that has its text. Leaves it laid out at some
/// width; lay it out again. Text that is cut short keeps the full width.
double balancePainter(TextPainter painter, double maxWidth) {
  painter.layout(maxWidth: maxWidth);
  if (painter.didExceedMaxLines) return maxWidth;
  final fewest = painter.computeLineMetrics().length;
  if (fewest <= 1) return math.min(painter.width.ceilToDouble(), maxWidth);
  bool fits(double width) {
    painter.layout(maxWidth: width);
    return !painter.didExceedMaxLines && painter.computeLineMetrics().length <= fewest;
  }

  var low = math.min(painter.minIntrinsicWidth.ceilToDouble(), maxWidth);
  if (fits(low)) return low;
  var high = maxWidth;
  while (high - low > 1) {
    final middle = (low + high) / 2;
    if (fits(middle)) {
      high = middle;
    } else {
      low = middle;
    }
  }
  return math.min(high.ceilToDouble(), maxWidth);
}
