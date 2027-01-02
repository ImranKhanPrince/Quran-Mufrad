import '../../core/core.dart';
import '../../l10n/l10n.dart';

/// The numbers under the heading of a root page.
class RootFigures {
  const RootFigures({
    required this.uses,
    required this.words,
    required this.collected,
    required this.known,
  });

  factory RootFigures.of(QuranRepo repo, UserStore store, RootInfo root) {
    final marks = [for (final lemma in repo.lemmasOfRoot(root)) store.markOf(lemma)];
    return RootFigures(
      uses: root.count,
      words: marks.length,
      collected: marks.where((m) => m.collected).length,
      known: marks.any((m) => m.familiarRoot),
    );
  }

  /// Occurrences in the Quran.
  final int uses;

  /// Dictionary words.
  final int words;
  final int collected;

  /// Whether the user knows the root on any of its words.
  final bool known;

  String get knownLabel => known ? l10n.reader.rootKnown : l10n.reader.rootNotKnown;

  /// [knownLabel] where that does not fit on the line.
  String get shortKnownLabel => known ? l10n.reader.rootKnown : l10n.reader.rootNotKnownShort;
}

/// The words of one verb family on a root page, or those of none.
class RootGroup {
  const RootGroup({required this.form, required this.lemmas});

  /// The number of the verb family, 0 for the last group.
  final int form;

  /// Null for the last group, the words outside the verb families.
  FamilyInfo? get family => familyInfo(form);

  /// Most frequent first.
  final List<Lemma> lemmas;

  String get title => family?.roman ?? l10n.reader.otherNouns;
  String get explanation => family?.short ?? l10n.reader.noVerbFamily;
  int get uses => lemmas.fold(0, (sum, lemma) => sum + lemma.count);
}

/// The words of [root]: families ascending, then the other nouns.
List<RootGroup> rootGroups(QuranRepo repo, RootInfo root) => [
  for (final group in lemmasByFamily(repo, root)) RootGroup(form: group.form, lemmas: group.lemmas),
];
