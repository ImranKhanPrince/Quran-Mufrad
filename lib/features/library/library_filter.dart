import '../../core/core.dart';
import '../../l10n/l10n.dart';

/// The two lists of the Library.
enum LibraryView { words, roots }

/// The single choice among the Library's filters.
enum StatusFilter {
  all,
  learning,
  remembered;

  /// In the language that is on.
  String get label => switch (this) {
    all => l10n.library.allStatus,
    learning => l10n.common.learning,
    remembered => l10n.common.remembered,
  };
}

/// A root with the words the user has collected from it.
typedef CollectedRoot = ({RootInfo root, List<WordEntry> words});

/// What the Library is asked to show.
class LibraryFilter {
  const LibraryFilter({this.status = StatusFilter.all, this.missing = const {}, this.search = ''});

  final StatusFilter status;

  /// Words must lack every one of these (see [isMissing]).
  final Set<Flag> missing;

  /// As typed.
  final String search;

  LibraryFilter copyWith({StatusFilter? status, Set<Flag>? missing, String? search}) =>
      LibraryFilter(
        status: status ?? this.status,
        missing: missing ?? this.missing,
        search: search ?? this.search,
      );

  /// This filter with [flag] added to [missing], or taken out of it.
  LibraryFilter toggleMissing(Flag flag) =>
      copyWith(missing: missing.contains(flag) ? missing.difference({flag}) : {...missing, flag});
}

/// Whether [entry] is a learning word to which [flag] applies but which does
/// not have it yet.
bool isMissing(WordEntry entry, Flag flag) =>
    entry.status == WordStatus.learning &&
    switch (flag) {
      Flag.root => entry.lemma.hasRoot && !entry.root,
      Flag.family => entry.lemma.hasFamily && !entry.family,
      Flag.meaning => !entry.meaning,
    };

bool _hasStatus(WordEntry entry, StatusFilter status) => switch (status) {
  StatusFilter.all => true,
  StatusFilter.learning => entry.status == WordStatus.learning,
  StatusFilter.remembered => entry.status == WordStatus.remembered,
};

/// The [entries] that pass [filter], in the order given.
///
/// With [index] (`QuranRepo.loadSearchIndex`) a word is also found by the
/// English of every place it occurs and by its spellings in the Quran. That
/// never takes away a word found without it. While the app is in Bangla, Bangla
/// is looked for in the same way.
List<WordEntry> filterWords(
  QuranRepo repo,
  List<WordEntry> entries,
  LibraryFilter filter, {
  SearchIndex? index,
}) => [
  for (final e in _Query(repo, filter.search, index).find(entries, (e, has) => has(e.lemma)))
    if (_hasStatus(e, filter.status) && filter.missing.every((flag) => isMissing(e, flag))) e,
];

/// The [roots] whose letters, note ([noteOf]) or collected words match
/// [search], in the order given. For [index] see [filterWords].
List<CollectedRoot> filterRoots(
  QuranRepo repo,
  List<CollectedRoot> roots,
  String search, {
  required String Function(RootInfo root) noteOf,
  SearchIndex? index,
}) {
  final query = _Query(repo, search, index);
  return query.find(
    roots,
    (r, has) => query.isIn(foldForSearch(noteOf(r.root))) || r.words.any((e) => has(e.lemma)),
  );
}

/// How many words stand behind each filter, whatever is chosen or typed.
class LibraryCounts {
  LibraryCounts(this.entries) {
    for (final e in entries) {
      for (final s in StatusFilter.values) {
        if (_hasStatus(e, s)) _status[s] = _status[s]! + 1;
      }
      for (final f in Flag.values) {
        if (isMissing(e, f)) _missing[f] = _missing[f]! + 1;
      }
    }
  }

  final List<WordEntry> entries;
  final Map<StatusFilter, int> _status = {for (final s in StatusFilter.values) s: 0};
  final Map<Flag, int> _missing = {for (final f in Flag.values) f: 0};

  int of(StatusFilter status) => _status[status]!;
  int missing(Flag flag) => _missing[flag]!;
}

/// What was typed, and how a word can match it.
class _Query {
  _Query(this._repo, String typed, this._index) {
    final text = foldForSearch(SearchRules.withLastHamza(typed.trim()));
    _isArabic = SearchRules.isArabic(text);
    _bangla = !_isArabic && _repo.language.value == AppLanguage.bn && BanglaText.isBangla(text)
        ? text
        : null;
    _words = _isArabic ? text.split(' ') : englishWords(text);
    // Root letters may be typed with or without spaces between them.
    _text = _isArabic ? _words.join() : text;
  }

  static final Expando<String> _folded = Expando();

