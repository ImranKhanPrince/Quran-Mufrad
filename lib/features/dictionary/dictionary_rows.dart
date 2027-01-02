import '../../core/core.dart';
import '../../l10n/l10n.dart';
import 'extent_table.dart';

/// How the dictionary is ordered while nothing is typed.
enum DictionaryOrder {
  alphabetical,
  mostUsed;

  String get label => switch (this) {
    alphabetical => l10n.dictionary.orderAlphabetical,
    mostUsed => l10n.dictionary.orderMostUsed,
  };
}

/// One line of the dictionary list.
sealed class DictionaryRow {
  const DictionaryRow();
}

/// The heading of one letter.
class LetterRow extends DictionaryRow {
  const LetterRow(this.letter, this.count);

  final String letter;

  /// How many roots are filed under it.
  final int count;
}

/// One root.
class RootRow extends DictionaryRow {
  const RootRow(this.root, {this.via, this.matched = (gloss: '', also: '')});

  final RootInfo root;

  /// The dictionary word through which a search found it, and what its row
  /// says of that word.
  final Lemma? via;
  final MatchedMeaning matched;
}

/// A word that has no root, such as جَهَنَّم. Only a search lists them.
class WordRow extends DictionaryRow {
  const WordRow(this.lemma, this.matched);

  final Lemma lemma;
  final MatchedMeaning matched;
}

/// The rows of the dictionary in one arrangement, with their positions.
class DictionaryRows {
  DictionaryRows._(
    List<DictionaryRow> rows, {
    required double rowHeight,
    double letterHeight = 0,
    this.letters = const [],
    this.letterRows = const [],
  }) : table = ExtentTable(rows, (row) => row is LetterRow ? letterHeight : rowHeight);

  /// Every root under its letter.
  factory DictionaryRows.alphabetical(
    RootDictionary dictionary, {
    required double rowHeight,
    required double letterHeight,
  }) {
    final rows = <DictionaryRow>[];
    final letterRows = <int>[];
    for (final section in dictionary.sections) {
      letterRows.add(rows.length);
      rows.add(LetterRow(section.letter, section.roots.length));
      rows.addAll(section.roots.map(RootRow.new));
    }
    return DictionaryRows._(
      rows,
      rowHeight: rowHeight,
      letterHeight: letterHeight,
      letters: [for (final section in dictionary.sections) section.letter],
      letterRows: letterRows,
    );
  }

  /// Every root, most used first, without letters.
  factory DictionaryRows.mostUsed(RootDictionary dictionary, {required double rowHeight}) =>
      DictionaryRows._([
        for (final root in dictionary.byFrequency) RootRow(root),
      ], rowHeight: rowHeight);

  /// The results of a search, in the order they were found.
  factory DictionaryRows.results(
    List<RootMatch> matches, {
    required String query,
    required double rowHeight,
  }) => DictionaryRows._([
    for (final match in matches)
      if (match.root case final root?)
        RootRow(root, via: match.via, matched: matchedMeaning(match, query))
      else
        WordRow(match.via!, matchedMeaning(match, query)),
  ], rowHeight: rowHeight);

  final ExtentTable<DictionaryRow> table;

  /// The letters that have a section, in order. Empty outside "A to Z".
  final List<String> letters;

  /// Index in [table] of the heading of each of [letters].
  final List<int> letterRows;

  /// Index in [letters] of the section at the top of the list when it is
  /// scrolled to [offset].
  int letterAt(double offset) {
    final row = table.indexAt(offset);
    return letterRows.lastIndexWhere((start) => start <= row).clamp(0, letterRows.length);
  }

  /// Scroll offset that brings the section of [letters] number [letter] to
  /// the top.
  double offsetOfLetter(int letter) => table.offsetOf(letterRows[letter]);

