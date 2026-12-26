import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import 'package:flutter/foundation.dart';

import '../../core/core.dart';
import 'ayah_metrics.dart';
import 'text_widths.dart';

/// One word in its place on a line.
///
/// A cell is `max(word, 42) + 8` wide (a gloss counts too); the word, its
/// mark and its gloss are centred in it. All positions are logical pixels
/// from the top left of the line, whose left edge is the left edge of the
/// text column. The outer cells reach [AyahMetrics.hang] past the column.
@immutable
class WordCell {
  const WordCell({
    required this.word,
    required this.text,
    required this.left,
    required this.width,
    required this.pause,
    required this.deep,
    required this.glossLines,
  });

  final Word word;

  /// [word] as it is drawn, see `QuranScript.textOf`.
  final QuranText text;
  final double left;
  final double width;

  /// The word carries a pause sign high above the line (`QuranScript.isHigh`).
  final bool pause;

  /// A sign reaches far below the line (`QuranScript.isDeep`): the mark sits
  /// lower.
  final bool deep;

  /// Lines its gloss takes, 1 or 2 (1 when glosses are off).
  final int glossLines;

  double get right => left + width;
  double get centre => left + width / 2;

  /// The gloss as shown: without the spaces some end in.
  String get gloss => word.gloss.trim();
}

/// One line of an ayah: which words stand where, and how high it is.
///
/// Nothing here depends on selection, marks or revealed glosses, so those
/// never move the text.
@immutable
class AyahLine {
  const AyahLine({
    required this.surah,
    required this.ayah,
    required this.index,
    required this.cells,
    required this.ayahMark,
    required this.metrics,
    required this.width,
    required this.height,
    required this.baseline,
  });

  final int surah;
  final int ayah;

  /// 0 for the first line of the ayah.
  final int index;

  /// The words in reading order: the first is the rightmost.
  final List<WordCell> cells;

  /// The ayah mark and where it stands (as a cell, padding included), or null
  /// when the ayah does not end on this line.
  final ({QuranText text, double left, double width})? ayahMark;

  final AyahMetrics metrics;

  /// Width of the text column.
  final double width;

  /// Whole pixels.
  final double height;

  /// From the top of the line to its baseline. A hanging ayah number is
  /// aligned with this.
  final double baseline;

  /// Whether the word at [loc] is on this line.
  bool contains(WordLoc? loc) =>
      loc != null &&
      loc.surah == surah &&
      loc.ayah == ayah &&
      loc.word >= cells.first.word.loc.word &&
      loc.word <= cells.last.word.loc.word;

  /// The cell of the word at [loc], or null when it is on another line.
  WordCell? cellOf(WordLoc? loc) =>
      contains(loc) ? cells[loc!.word - cells.first.word.loc.word] : null;

  /// The highlight behind the word in [cell]: 1 wider than the cell on each
  /// side, and tall enough for its pause sign. It may reach a little above
  /// the top of the line.
  Rect highlightOf(WordCell cell) => Rect.fromLTRB(
    cell.left - 1,
    baseline - metrics.highlightAbove(pause: cell.pause),
    cell.right + 1,
    baseline + metrics.highlightBelow(deep: cell.deep, glossLines: cell.glossLines),
  );

  /// The word nearest to [x], whatever the distance. For Up and Down on the
  /// keyboard: `next.nearestTo(line.cellOf(loc)!.centre)`.
  WordCell nearestTo(double x) {
    var best = cells.first;
    for (final cell in cells) {
      if (_distance(cell, x) < _distance(best, x)) best = cell;
    }
    return best;
  }

  static double _distance(WordCell cell, double x) =>
      math.max(0, math.max(cell.left - x, x - cell.right));

  /// How far beside a word a tap still counts for it: more than any gap
  /// between words, but not the empty rest of a short line.
  static const double tapReach = 24;

  /// The word a tap at [position] means: the nearest one, at any height of
  /// the line. Null on the ayah mark and far out in the empty part of a line.
  WordCell? cellAt(Offset position) {
    final mark = ayahMark;
    if (mark != null && position.dx >= mark.left && position.dx < mark.left + mark.width) {
      return null;
    }
    final cell = nearestTo(position.dx);
    return _distance(cell, position.dx) <= tapReach ? cell : null;
  }
}

/// Splits a row of cells into lines (design spec 7.1) and returns the index
/// of the first cell of each line.
///
/// Lines are filled as far as [available] allows. Then, while the last line
/// is narrower than 40% of [available] and the line before it has more than
/// two cells, the last cell of that line moves down, as long as this leaves
/// the last line shorter than the line before it was.
List<int> breakIntoLines(List<double> widths, {required double available, required double gap}) {
  // The mockups' tolerance: a line that is full to the last half pixel fits.
  final limit = available + 0.5;
  final starts = [0];
  var line = widths.first;
  double? previous; // width of the line before the last
  for (var i = 1; i < widths.length; i++) {
    if (line + gap + widths[i] > limit) {
      starts.add(i);
      previous = line;
      line = widths[i];
    } else {
      line += gap + widths[i];
    }
  }
  if (previous == null) return starts;
  while (line < 0.4 * limit && starts.last - starts[starts.length - 2] > 2) {
    final moved = widths[starts.last - 1];
    if (line + gap + moved >= previous!) break;
    line += gap + moved;
    previous -= gap + moved;
    starts.last--;
  }
  return starts;
}