  final QuranRepo _repo;
  final SearchIndex? _index;
  late final bool _isArabic;

  /// What was typed if it is Bangla, and the app is as well.
  late final String? _bangla;
  late final String _text;
  late final List<String> _words;

  bool isIn(String folded) => _bangla == null
      ? folded.contains(_text)
      : BanglaText.near(BanglaText.normal(folded)).contains(
          BanglaText.near(BanglaText.normal(_text)),
        );

  /// The [items] that pass [test], which gets the way to match a word. Only
  /// if nothing matches as it was typed, the looser ways are tried, one after
  /// another, as in the Dictionary.
  List<T> find<T>(List<T> items, bool Function(T item, bool Function(Lemma lemma) has) test) {
    for (final way in _ways()) {
      final found = [
        for (final item in items)
          if (test(item, way)) item,
      ];
      if (found.isNotEmpty) return found;
    }
    return const [];
  }

  Iterable<bool Function(Lemma lemma)> _ways() sync* {
    final index = _index;
    if (_text.isEmpty) {
      yield (_) => true;
    } else if (_bangla case final typed?) {
      final bangla = index?.bangla ?? BanglaIndex.basic(_repo.lemmas);
      for (final found in bangla.readings(_repo.lemmas, typed)) {
        yield (lemma) => found.containsKey(lemma.id);
      }
      final each = bangla.findEach(_repo.lemmas, typed);
      yield (lemma) => each.any((found) => found.containsKey(lemma.id));
    } else if (index == null) {
      yield _inMemory;
    } else if (!_isArabic) {
      final words = SearchRules.tellingWords(_words, index);
      final typed = [for (final word in words) index.read(word)];
      bool means(Lemma lemma, {required bool starts}) =>
          typed.isNotEmpty &&
          typed.every((word) => index.meaningOf(lemma, word, starts: starts) != null);
      final starts = SearchRules.mayBeStart(words);
      yield (lemma) => _inMemory(lemma) || means(lemma, starts: starts);
      if (!starts) yield (lemma) => means(lemma, starts: true);
    } else {
      bool spelled(Lemma lemma, String part) => index.looseForms[lemma.id].contains(part);
      // One or two letters are the start of too many forms.
      final typed = _text.length < SearchRules.fewLetters ? ' $_text ' : ' $_text';
      yield (lemma) => _inMemory(lemma) || spelled(lemma, typed);
      // Several words of an ayah: each for itself.
      if (_words.length > 1 && _words.any((w) => w.length > 1)) {
        yield (lemma) => _words.any((w) => spelled(lemma, ' $w '));
      }
      // A prefix the word does not have in the Quran.
      for (final rest in SearchRules.withoutPrefixes(_text)) {
        yield (lemma) => spelled(lemma, ' $rest ');
      }
      // Inside a word, or for one or two letters at its start: a word that is
      // still being typed.
      final part = _text.length < SearchRules.fewLetters ? ' $_text' : _text;
      yield (lemma) => spelled(lemma, part);
    }
  }

  /// By what the row shows: gloss, dictionary word and root. The gloss is the
  /// English one in every language.
  bool _inMemory(Lemma lemma) => isIn(
    _folded[lemma] ??= [
      foldForSearch(lemma.glossEn),
      foldForSearch(lemma.text),
      foldForSearch(_repo.rootOf(lemma)?.letters ?? ''),
    ].join('\n'),
  );
}

/// "14 words from 11 roots".
String librarySummary(int words, int roots) => l10n.library.summary(words, roots);

/// "Family IV · verb", with " · remembered" when that applies. With [repo] two
/// entries that look alike say so: "noun · listed twice" (design spec 7.8).
/// That takes the place of "remembered", which the line under the word says too.
String describeEntry(WordEntry entry, {QuranRepo? repo}) {
  final twin = repo == null ? '' : _twinNote(repo, entry.lemma);
  return [
    ?familyInfo(entry.lemma.form)?.title,
    lemmaKindLabel(entry.lemma),
    if (twin.isNotEmpty)
      twin
    else if (entry.status == WordStatus.remembered)
      l10n.library.rememberedInLine,
  ].join(' · ');
}

/// [lemmaTwinNote] without its remarks on single places, which do not tell two
/// rows apart and would not fit.
String _twinNote(QuranRepo repo, Lemma lemma) {
  if (lemmaOtherFamilies(lemma).isEmpty) return lemmaTwinNote(repo, lemma);
  final root = repo.rootOf(lemma);
  final isTwice = root != null &&
      repo.lemmasOfRoot(root).any(
        (l) => l.id != lemma.id && l.text == lemma.text && l.form == lemma.form,
      );
  return isTwice ? l10n.library.listedTwice : '';
}