  /// The root or word row the keyboard goes to from [current], or null when there is
  /// none in that direction. Headings are passed over. Without a current row
  /// it is the first one not above [offset].
  int? nextRow(int? current, {required bool down, double offset = 0}) {
    final rows = table.rows;
    if (rows.isEmpty) return null;
    var index = current == null ? table.indexAt(offset) : current + (down ? 1 : -1);
    if (current == null && table.offsetOf(index) < offset && index < rows.length - 1) index++;
    final step = down || current == null ? 1 : -1;
    while (index >= 0 && index < rows.length) {
      if (rows[index] is! LetterRow) return index;
      index += step;
    }
    return null;
  }
}

/// What the list shows about the user's own work on one root.
typedef RootStatus = ({String note, int collected, bool known});

RootStatus rootStatusOf(UserStore store, RootInfo root) {
  var collected = 0;
  var known = false;
  for (final id in root.lemmaIds) {
    final mark = store.markOf(store.repo.lemmas[id]);
    if (mark.collected) collected++;
    known |= mark.familiarRoot;
  }
  return (note: store.rootNote(root), collected: collected, known: known);
}

/// The state of a root as a mark for its root slot: a bar when it is known, a
/// dash when words of it were collected but none has the root flag, and
/// nothing otherwise.
WordMark rootMarkOf(RootStatus status) => status.known || status.collected > 0
    ? WordMark(status: WordStatus.learning, root: status.known, rootApplicable: true)
    : WordMark.empty;

/// What a result says about the word that matched, so that the user sees why
/// it is listed: its gloss, and [also] the English or Bangla word that was found if the
/// gloss does not have it. That one may translate the word in a few places
/// only, so it must not read like its meaning: "mother, also “book”".
typedef MatchedMeaning = ({String gloss, String also});

/// The [MatchedMeaning] of [match] for what was typed. Empty when no word
/// matched.
MatchedMeaning matchedMeaning(RootMatch match, String query) {
  final gloss = match.via?.gloss.trim() ?? '';
  final english = match.english;
  if (english.isEmpty) return (gloss: gloss, also: '');
  // In the language of what was typed, which need not be that of the gloss shown.
  if (BanglaText.isBangla(english)) {
    return (gloss: gloss, also: BanglaText.says(gloss, english, query) ? '' : english);
  }
  final found = english.toLowerCase();
  final typed = englishWords(query).firstWhere(found.startsWith, orElse: () => found);
  final said = englishWords(match.via?.glossEn ?? '').any((word) => word.startsWith(typed));
  return (gloss: gloss, also: said ? '' : english);
}

/// The glosses of the most used words of [root] that a row shows after the
/// one of [via], the word a search found it through.
String otherGlosses(RootDictionary dictionary, RootInfo root, Lemma via, {int max = 2}) {
  final seen = {via.gloss.trim().toLowerCase()};
  final glosses = <String>[];
  for (final lemma in dictionary.repo.lemmasOfRoot(root)) {
    if (glosses.length == max) break;
    final gloss = lemma.gloss.trim();
    if (gloss.isNotEmpty && seen.add(gloss.toLowerCase())) glosses.add(gloss);
  }
  return glosses.join(', ');
}

/// "12 roots", "1 root"
String rootCount(int count) => l10n.dictionary.roots(count);

/// "12 roots · 1 word": what a search found.
String resultCount(List<RootMatch> matches) {
  final roots = matches.where((match) => match.root != null).length;
  return l10n.dictionary.found(roots: roots, words: matches.length - roots);
}

/// "77× · proper noun"
String wordFigures(Lemma lemma) => l10n.dictionary.wordFigures(lemma.count, lemmaKindLabel(lemma));

/// [wordFigures] for screen readers.
String wordFiguresSpoken(Lemma lemma) =>
    l10n.dictionary.wordFiguresSpoken(lemma.count, lemmaKindLabel(lemma));

/// "879× · 15 words · 4 collected"
String rootFigures(RootInfo root, int collected) => l10n.dictionary.rootFigures(
  uses: root.count,
  words: root.lemmaIds.length,
  collected: collected,
);

/// [rootFigures] for screen readers.
String rootFiguresSpoken(RootInfo root, int collected) => l10n.dictionary.rootFiguresSpoken(
  uses: root.count,
  words: root.lemmaIds.length,
  collected: collected,
);
