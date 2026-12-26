import '../../core/core.dart';
import 'extent_table.dart';

/// Height of a place row, before the text size: a line of Arabic over a line
/// of English.
const double placeRowHeight = 88;

/// One line of the list of places.
sealed class OccurrenceRow {
  const OccurrenceRow();
}

/// The heading of one surah.
class SurahRow extends OccurrenceRow {
  const SurahRow(this.surah, this.count);

  final int surah;

  /// How many of the places are in it.
  final int count;
}

/// One place.
class PlaceRow extends OccurrenceRow {
  const PlaceRow(this.loc);

  final WordLoc loc;
}

/// [places], which are in Quran order, under their surahs.
ExtentTable<OccurrenceRow> occurrenceTable(
  List<WordLoc> places, {
  required double surahHeight,
  required double placeHeight,
}) {
  final counts = <int, int>{};
  for (final loc in places) {
    counts.update(loc.surah, (n) => n + 1, ifAbsent: () => 1);
  }
  final rows = <OccurrenceRow>[];
  int? surah;
  for (final loc in places) {
    if (loc.surah != surah) {
      surah = loc.surah;
      rows.add(SurahRow(surah, counts[surah]!));
    }
    rows.add(PlaceRow(loc));
  }
  return ExtentTable(rows, (row) => row is SurahRow ? surahHeight : placeHeight);
}

final _outerSigns = RegExp('^\u06DE\\s*|\\s*[\u06D6-\u06DC\u06E9]+\$');

/// [word] without the signs around it that are not part of it: a pause sign or
/// a sajdah sign after it, a section sign before it. A small seen inside a
/// word (وَيَبْصُۜطُ, 2:245) stays.
String withoutOuterSigns(Word word) => word.text.replaceAll(_outerSigns, '').trim();

/// The words of an ayah to show around word number [at] (from 0): up to
/// [neighbours], evenly before and after it. At the start or the end of the
/// ayah the other side gets more. [widthOf] is the width of a word with the
/// space beside it; together they stay within [maxWidth].
({int from, int to}) wordsAround(
  int at,
  int length, {
  required double Function(int index) widthOf,
  required double maxWidth,
  int neighbours = 4,
}) {
  var (from, to) = (at, at);
  var width = widthOf(at);
  bool take(int index) {
    if (index < 0 || index >= length) return false;
    final wider = width + widthOf(index);
    if (wider > maxWidth) return false;
    width = wider;
    return true;
  }

  var (before, after) = (true, true);
  while (to - from < neighbours && (before || after)) {
    if (before && (!after || at - from <= to - at)) {
      before = take(from - 1);
      if (before) from--;
    } else {
      after = take(to + 1);
      if (after) to++;
    }
  }
  return (from: from, to: to);
}

/// "Verb · Family IV"
String lemmaFacts(Lemma lemma) {
  final kind = lemmaKindLabel(lemma);
  final family = familyInfo(lemma.form);
  return [
    '${kind[0].toUpperCase()}${kind.substring(1)}',
    if (family != null) family.title,
  ].join(' · ');
}

/// "Family I" where [lemma] is at [loc] a verb of another family than its own,
/// "No verb family" where it is a noun there, or empty.
String otherFamilyAt(Lemma lemma, WordLoc loc) {
  final form = lemma.formAt(loc);
  return form == lemma.form ? '' : familyInfo(form)?.title ?? noFamily;
}
