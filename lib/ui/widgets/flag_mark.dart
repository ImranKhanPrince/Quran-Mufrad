import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../shell/app_scope.dart';
import '../theme/theme.dart';
import 'mark_painter.dart';

/// The three-bar mark of a word: root, family, meaning, always left to
/// right. Animates by itself when [mark] changes.
///
/// ```dart
/// FlagMark(store.markOf(lemma))                       // 42 x 4
/// FlagMark(mark, size: MarkSize.lg)                   // 56 x 5, word panel
/// FlagMark(mark, listRow: true)                       // Library, root page
/// ```
class FlagMark extends StatelessWidget {
  const FlagMark(
    this.mark, {
    super.key,
    this.size = MarkSize.sm,
    this.listRow = false,
    this.semantics = true,
  });

  /// Every flag known: the app's own sign (rail, launch, Settings).
  static const WordMark allKnown = WordMark(
    status: WordStatus.learning,
    root: true,
    family: true,
    meaning: true,
    rootApplicable: true,
    familyApplicable: true,
  );

  final WordMark mark;
  final MarkSize size;

  /// Thicker remembered line, for rows that end in a divider.
  final bool listRow;

  /// Whether screen readers hear the state. Turn off where a label around
  /// the mark already says it.
  final bool semantics;

  @override
  Widget build(BuildContext context) => _AnimatedShapes(
    size: size.size,
    value: mark,
    motion: markMotion,
    shapes: (mark, _, ratio) =>
        wordMarkShapes(mark, size: size, listRow: listRow, devicePixelRatio: ratio),
    label: semantics ? describeMark(mark) : null,
  );
}

/// A [FlagMark] that follows [lemma] in the store and rebuilds only itself.
class LemmaMark extends StatelessWidget {
  const LemmaMark(
    this.lemma, {
    super.key,
    this.size = MarkSize.sm,
    this.listRow = false,
    this.semantics = true,
  });

  final Lemma lemma;
  final MarkSize size;
  final bool listRow;
  final bool semantics;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: AppScope.of(context).store.watch(lemma),
    builder: (context, mark, _) =>
        FlagMark(mark, size: size, listRow: listRow, semantics: semantics),
  );
}

/// The current state of one [flag], 12 x 4, beside the labels Root, Family
/// and Meaning (`single` in the spec). Silent for screen readers.
class SingleFlagMark extends StatelessWidget {
  const SingleFlagMark(this.mark, this.flag, {super.key});

  final WordMark mark;
  final Flag flag;

  @override
  Widget build(BuildContext context) => _AnimatedShapes(
    size: Size(MarkSize.sm.slot, MarkSize.sm.height),
    value: mark,
    motion: (_, _) => AppMotion.flag,
    shapes: (mark, _, ratio) => singleMarkShapes(mark, flag, devicePixelRatio: ratio),
  );
}

/// The bar or dash at the foot of a grade button, 4 high and as wide as its
/// parent allows (`foot` in the spec). Silent for screen readers.
class FootFlagMark extends StatelessWidget {
  const FootFlagMark(this.flag, {super.key, required this.on});

  final Flag flag;
  final bool on;

  @override
  Widget build(BuildContext context) => _AnimatedShapes(
    size: Size(double.infinity, MarkSize.sm.height),
    value: on,
    motion: (_, _) => AppMotion.flag,
    shapes: (on, size, ratio) =>
        footMarkShapes(flag, on: on, width: size.width, devicePixelRatio: ratio),
  );
}

typedef _ShapesOf<T> = List<MarkShape> Function(T value, Size size, double devicePixelRatio);

/// Paints the shapes of [value] and moves between them when it changes.
class _AnimatedShapes<T> extends StatefulWidget {
  const _AnimatedShapes({
    required this.size,
    required this.value,
    required this.motion,
    required this.shapes,
    this.label,
  });

  final Size size;
  final T value;
  final Motion Function(T from, T to) motion;
  final _ShapesOf<T> shapes;
  final String? label;

  @override
  State<_AnimatedShapes<T>> createState() => _AnimatedShapesState<T>();
}

class _AnimatedShapesState<T> extends State<_AnimatedShapes<T>>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progress = AnimationController(vsync: this, value: 1);
  late T _from = widget.value;
  Curve _curve = Curves.linear;

  @override
  void didUpdateWidget(_AnimatedShapes<T> old) {
    super.didUpdateWidget(old);
    if (old.value == widget.value) return;
    final motion = widget.motion(old.value, widget.value);
    _from = old.value;
    _curve = motion.curve;
    _progress.duration = motion.of(context);
    _progress.forward(from: 0);
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final paint = CustomPaint(
      size: widget.size,
      painter: _ShapesPainter<T>(
        progress: _progress,
        curve: _curve,
        from: _from,
        to: widget.value,
        shapes: widget.shapes,
        colors: AppColors.of(context),
        devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      ),
    );
    final label = widget.label;
    return label == null ? paint : Semantics(label: label, child: paint);
  }
}

class _ShapesPainter<T> extends CustomPainter {
  _ShapesPainter({
    required this.progress,
    required this.curve,
    required this.from,
    required this.to,
    required this.shapes,
    required this.colors,
    required this.devicePixelRatio,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final Curve curve;
  final T from;
  final T to;
  final _ShapesOf<T> shapes;
  final AppColors colors;
  final double devicePixelRatio;

  @override
  void paint(Canvas canvas, Size size) {
    final moving = progress.value < 1 && from != to;
    paintMarkShapes(
      canvas,
      Offset.zero,
      shapes(to, size, devicePixelRatio),
      colors,
      from: moving ? shapes(from, size, devicePixelRatio) : null,
      t: moving ? curve.transform(progress.value) : 1,
      devicePixelRatio: devicePixelRatio,
    );
  }

  // Made anew only when the mark's widget rebuilds, and cheap to paint.
  @override
  bool shouldRepaint(_ShapesPainter<T> old) => true;
}
