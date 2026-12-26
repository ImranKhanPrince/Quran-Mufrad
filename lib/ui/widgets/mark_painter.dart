import 'dart:math' as math;
import 'dart:ui';

import '../../core/core.dart' show Flag, WordMark;
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';

/// The measures of a three-slot mark (design spec 4.2).
enum MarkSize {
  /// 42 x 4: reader, lists, key, flashcard, rail.
  sm(slot: 12, height: 4, gap: 3, dash: 6),

  /// 56 x 5: under the word in the word panel.
  lg(slot: 16, height: 5, gap: 4, dash: 8);

  const MarkSize({required this.slot, required this.height, required this.gap, required this.dash});

  /// Width of one flag's place.
  final double slot;
  final double height;
  final double gap;

  /// Width of the not-yet dash.
  final double dash;

  double get width => slot * 3 + gap * 2;
  Size get size => Size(width, height);
}

const double _dashHeight = 2;

/// What a [MarkShape] is painted in.
enum MarkInk {
  root,
  family,
  meaning,

  /// `AppColors.mark`: dashes and the remembered line.
  neutral;

  static MarkInk of(Flag flag) => values[flag.index];

  Color color(AppColors c) => switch (this) {
    root => c.root,
    family => c.family,
    meaning => c.meaning,
    neutral => c.mark,
  };
}

/// One drawn piece of a mark, in logical pixels from the mark's top left.
class MarkShape {
  const MarkShape(this.slot, this.rect, this.ink, {this.radius = 0, this.hollow = false});

  /// 0 root, 1 family, 2 meaning, 3 the remembered line.
  final int slot;
  final Rect rect;
  final MarkInk ink;
  final double radius;

  /// A 1px outline drawn inside [rect]: "not collected, root already met".
  final bool hollow;

  @override
  bool operator ==(Object other) =>
      other is MarkShape &&
      other.slot == slot &&
      other.rect == rect &&
      other.ink == ink &&
      other.radius == radius &&
      other.hollow == hollow;

  @override
  int get hashCode => Object.hash(slot, rect, ink, radius, hollow);

  @override
  String toString() => 'MarkShape($slot, $rect, $ink, r$radius${hollow ? ', hollow' : ''})';
}

/// [value] moved to the nearest physical pixel.
double _snap(double value, double ratio) => (value * ratio).roundToDouble() / ratio;

Rect _snapRect(Rect r, double ratio) => Rect.fromLTRB(
  _snap(r.left, ratio),
  _snap(r.top, ratio),
  _snap(r.right, ratio),
  _snap(r.bottom, ratio),
);

MarkShape _bar(int slot, Rect box, MarkInk ink, {bool hollow = false}) =>
    MarkShape(slot, box, ink, radius: box.height / 2, hollow: hollow);

MarkShape _dash(int slot, Rect box, double width, double ratio) => MarkShape(
  slot,
  _snapRect(Rect.fromCenter(center: box.center, width: width, height: _dashHeight), ratio),
  MarkInk.neutral,
);

/// The shapes of the three-slot mark of [mark] (design spec 4.1).
///
/// [listRow] draws the remembered line thicker, so that it is not mistaken
/// for the divider under the row.
List<MarkShape> wordMarkShapes(
  WordMark mark, {
  MarkSize size = MarkSize.sm,
  bool listRow = false,
  double devicePixelRatio = 1,
}) {
  Rect slot(int i) => Rect.fromLTWH(i * (size.slot + size.gap), 0, size.slot, size.height);
  if (mark.remembered) {
    final physical = listRow
        ? (1.5 * devicePixelRatio).ceilToDouble()
        : math.max(1.0, devicePixelRatio.roundToDouble());
    final height = physical / devicePixelRatio;
    final top = _snap((size.height - height) / 2, devicePixelRatio);
    return [MarkShape(3, Rect.fromLTWH(0, top, size.width, height), MarkInk.neutral)];
  }
  if (mark.learning) {
    return [
      for (final flag in Flag.values)
        if (mark.applicable(flag))
          mark.knows(flag)
              ? _bar(flag.index, slot(flag.index), MarkInk.of(flag))
              : _dash(flag.index, slot(flag.index), size.dash, devicePixelRatio),
    ];
  }
  return [if (mark.familiarRoot) _bar(0, slot(0), MarkInk.root, hollow: true)];
}

/// The shape beside the label of one [flag] (`single` in the spec): its
/// current state. Drawn in a 12 x 4 box.
List<MarkShape> singleMarkShapes(WordMark mark, Flag flag, {double devicePixelRatio = 1}) {
  final box = Offset.zero & Size(MarkSize.sm.slot, MarkSize.sm.height);
  if (!mark.applicable(flag)) return const [];
  if (mark.collected && mark.knows(flag)) return [_bar(flag.index, box, MarkInk.of(flag))];
  if (!mark.collected && flag == Flag.root && mark.familiarRoot) {
    return [_bar(0, box, MarkInk.root, hollow: true)];
  }
  return [_dash(flag.index, box, MarkSize.sm.dash, devicePixelRatio)];
}