/// Lays out the whole words of one ayah in lines (design spec 4.3 and 7.1).
///
/// [width] is the text column from gutter to gutter. [script] is
/// `AppScope.of(context).script`. The function is pure and quick once the
/// widths of the words are cached (they are measured on first use, per form,
/// font and size):
/// the 128 words of 2:282 take a small fraction of a millisecond.
///
/// Most callers want [AyahLayout], which wraps this and finds words.
List<AyahLine> layoutAyah(
  List<Word> words, {
  required double width,
  required AyahMetrics metrics,
  required QuranScript script,
}) {
  const padding = 2 * AyahMetrics.cellPadding;
  final loc = words.first.loc;
  final texts = [for (final word in words) script.textOf(word)];
  final glossLines = List.filled(words.length, 1);
  final widths = List.filled(words.length, 0.0);
  for (var i = 0; i < words.length; i++) {
    var inner = math.max(measureWord(texts[i], metrics), metrics.minWordWidth);
    if (metrics.showGloss) {
      final gloss = measureGloss(words[i].gloss.trim(), metrics);
      inner = math.max(inner, gloss.width);
      glossLines[i] = gloss.lines;
    }
    widths[i] = inner + padding;
  }

  // The ayah mark is one with the last word, so no line can begin with it.
  final mark = script.ayahMark(loc.ayah);
  final markWidth = math.max(measureWord(mark, metrics), metrics.minWordWidth) + padding;
  final items = [...widths]..last += metrics.gap + markWidth;
  final available = width + 2 * AyahMetrics.hang;
  final starts = breakIntoLines(items, available: available, gap: metrics.wordGap);

  final lines = <AyahLine>[];
  for (var l = 0; l < starts.length; l++) {
    final start = starts[l];
    final isLast = l == starts.length - 1;
    final end = isLast ? words.length : starts[l + 1];

    var right = width + AyahMetrics.hang;
    if (metrics.centred) {
      var used = metrics.wordGap * (end - start - 1);
      for (var i = start; i < end; i++) {
        used += items[i];
      }
      right = (width + used) / 2;
    }

    var pause = false;
    var deep = false;
    var gloss = 1;
    final cells = <WordCell>[];
    for (var i = start; i < end; i++) {
      final cell = WordCell(
        word: words[i],
        text: texts[i],
        left: right - widths[i],
        width: widths[i],
        pause: script.isHigh(words[i]),
        deep: script.isDeep(words[i]),
        glossLines: glossLines[i],
      );
      cells.add(cell);
      right = cell.left - metrics.wordGap;
      pause |= cell.pause;
      deep |= cell.deep;
      gloss = math.max(gloss, cell.glossLines);
    }
    lines.add(
      AyahLine(
        surah: loc.surah,
        ayah: loc.ayah,
        index: l,
        cells: List.unmodifiable(cells),
        ayahMark: isLast
            ? (text: mark, left: cells.last.left - metrics.gap - markWidth, width: markWidth)
            : null,
        metrics: metrics,
        width: width,
        height: metrics.lineHeight(pause: pause, deep: deep, glossLines: gloss),
        baseline: metrics.baseline(pause: pause),
      ),
    );
  }
  return List.unmodifiable(lines);
}

/// The lines of one ayah, and where to find a word in them.
///
/// Word numbers are `WordLoc.word`: 1 is the first word of the ayah.
@immutable
class AyahLayout {
  AyahLayout(this.ayah, {required this.width, required this.metrics, required this.script})
    : lines = layoutAyah(ayah.words, width: width, metrics: metrics, script: script);

  final Ayah ayah;
  final double width;
  final AyahMetrics metrics;
  final QuranScript script;
  final List<AyahLine> lines;

  /// Height of all lines together.
  double get height => topOf(lines.length);

  /// Distance from the top of the first line to the top of line [index].
  double topOf(int index) {
    var top = 0.0;
    for (var i = 0; i < index; i++) {
      top += lines[i].height;
    }
    return top;
  }

  /// The index in [lines] of the line that holds word [word].
  int lineOf(int word) => lines.indexWhere((l) => l.cells.last.word.loc.word >= word);

  /// The highlight of word [word], from the top left of the first line. To
  /// keep a word clear of a sheet, look at its `bottom`.
  Rect rectOf(int word) {
    final index = lineOf(word);
    final line = lines[index];
    return line
        .highlightOf(line.cells[word - line.cells.first.word.loc.word])
        .translate(0, topOf(index));
  }

  /// The part of a long ayah a flashcard shows: [count] lines around word
  /// [word], one before and one after it for 3, or the first or last three at
  /// the ends. All lines when there are not more than [count].
  List<AyahLine> linesAround(int word, {int count = 3}) {
    if (lines.length <= count) return lines;
    final first = (lineOf(word) - count ~/ 2).clamp(0, lines.length - count);
    return lines.sublist(first, first + count);
  }
}

/// The layouts of many ayahs at one width, size and font, made when first asked
/// for. Make a new one when [matches] says no.
///
/// An ayah costs almost nothing once its words have been measured. Measuring
/// is the slow part: about 0.1 s for all 2,900 forms of Al-Baqarah on a
/// desktop in debug mode. So do not ask for a whole long surah in one frame at
/// a new size or font; spread it, or start the list near the ayah on screen.
class AyahLayouts {
  AyahLayouts({required this.metrics, required this.width, required this.script});

  final AyahMetrics metrics;

  /// The text column, gutter to gutter.
  final double width;

  final QuranScript script;

  final Map<Ayah, AyahLayout> _layouts = {};

  bool matches(AyahMetrics metrics, double width, QuranScript script) =>
      this.metrics == metrics && this.width == width && this.script == script;

  /// The layout of [ayah]. The same object every time, so line widgets keep
  /// their painted text.
  AyahLayout of(Ayah ayah) =>
      _layouts[ayah] ??= AyahLayout(ayah, width: width, metrics: metrics, script: script);
}
