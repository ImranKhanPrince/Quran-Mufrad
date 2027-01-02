import '../../core/core.dart';
import '../../l10n/l10n.dart';

/// One cell of "Forms in the Quran": a form of the word's verb, or a noun
/// made from it, that occurs in the Quran.
class WordForm {
  const WordForm({
    required this.kind,
    required this.label,
    required this.text,
    required this.lemma,
    this.tense,
  });

  /// Which form it is. At most one of each is in a row.
  final SarfForm kind;

  /// "imperfect", "active participle", …; to show only.
  final String label;
  final String text;

  /// The dictionary word it belongs to.
  final Lemma lemma;

  /// For a form of the verb, the corpus tag of its tense: `PERF`, `IMPF` or
  /// `IMPV`.
  final String? tense;
}

/// The attested forms of the verb behind [lemma], in the usual order. Empty
/// when it has no root or no family.
List<WordForm> attestedForms(QuranRepo repo, Lemma lemma) {
  final root = repo.rootOf(lemma);
  final cells = sarfOf(repo, lemma);
  if (root == null || cells.isEmpty) return const [];
  final family = repo.lemmasOfRoot(root).where((l) => l.form == lemma.form).toList();
  final verb = lemma.isVerb ? lemma : family.where((l) => l.isVerb).firstOrNull;

  final forms = <WordForm>[];
  for (final cell in cells) {
    // `nounKind` is the [Lemma.kind] of a form that is a noun.
    final (tense, nounKind) = switch (cell.kind) {
      SarfForm.perfect => ('PERF', null),
      SarfForm.imperfect => ('IMPF', null),
      SarfForm.command => ('IMPV', null),
      SarfForm.verbalNoun => (null, 'VN'),
      SarfForm.activeParticiple => (null, 'ACT_PCPL'),
      SarfForm.passiveParticiple => (null, 'PASS_PCPL'),
    };
    final text = cell.text;
    if (text == null) continue;
    final owner = tense != null
        ? verb
        : family.where((l) => l.kind == nounKind && l.text == text).firstOrNull;
    if (owner == null) continue;
    forms.add(
      WordForm(
        kind: cell.kind,
        label: l10n.word.form(cell.kind),
        text: text,
        lemma: owner,
        tense: tense,
      ),
    );
  }
  return forms;
}

/// The one of [forms] that [word] is, or null. Null as well where the word
/// belongs to another verb than its entry: أَرَىٰ of 3:152, IV, is no form of رَأَى.
WordForm? currentForm(QuranRepo repo, List<WordForm> forms, Word word) {
  for (final form in forms) {
    final lemma = form.lemma;
    if (lemma.id != word.lemmaId || lemma.formAt(word.loc) != lemma.form) continue;
    final tense = form.tense;
    if (tense == null || word.tags.has(tense)) return form;
  }
  return null;
}

/// The first word in the Quran that is [form].
/// Loads no surah. For an answer at once see [firstWordIfReady].
Future<Word> firstWordOf(QuranRepo repo, WordForm form) async {
  final tense = form.tense;
  final word = tense == null ? null : await repo.firstWordOfTense(form.lemma, tense);
  return word ?? await repo.firstWord(form.lemma);
}

/// [firstWordOf] without waiting. Null as long as the first places are not in
/// memory (`QuranRepo.warmUp`).
Word? firstWordIfReady(QuranRepo repo, WordForm form) =>
    (form.tense == null ? null : repo.firstWordIfReady(form.lemma, tense: form.tense)) ??
    repo.firstWordIfReady(form.lemma);
