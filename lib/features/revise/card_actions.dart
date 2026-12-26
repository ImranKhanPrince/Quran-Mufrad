import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../ui/shell/shell.dart';

/// Widest the flashcard gets.
const double cardMaxWidth = 880;

/// Side padding of the flashcard and the summary.
double cardGutter(BuildContext context) => WindowClass.of(context).isCompact ? 20 : 48;

String flagName(Flag flag) => switch (flag) {
  Flag.root => 'Root',
  Flag.family => 'Family',
  Flag.meaning => 'Meaning',
};

/// The flashcard's column: gutters, and at most [cardMaxWidth] in the middle.
class CardColumn extends StatelessWidget {
  const CardColumn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: cardGutter(context)),
    child: Align(
      alignment: Alignment.topCenter,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: cardMaxWidth),
        child: SizedBox(width: double.infinity, child: child),
      ),
    ),
  );
}

/// The buttons at the bottom of a flashcard and of the summary, in the same
/// place on both. A single button takes the whole width.
class CardActions extends StatelessWidget {
  const CardActions({super.key, this.left, required this.right});

  final Widget? left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    final compact = WindowClass.of(context).isCompact;
    final left = this.left;
    final inset = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(
        top: compact ? 10 : 16,
        bottom: math.max(compact ? 30 : 40, inset + 10),
      ),
      child: CardColumn(
        child: left == null
            ? right
            : LayoutBuilder(
                builder: (context, constraints) {
                  // From 600 wide exactly under the first grade button.
                  final gap = compact ? 10.0 : 16.0;
                  final width = constraints.maxWidth;
                  return Row(
                    children: [
                      SizedBox(
                        width: compact ? (width - gap) / 2.15 : (width - 2 * gap) / 3,
                        child: left,
                      ),
                      SizedBox(width: gap),
                      Expanded(child: right),
                    ],
                  );
                },
              ),
      ),
    );
  }
}
