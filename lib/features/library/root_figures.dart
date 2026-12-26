import '../../core/core.dart';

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

  String get knownLabel => known ? 'Root known' : 'Root not known yet';

  /// [knownLabel] where that does not fit on the line.
  String get shortKnownLabel => known ? 'Root known' : 'Root not known';
}

/// The words of one verb family on a root page, or those of none.
class RootGroup {
  const RootGroup({required this.family, required this.lemmas});

  /// Null for the last group, the words outside the verb families.
  final FamilyInfo? family;

  /// Most frequent first.
  final List<Lemma> lemmas;

  String get title => family?.roman ?? 'Other nouns';
  String get explanation => family?.short ?? 'no verb family';
  int get uses => lemmas.fold(0, (sum, lemma) => sum + lemma.count);
}

/// The words of [root]: families ascending, then the other nouns.
List<RootGroup> rootGroups(QuranRepo repo, RootInfo root) => [
  for (final group in lemmasByFamily(repo, root))
    RootGroup(family: familyInfo(group.form), lemmas: group.lemmas),
];
