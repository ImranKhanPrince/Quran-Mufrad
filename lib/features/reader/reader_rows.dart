import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../ui/ayah/ayah.dart';
import '../../ui/theme/theme.dart' show AppType;
import 'reader_metrics.dart';

/// One row of the reader's list. A surah is flattened into these, so that a
/// long ayah is many small rows and all heights are known before anything is
/// built (design spec 7.1, "Speed").
@immutable
sealed class ReaderRow {
  const ReaderRow({required this.ayah, required this.height});

  /// The ayah it belongs to, 0 for [LeadRow].
  final int ayah;

  /// Whole pixels.
  final double height;
}

/// What stands above the first ayah: a little space, and the basmala where
/// the surah has one.
class LeadRow extends ReaderRow {
  const LeadRow({required super.height, required this.hasBasmala}) : super(ayah: 0);

  final bool hasBasmala;
}

/// The ayah number above the lines.
class NumberRow extends ReaderRow {
  const NumberRow({required super.ayah, required super.height});
}

/// One line of Arabic.
class LineRow extends ReaderRow {
  LineRow({required this.line, this.inset = 0, this.hangsNumber = false})
    : super(ayah: line.ayah, height: inset + line.height);

  final AyahLine line;

  /// Space above the line: the top of the ayah, when the number hangs.
  final double inset;

  /// Shows the ayah number in the column on the left.
  final bool hangsNumber;
}

/// The end of an ayah: the translation (when it is on), the space below with the
/// link to the tafsir in it, and the line to the next ayah.
class FootRow extends ReaderRow {
  const FootRow({
    required super.ayah,
    required super.height,
    required this.text,
    required this.textHeight,
    required this.spaceBelow,
    required this.hasDivider,
  });

  /// The translation, or null when translations are off.
  final String? text;
  final double textHeight;

  /// The empty strip above the dividing line.
  final double spaceBelow;
  final bool hasDivider;

  /// Where the translation ends, 0 without one.
  double get contentHeight => text == null ? 0 : ReaderMetrics.translationGap + textHeight;
}

/// The rows of each ayah of one surah, made when first asked for and kept.
class ReaderBlocks {
  ReaderBlocks({
    required this.surah,
    required this.metrics,
    required this.width,
    required this.script,
  }) : _layouts = AyahLayouts(
         metrics: metrics.ayah,
         width: metrics.textWidth(width),
         script: script,
       ) {
    var words = 0;
    _wordsUpTo = [0, for (final ayah in surah.ayahs) words += ayah.words.length];
  }

  final Surah surah;
  final ReaderMetrics metrics;
  final QuranScript script;

  /// Of the whole page, gutters included.
  final double width;
  final AyahLayouts _layouts;
  final Map<int, List<ReaderRow>> _blocks = {};

  /// Index: ayah number. How many words the surah has up to its end.
  late final List<int> _wordsUpTo;

  /// The number of the last ayah.
  int get last => surah.ayahs.length;

  AyahLayout layoutOf(int ayah) => _layouts.of(surah.ayah(ayah));

  /// The rows of [ayah] from top to bottom; 0 gives what is above ayah 1.
  List<ReaderRow> of(int ayah) => _blocks[ayah] ??= ayah == 0 ? _lead() : _rowsOf(ayah);

  List<ReaderRow> _lead() {
    final basmala = surah.meta.bismillahPre;
    final height =
        metrics.leadTop + (basmala ? basmalaTop + AppType.arabicHeight * metrics.ayah.q : 0);
    return [if (height > 0) LeadRow(height: height.ceilToDouble(), hasBasmala: basmala)];
  }

  /// Space above the basmala.
  static const double basmalaTop = 8;

