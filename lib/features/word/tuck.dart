import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Takes [top] and [bottom] less room than its child: a negative margin.
///
/// Interface Arabic has a box of 2.0em, most of it air. Where it shares a
/// tight line with Latin text the box may reach over its neighbours. Nothing
/// is clipped, and the whole child can be touched.
class Tuck extends SingleChildRenderObjectWidget {
  const Tuck({super.key, this.top = 0, this.bottom = 0, required super.child});

  final double top;
  final double bottom;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTuck(top, bottom);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderTuck).set(top, bottom);
}

class _RenderTuck extends RenderShiftedBox {
  _RenderTuck(this._top, this._bottom) : super(null);

  double _top;
  double _bottom;

  void set(double top, double bottom) {
    if (top == _top && bottom == _bottom) return;
    _top = top;
    _bottom = bottom;
    markNeedsLayout();
  }

  static BoxConstraints _forChild(BoxConstraints c) =>
      BoxConstraints(minWidth: c.minWidth, maxWidth: c.maxWidth);

  Size _sizeFor(Size child, BoxConstraints constraints) =>
      constraints.constrain(Size(child.width, math.max(0, child.height - _top - _bottom)));

  @override
  double computeMinIntrinsicHeight(double width) =>
      math.max(0, super.computeMinIntrinsicHeight(width) - _top - _bottom);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      math.max(0, super.computeMaxIntrinsicHeight(width) - _top - _bottom);

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _sizeFor(child!.getDryLayout(_forChild(constraints)), constraints);

  @override
  double? computeDryBaseline(BoxConstraints constraints, TextBaseline baseline) {
    final inside = child!.getDryBaseline(_forChild(constraints), baseline);
    return inside == null ? null : inside - _top;
  }

  @override
  void performLayout() {
    final child = this.child!..layout(_forChild(constraints), parentUsesSize: true);
    size = _sizeFor(child.size, constraints);
    (child.parentData! as BoxParentData).offset = Offset(0, -_top);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!((Offset(0, -_top) & child!.size).contains(position))) return false;
    if (!hitTestChildren(result, position: position)) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }
}