/// The shape at the foot of a grade button (`foot`): a bar over the full
/// [width] when [on], otherwise a 14 x 2 dash at the left.
List<MarkShape> footMarkShapes(
  Flag flag, {
  required bool on,
  required double width,
  double devicePixelRatio = 1,
}) {
  final box = Rect.fromLTWH(0, 0, width, MarkSize.sm.height);
  if (on) return [_bar(flag.index, box, MarkInk.of(flag))];
  return [_dash(flag.index, const Rect.fromLTWH(0, 0, 14, 4), 14, devicePixelRatio)];
}

/// How a mark moves from one state to another (design spec, section 6):
/// bars to line for remembered, a fade for collecting, dash to bar for a flag.
Motion markMotion(WordMark from, WordMark to) {
  if (from.remembered != to.remembered) return AppMotion.remember;
  if (from.collected != to.collected) return AppMotion.collect;
  return AppMotion.flag;
}

/// Paints [shapes] with their top left at [topLeft], moved to whole physical
/// pixels.
///
/// While something changes, pass the shapes it had before as [from] and the
/// curved progress as [t]. A solid shape that stays in its slot grows into
/// its new form from its centre; everything else cross-fades.
void paintMarkShapes(
  Canvas canvas,
  Offset topLeft,
  List<MarkShape> shapes,
  AppColors colors, {
  List<MarkShape>? from,
  double t = 1,
  required double devicePixelRatio,
}) {
  if (shapes.isEmpty && (from == null || t >= 1)) return;
  // The canvas already carries the offsets of the widgets around it, so the
  // snapping has to include them.
  final transform = canvas.getTransform();
  final moved = Offset(transform[12], transform[13]);
  final global = topLeft + moved;
  final origin =
      Offset(_snap(global.dx, devicePixelRatio), _snap(global.dy, devicePixelRatio)) - moved;

  if (from == null || t >= 1) {
    for (final s in shapes) {
      _paintShape(canvas, origin, s.rect, s.radius, s.ink.color(colors), s.hollow);
    }
    return;
  }
  for (final old in from) {
    final next = shapes.where((s) => s.slot == old.slot && !s.hollow && !old.hollow).firstOrNull;
    if (next == null) {
      final color = old.ink.color(colors);
      _paintShape(
        canvas,
        origin,
        old.rect,
        old.radius,
        color.withValues(alpha: color.a * (1 - t)),
        old.hollow,
      );
    } else {
      _paintShape(
        canvas,
        origin,
        Rect.lerp(old.rect, next.rect, t)!,
        lerpDouble(old.radius, next.radius, t)!,
        Color.lerp(old.ink.color(colors), next.ink.color(colors), t)!,
        false,
      );
    }
  }
  for (final s in shapes) {
    if (from.any((old) => old.slot == s.slot && !old.hollow && !s.hollow)) continue;
    final color = s.ink.color(colors);
    _paintShape(canvas, origin, s.rect, s.radius, color.withValues(alpha: color.a * t), s.hollow);
  }
}

void _paintShape(Canvas canvas, Offset origin, Rect rect, double radius, Color color, bool hollow) {
  final box = rect.shift(origin);
  final paint = Paint()..color = color;
  if (hollow) {
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawRRect(
      RRect.fromRectAndRadius(box.deflate(0.5), Radius.circular(radius - 0.5)),
      paint,
    );
  } else if (radius > 0) {
    canvas.drawRRect(RRect.fromRectAndRadius(box, Radius.circular(radius)), paint);
  } else {
    canvas.drawRect(box, paint..isAntiAlias = false);
  }
}

/// Paints the mark of one word straight onto a canvas, for painters that
/// draw whole lines (the reader). [topLeft] is the top left of the 42 x 4
/// box. For a transition pass [from] and the curved progress [t]; take the
/// time and curve from [markMotion].
void paintWordMark(
  Canvas canvas,
  Offset topLeft,
  WordMark mark,
  AppColors colors, {
  MarkSize size = MarkSize.sm,
  bool listRow = false,
  WordMark? from,
  double t = 1,
  required double devicePixelRatio,
}) {
  List<MarkShape> shapes(WordMark m) =>
      wordMarkShapes(m, size: size, listRow: listRow, devicePixelRatio: devicePixelRatio);
  paintMarkShapes(
    canvas,
    topLeft,
    shapes(mark),
    colors,
    from: from == null || t >= 1 ? null : shapes(from),
    t: t,
    devicePixelRatio: devicePixelRatio,
  );
}

/// What a screen reader says about [mark]: "Learning. Root known, family
/// known, meaning not yet." Empty for a word that cannot be collected.
String describeMark(WordMark mark) {
  if (mark.remembered) return 'Remembered.';
  if (mark.learning) {
    final parts = [
      for (final f in Flag.values)
        if (mark.applicable(f)) '${f.name} ${mark.knows(f) ? 'known' : 'not yet'}',
    ].join(', ');
    return 'Learning. ${parts[0].toUpperCase()}${parts.substring(1)}.';
  }
  return mark.familiarRoot ? 'Not collected. You have met its root.' : 'Not collected.';
}
