import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../theme/app_space.dart';

/// Lets a small control be touched in an area of at least [minSize] without
/// taking more room in the layout (spec 5: touch targets).
///
/// The extra area reaches out evenly on both sides, over the gaps around the
/// control. It cannot reach outside the parent, so leave the parent as large
/// as the target where that matters. Screen readers see the larger area too.
///
/// `Tappable` and every control in this folder already use it.
class HitArea extends SingleChildRenderObjectWidget {
  const HitArea({
    super.key,
    this.minSize = const Size.square(AppSpace.minTarget),
    this.mergeSemantics = true,
    required super.child,
  });

  final Size minSize;

  /// Whether the child becomes one node for screen readers. Turn off when it
  /// holds more than one control.
  final bool mergeSemantics;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderHitArea(minSize, mergeSemantics);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderHitArea)
        ..minSize = minSize
        ..mergeSemantics = mergeSemantics;
}

class _RenderHitArea extends RenderProxyBox {
  _RenderHitArea(this.minSize, this._mergeSemantics);

  Size minSize;

  bool _mergeSemantics;
  set mergeSemantics(bool value) {
    if (value == _mergeSemantics) return;
    _mergeSemantics = value;
    markNeedsSemanticsUpdate();
  }

  Rect get _target => Rect.fromCenter(
    center: size.center(Offset.zero),
    width: math.max(size.width, minSize.width),
    height: math.max(size.height, minSize.height),
  );

  @override
  Rect get semanticBounds => _mergeSemantics ? _target : super.semanticBounds;

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    if (_mergeSemantics) {
      config
        ..isSemanticBoundary = true
        ..isMergingSemanticsOfDescendants = true;
    }
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (size.contains(position)) return super.hitTest(result, position: position);
    if (child == null || size.isEmpty || !_target.contains(position)) return false;
    // Outside the control but close enough: treat it as a touch at its edge.
    final edge = Offset(
      position.dx.clamp(0, size.width - precisionErrorTolerance),
      position.dy.clamp(0, size.height - precisionErrorTolerance),
    );
    return result.addWithRawTransform(
      transform: MatrixUtils.forceToPoint(edge),
      position: edge,
      hitTest: (result, position) => child!.hitTest(result, position: edge),
    );
  }
}