  List<ReaderRow> _rowsOf(int number) {
    final lines = layoutOf(number).lines;
    final translation = metrics.showTranslation ? surah.ayah(number).translation : null;
    final textHeight = translation == null ? 0.0 : _heightOf(translation);
    final spaceBelow = translation == null ? metrics.bottomWithoutText : metrics.bottom;
    final hasDivider = number < last;
    return List.unmodifiable([
      if (!metrics.numberHangs)
        NumberRow(
          ayah: number,
          height: metrics.top + metrics.numberHeight + ReaderMetrics.numberGap,
        ),
      for (final line in lines)
        if (metrics.numberHangs && line.index == 0)
          LineRow(line: line, inset: metrics.top + ReaderMetrics.numberGap, hangsNumber: true)
        else
          LineRow(line: line),
      FootRow(
        ayah: number,
        height:
            ((translation == null ? 0 : ReaderMetrics.translationGap + textHeight) +
                    spaceBelow +
                    (hasDivider ? 1 : 0))
                .ceilToDouble(),
        text: translation,
        textHeight: textHeight,
        spaceBelow: spaceBelow,
        hasDivider: hasDivider,
      ),
    ]);
  }

  double _heightOf(String text) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: metrics.translation),
      textDirection: TextDirection.ltr,
      textScaler: metrics.textScaler,
    )..layout(maxWidth: metrics.translationWidth(width));
    final height = painter.height;
    painter.dispose();
    return height;
  }

  int _wordsBetween(int first, int last) =>
      last < first ? 0 : _wordsUpTo[last] - _wordsUpTo[math.max(0, first - 1)];
}

/// Rows one after another in one direction from a starting ayah, with their
/// distances. It grows as far as somebody looks, so opening a long surah in
/// the middle costs no more than opening a short one.
class RowRun {
  RowRun.down(this._blocks, {required int from}) : upwards = false, _first = from, _next = from;
  RowRun.up(this._blocks, {required int from}) : upwards = true, _first = from, _next = from;

  final ReaderBlocks _blocks;

  /// Whether index 0 is the lowest row and the distances count upwards.
  final bool upwards;
  final int _first;
  int _next;

  final List<ReaderRow> _rows = [];

  /// Distance from the start of the run to each row, and to the end of the
  /// last one.
  final List<double> _starts = [0];
  final Map<int, int> _blockStart = {};

  bool get isComplete => upwards ? _next < 0 : _next > _blocks.last;

  /// Total length of the rows made so far; exact once [isComplete].
  double get length => _starts.last;

  void _grow() {
    final rows = _blocks.of(_next);
    _blockStart[_next] = _rows.length;
    for (final row in upwards ? rows.reversed : rows) {
      _rows.add(row);
      _starts.add(_starts.last + row.height);
    }
    _next += upwards ? -1 : 1;
  }

  /// Makes rows until the run is at least [distance] long, if it can be.
  void reach(double distance) {
    while (length <= distance && !isComplete) {
      _grow();
    }
  }

  /// The row at [index], or null past the end.
  ReaderRow? operator [](int index) {
    while (_rows.length <= index && !isComplete) {
      _grow();
    }
    return index < _rows.length ? _rows[index] : null;
  }

  /// Distance to the beginning of row [index], or to the end of the run.
  double startOf(int index) {
    this[index];
    return _starts[math.min(index, _rows.length)];
  }

  /// The row at [distance]; the last row beyond the end, 0 in an empty run.
  int indexAt(double distance) {
    reach(distance);
    var low = 0;
    var high = _rows.length - 1;
    while (low < high) {
      final middle = (low + high + 1) ~/ 2;
      if (_starts[middle] <= distance) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return low;
  }

  /// The whole length, guessed from the number of words that are still to
  /// come.
  double get estimatedLength {
    if (isComplete) return length;
    final done = upwards
        ? _blocks._wordsBetween(_next + 1, _first)
        : _blocks._wordsBetween(_first, _next - 1);
    final left = upwards
        ? _blocks._wordsBetween(1, _next)
        : _blocks._wordsBetween(_next, _blocks.last);
    if (done == 0) return length + left * 40;
    return length * (done + left) / done;
  }

  /// Index of the row [inBlock] (counted from the top) of [ayah].
  int _indexOf(int ayah, int inBlock) {
    while (!_blockStart.containsKey(ayah) && !isComplete) {
      _grow();
    }
    final start = _blockStart[ayah]!;
    return upwards ? start + _blocks.of(ayah).length - 1 - inBlock : start + inBlock;
  }
}

/// A place in the text that survives a new layout: a word (or, with [word]
/// 0, the top of an ayah) and how far below its usual place at the top of the
/// window it stands.
@immutable
class ReadingSpot {
  const ReadingSpot(this.ayah, this.word, this.below);

