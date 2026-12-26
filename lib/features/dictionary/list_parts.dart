import 'dart:math' as math;

import 'package:flutter/rendering.dart' show SliverLayoutDimensions;
import 'package:flutter/widgets.dart';

import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import 'extent_table.dart';

/// Height of a root row and of a word row, before the text size.
const double listRowHeight = 68;

/// Height of a surah heading, before the text size.
const double listHeadingHeight = 44;

/// Height of a letter heading, before the text size. At 26 the ink of the
/// letters goes from 25 above the line (أ) to 13 below it (ج).
const double letterHeadingHeight = 52;

/// Side padding that keeps a list column at most 760 wide and centred, with
/// at least the Library's gutter.
double sidePaddingFor(double width) => math.max(width < 600 ? 20 : 48, (width - 760) / 2);

/// Builds the rows of an [ExtentTable] as they come into view, and tells the
/// list its exact length. Flutter would guess it from the rows on screen, and
/// a jump near the end would then miss.
class ExtentTableDelegate extends SliverChildBuilderDelegate {
  ExtentTableDelegate(this.table, NullableIndexedWidgetBuilder builder)
    : super(builder, childCount: table.length);

  final ExtentTable<Object> table;

  @override
  double estimateMaxScrollOffset(
    int firstIndex,
    int lastIndex,
    double leadingScrollOffset,
    double trailingScrollOffset,
  ) => table.extent;
}

extension ExtentTableBuilder on ExtentTable<Object> {
  /// For the `itemExtentBuilder` of a list.
  double? extentBuilder(int index, SliverLayoutDimensions _) =>
      index < length ? extentAt(index) : null;
}

/// A heading in a long list: Latin on the left and Arabic on the right, on
/// one baseline, with a line under it as between family groups.
class ListHeading extends StatelessWidget {
  const ListHeading({super.key, required this.text, required this.arabic, this.baseline = 27});

  final InlineSpan text;
  final Widget arabic;

  /// From the top of the row, before the text size.
  final double baseline;

  @override
  Widget build(BuildContext context) {
    final baseline = scaled(context, this.baseline);
    return Semantics(
      header: true,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Baseline(
                  baseline: baseline,
                  baselineType: TextBaseline.alphabetic,
                  child: Text.rich(text, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
              const SizedBox(width: AppSpace.s16),
              Baseline(baseline: baseline, baselineType: TextBaseline.alphabetic, child: arabic),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Hairline(color: AppColors.of(context).border),
          ),
        ],
      ),
    );
  }
}

/// The touch area of a row of a long list, with a divider under it.
class ListRowFrame extends StatelessWidget {
  const ListRowFrame({super.key, required this.onTap, this.semanticLabel, required this.child});

  final VoidCallback onTap;
  final String? semanticLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      Positioned.fill(
        child: Tappable(
          onTap: onTap,
          outset: const EdgeInsets.symmetric(horizontal: AppSpace.s12),
          focusOffset: -2,
          semanticLabel: semanticLabel,
          child: child,
        ),
      ),
      const Positioned(left: 0, right: 0, bottom: 0, child: Hairline()),
    ],
  );
}

/// A row of a long list, 68 high with a divider under it: two lines of Latin
/// on the left, [arabic] on the right with its baseline 33 below the top,
/// and room for a mark from 52 to 56 (design spec 7.9 and 16). With larger
/// text the row grows evenly above and below the Arabic.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.title,
    required this.detail,
    required this.arabic,
    this.beside,
    required this.mark,
    required this.onTap,
    this.semanticLabel,
  });

  /// Size of [arabic].
  static const double arabicSize = 26;

  final Widget title;
  final Widget detail;

  /// A root as an [ArabicText], or a dictionary word as an [ArabicWord], which
  /// follows the font. Both at [arabicSize].
  final Widget arabic;

  /// A dictionary word to the left of [arabic], quieter, on the same baseline.
  final String? beside;
  final Widget mark;
  final VoidCallback onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final extra = (scaled(context, listRowHeight) - listRowHeight) / 2;
    final beside = this.beside;
    Widget onBaseline(Widget child) => Baseline(
      baseline: 33 + extra,
      baselineType: TextBaseline.alphabetic,
      child: child,
    );
    return ListRowFrame(
      onTap: onTap,
      semanticLabel: semanticLabel,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Padding(
              // The divider belongs to the row.
              padding: const EdgeInsets.only(bottom: 1),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [title, detail],
              ),
            ),
          ),
          const SizedBox(width: AppSpace.s16),
          if (beside != null) ...[
            onBaseline(ArabicWord(beside, size: 22, color: AppColors.of(context).t2)),
            const SizedBox(width: AppSpace.s24),
          ],
          SizedBox(
            height: double.infinity,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topRight,
              children: [
                onBaseline(arabic),
                Positioned(top: 52 + extra, right: 0, child: mark),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
