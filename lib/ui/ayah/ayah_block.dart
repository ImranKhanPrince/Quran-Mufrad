import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../shell/app_scope.dart';
import 'ayah_layout.dart';
import 'ayah_line_view.dart';
import 'ayah_metrics.dart';

/// A whole ayah as a column of lines, for flashcards and previews. It takes
/// the width it is given (the text column, gutters excluded). The reader, whose
/// ayahs can be forty lines long, lists [AyahLineView]s instead.
///
/// ```dart
/// AyahBlock(
///   ayah: ayah,
///   metrics: AyahMetrics.flashcardOf(context, store.settings.value),
///   selected: loc,
///   maxLines: showWhole ? null : 3,
/// )
/// ```
///
/// With [maxLines], a longer ayah shows only the lines around [selected]
/// (design spec 7.6). To know beforehand whether that happens, for the link
/// "Show the whole ayah", use [isLong] inside a `LayoutBuilder`.
///
/// The arguments it shares with [AyahLineView] mean the same there. The block
/// contains a `LayoutBuilder`, so it cannot stand in an `IntrinsicHeight` or
/// `IntrinsicWidth`.
class AyahBlock extends StatefulWidget {
  const AyahBlock({
    super.key,
    required this.ayah,
    required this.metrics,
    this.selected,
    this.selectedLineKey,
    this.focused,
    this.maxLines,
    this.hidesGloss,
    this.onTap,
    this.onLongPress,
  });

  final Ayah ayah;
  final AyahMetrics metrics;

  /// The selected word, or on a flashcard the word being revised.
  final WordLoc? selected;

  /// Finds the line that holds [selected], to scroll by it.
  final GlobalKey? selectedLineKey;
  final WordLoc? focused;

  /// Show at most this many lines, those around [selected] or, without one,
  /// the first. Null shows all.
  final int? maxLines;
  final bool Function(Word word)? hidesGloss;
  final ValueChanged<Word>? onTap;
  final ValueChanged<Word>? onLongPress;

  /// Whether [ayah] takes more than [lines] lines in a text column of
  /// [width].
  static bool isLong(
    BuildContext context,
    Ayah ayah, {
    required AyahMetrics metrics,
    required double width,
    int lines = 3,
  }) =>
      layoutAyah(
        ayah.words,
        width: width,
        metrics: metrics,
        script: AppScope.of(context).script,
      ).length >
      lines;

  @override
  State<AyahBlock> createState() => _AyahBlockState();
}

class _AyahBlockState extends State<AyahBlock> {
  AyahLayout? _last;

  /// Kept between builds, so that the lines keep their painted text.
  AyahLayout _layout(double width) {
    final script = AppScope.of(context).script;
    final last = _last;
    if (last != null &&
        last.ayah == widget.ayah &&
        last.metrics == widget.metrics &&
        last.width == width &&
        last.script == script) {
      return last;
    }
    return _last = AyahLayout(widget.ayah, width: width, metrics: widget.metrics, script: script);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final layout = _layout(constraints.maxWidth);
      final max = widget.maxLines;
      final lines = max == null
          ? layout.lines
          : layout.linesAround(widget.selected?.word ?? 1, count: max);
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [for (final line in lines) _line(line)],
      );
    },
  );

  Widget _line(AyahLine line) {
    final view = AyahLineView(
      line,
      key: ValueKey(line.index),
      selected: widget.selected,
      focused: widget.focused,
      hidesGloss: widget.hidesGloss,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
    );
    final key = widget.selectedLineKey;
    return key != null && line.contains(widget.selected)
        ? KeyedSubtree(key: key, child: view)
        : view;
  }
}