  final int ayah;
  final int word;
  final double below;
}

/// All rows of a surah, placed around the ayah [anchor]: scroll offset 0 is
/// the top of that ayah, what comes before has negative offsets.
class ReaderRows {
  ReaderRows(this.blocks, {required this.anchor})
    : below = RowRun.down(blocks, from: anchor == 1 ? 0 : anchor),
      above = RowRun.up(blocks, from: anchor == 1 ? -1 : anchor - 1);

  /// Rows for opening at [ayah] in a window [height] high. Near the end of
  /// the surah the anchor is an earlier ayah, so that the text still fills
  /// the window.
  factory ReaderRows.around(ReaderBlocks blocks, int ayah, {required double height}) {
    var rows = ReaderRows(blocks, anchor: ayah);
    while (rows.anchor > 1 && rows.endsWithin(height)) {
      rows = ReaderRows(blocks, anchor: rows.anchor - 1);
    }
    return rows;
  }

  final ReaderBlocks blocks;
  final int anchor;
  final RowRun below;
  final RowRun above;

  /// Whether the surah ends less than [height] below the anchor.
  bool endsWithin(double height) {
    below.reach(height);
    return below.isComplete && below.length < height;
  }

  double _topOf(int ayah, int inBlock) {
    if (ayah >= anchor || (ayah == 0 && anchor == 1)) {
      return below.startOf(below._indexOf(ayah, inBlock));
    }
    return -above.startOf(above._indexOf(ayah, inBlock) + 1);
  }

  /// Scroll offset of the top of [ayah]. Ayah 1 begins with what is above it.
  double topOfAyah(int ayah) =>
      ayah <= 1 && blocks.of(0).isNotEmpty ? _topOf(0, 0) : _topOf(ayah, 0);

  /// The line that holds [word] of [ayah], and the scroll offset of its top.
  (AyahLine, double) lineOf(int ayah, int word) {
    final rows = blocks.of(ayah);
    final index = blocks.layoutOf(ayah).lineOf(word) + (blocks.metrics.numberHangs ? 0 : 1);
    final row = rows[index] as LineRow;
    return (row.line, _topOf(ayah, index) + row.inset);
  }

  /// Scroll offsets between which the highlight of the word at [loc] lies.
  ({double top, double bottom}) rangeOf(WordLoc loc) {
    final (line, top) = lineOf(loc.ayah, loc.word);
    final area = line.highlightOf(line.cellOf(loc)!);
    return (top: top + area.top, bottom: top + area.bottom);
  }

  /// Whether the word at [loc] can be seen in a window [height] high that
  /// starts at [offset]; with [wholly], all of its highlight.
  bool shows(WordLoc loc, double offset, double height, {bool wholly = false}) {
    if (loc.surah != blocks.surah.meta.number) return false;
    // Look at the ayahs first: finding a word far away means laying out
    // everything in between.
    if (loc.ayah < rowAt(offset).$1.ayah || loc.ayah > rowAt(offset + height).$1.ayah) {
      return false;
    }
    final range = rangeOf(loc);
    return wholly
        ? range.top >= offset && range.bottom <= offset + height
        : range.bottom > offset && range.top < offset + height;
  }

  /// The row at a scroll offset, and its top.
  (ReaderRow, double) rowAt(double offset) {
    if (offset < 0) {
      final index = above.indexAt(-offset - 0.001);
      final row = above[index];
      if (row != null) return (row, -above.startOf(index + 1));
    }
    final index = below.indexAt(math.max(0, offset));
    return (below[index]!, below.startOf(index));
  }

  /// The ayah a window that starts at [offset] shows first. One of which only
  /// the space at its end is left does not count.
  int topAyah(double offset) {
    final (row, top) = rowAt(offset);
    if (row is FootRow && row.ayah < blocks.last && offset > top + row.contentHeight - 4) {
      return row.ayah + 1;
    }
    return math.max(1, row.ayah);
  }

