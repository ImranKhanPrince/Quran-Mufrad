import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'reader_rows.dart';

/// A list of rows whose heights a [RowRun] knows.
///
/// It does what `SliverVariedExtentList` does. That one adds up the heights
/// of all rows before the visible ones several times per frame, and needs
/// their number, which would mean laying out all of Al-Baqarah first. This
/// one asks the run, which looks distances up and makes rows on demand.
class RowSliver extends SliverMultiBoxAdaptorWidget {
  RowSliver({
    super.key,
    required this.run,
    required Widget Function(BuildContext context, ReaderRow row) builder,
  }) : super(
         delegate: SliverChildBuilderDelegate(
           (context, index) {
             final row = run[index];
             return row == null ? null : builder(context, row);
           },
           addAutomaticKeepAlives: false,
           addRepaintBoundaries: false,
           addSemanticIndexes: false,
         ),
       );

  final RowRun run;

  @override
  RenderSliverMultiBoxAdaptor createRenderObject(BuildContext context) =>
      _RenderRowSliver(run, childManager: context as SliverMultiBoxAdaptorElement);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderRowSliver).run = run;
}

class _RenderRowSliver extends RenderSliverFixedExtentBoxAdaptor {
  _RenderRowSliver(this._run, {required super.childManager});

  RowRun _run;
  set run(RowRun value) {
    if (value == _run) return;
    _run = value;
    markNeedsLayout();
  }

  @override
  double? get itemExtent => null;

  @override
  ItemExtentBuilder get itemExtentBuilder =>
      (index, _) => _run[index]?.height;

  @override
  double indexToLayoutOffset(double itemExtent, int index) => _run.startOf(index);

  @override
  int getMinChildIndexForScrollOffset(double scrollOffset, double itemExtent) =>
      _run.indexAt(scrollOffset);

  @override
  int getMaxChildIndexForScrollOffset(double scrollOffset, double itemExtent) =>
      _run.indexAt(scrollOffset);

  @override
  double computeMaxScrollOffset(SliverConstraints constraints, double itemExtent) {
    _run.reach(double.infinity);
    return _run.length;
  }

  @override
  double estimateMaxScrollOffset(
    SliverConstraints constraints, {
    int? firstIndex,
    int? lastIndex,
    double? leadingScrollOffset,
    double? trailingScrollOffset,
  }) => _run.estimatedLength;
}