  /// Whether the top edge of a window that starts at [offset] cuts through
  /// text, and not just through the space between two ayahs.
  bool cutsText(double offset) {
    final (row, top) = rowAt(offset);
    final inside = offset - top;
    return switch (row) {
      LeadRow(:final hasBasmala) =>
        hasBasmala && inside > blocks.metrics.leadTop + ReaderBlocks.basmalaTop,
      NumberRow() => inside > blocks.metrics.top,
      LineRow(:final inset) => inside > inset + 1 || inset == 0 && inside > 0,
      FootRow(:final contentHeight) => inside < contentHeight,
    };
  }

  /// The first word that is wholly below [offset].
  WordLoc firstWordFrom(double offset) {
    var (row, top) = rowAt(offset);
    while (true) {
      final next = top + row.height;
      if (row is LineRow && top + row.inset >= offset - 1) return row.line.cells.first.word.loc;
      if (row is FootRow && !row.hasDivider) {
        return blocks.layoutOf(row.ayah).lines.last.cells.first.word.loc;
      }
      (row, top) = rowAt(next + 0.5);
    }
  }

  /// The scroll offset of a window that starts with [ayah].
  double _startAt(int ayah) => topOfAyah(ayah) - (ayah > 1 ? blocks.metrics.leadTop : 0);

  /// The ayah whose dividing line would stand in the space that is left above
  /// the next ayah, right under the bar's own line, in a window that starts
  /// at [offset]; 0 if there is none. That line is not drawn.
  int undividedAt(double offset) {
    final (row, top) = rowAt(offset);
    final under = top + row.height - offset;
    return row is FootRow && under <= blocks.metrics.leadTop + 0.5 ? row.ayah : 0;
  }

  /// Where to scroll to show [ayah], or a word in it: the ayah starts at the
  /// top, unless the word would then not be clear of the bottom of
  /// [visibleHeight]; then its highlight ends 4 above that.
  double offsetToShow(int ayah, {int? word, required double visibleHeight}) {
    final top = _startAt(ayah);
    if (word == null) return top;
    final range = rangeOf(WordLoc(blocks.surah.meta.number, ayah, word));
    return math.max(top, range.bottom + 4 - visibleHeight);
  }

  /// What to hold on to when the layout changes: the word [selected] while it
  /// is on screen, otherwise the first line in the window.
  ReadingSpot spotAt(double offset, {required double height, WordLoc? selected}) {
    if (selected != null && shows(selected, offset, height, wholly: true)) {
      final (_, top) = lineOf(selected.ayah, selected.word);
      return ReadingSpot(selected.ayah, selected.word, top - offset);
    }
    final (row, top) = rowAt(offset);
    return switch (row) {
      LineRow() => ReadingSpot(
        row.ayah,
        row.line.cells.first.word.loc.word,
        top + row.inset - offset,
      ),
      FootRow(hasDivider: true) => ReadingSpot(row.ayah + 1, 0, _startAt(row.ayah + 1) - offset),
      FootRow() => () {
        final (line, lineTop) = lineOf(row.ayah, blocks.surah.ayah(row.ayah).words.length);
        return ReadingSpot(row.ayah, line.cells.first.word.loc.word, lineTop - offset);
      }(),
      LeadRow() || NumberRow() => ReadingSpot(row.ayah, 0, _startAt(row.ayah) - offset),
    };
  }

  /// The scroll offset that puts [spot] where it was.
  double offsetOfSpot(ReadingSpot spot) {
    if (spot.word > 0) return lineOf(spot.ayah, spot.word).$2 - spot.below;
    return _startAt(spot.ayah) - spot.below;
  }

  /// [offset], kept between the beginning and the end of the surah.
  /// [bottomSpace] is the empty room after the last ayah.
  double clamp(double offset, {required double height, required double bottomSpace}) {
    if (offset < 0) {
      above.reach(-offset);
      return math.max(offset, -above.length);
    }
    below.reach(offset + height);
    if (!below.isComplete) return offset;
    return math.min(offset, math.max(0, below.length + bottomSpace - height));
  }
}
