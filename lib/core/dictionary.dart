/// The root dictionary: every root of the Quran in dictionary order, with
/// search by root letters, by any word as it stands in the Quran and by English
/// meaning.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'grammar.dart';
import 'models.dart';
import 'quran_repo.dart';
import 'search_index.dart';

/// The Arabic alphabet in dictionary order. Hamza in any form counts as the
/// first letter and is shown as "أ".
const List<String> arabicAlphabet = [
  'أ', 'ب', 'ت', 'ث', 'ج', 'ح', 'خ', 'د', 'ذ', 'ر', 'ز', 'س', 'ش', 'ص',
  'ض', 'ط', 'ظ', 'ع', 'غ', 'ف', 'ق', 'ك', 'ل', 'م', 'ن', 'ه', 'و', 'ي',
];

/// Position of a letter in [arabicAlphabet], or its length for others.
int _letterIndex(int unit) => _letterIndexes[unit] ?? arabicAlphabet.length;

final Map<int, int> _letterIndexes = {
  for (final (i, letter) in arabicAlphabet.indexed) letter.codeUnitAt(0): i,
  for (final hamza in 'ءؤئإآاٱ'.codeUnits) hamza: 0,
  'ى'.codeUnitAt(0): arabicAlphabet.length - 1,
};

/// The letter a root is filed under, e.g. "أ" for أمن.
String rootSection(RootInfo root) => arabicAlphabet[_letterIndex(root.letters.codeUnitAt(0))];

/// A number that sorts roots in dictionary order: by first letter, then
/// second, then third; a shorter root before a longer one.
int _sortKey(RootInfo root) {
  final units = root.letters.codeUnits;
  var key = 0;
  for (var i = 0; i < 5; i++) {
    key = key * 32 + (i < units.length ? _letterIndex(units[i]) + 1 : 0);
  }
  return key;
}

/// Why a search found a root or a word.
enum RootMatchKind {
  /// The user's own root note contains the query.
  note,

  /// The root letters are, or start with, the query.
  root,

  /// A word of the Quran is, or starts with, the query, in any of its forms.
  word,

  /// The English glosses of a word have the query.
  meaning,
}

/// One search result: a root, or a word that has no root.
class RootMatch {
  const RootMatch(this.root, this.kind, [this.via, this.english = '']);

  /// Null for a word without a root, such as جَهَنَّم. Then [via] is that word.
  final RootInfo? root;
  final RootMatchKind kind;

  /// The dictionary word that matched, for [RootMatchKind.word] and
  /// [RootMatchKind.meaning]. Show its text or its gloss in the result row so
  /// the user sees why the root is listed.
  final Lemma? via;

  /// For [RootMatchKind.meaning], the English word that matched, in lower
  /// case: "believers" for the query "believ". A name has its capital:
  /// "Moses". It comes from any place where [via] occurs, or is the English
  /// name of what the word names, so it need not be in its gloss: "say" finds
  /// قالَ, whose gloss is "he said", and "moses" مُوسَى, "Musa".
  final String english;
}

/// One letter of the dictionary with its roots in order.
typedef RootSection = ({String letter, List<RootInfo> roots});

/// How well something matched, best first. Within a rank roots come before
/// words without a root, and the more frequent before the less. Only for "from"
/// and the like, which are mostly words without a root, frequency alone counts.
enum _Rank {
  root,
  rootLoose,
  note,

  /// A dictionary word or any form of it that stands in the Quran.
  word,

  /// A particle with something before or after it: لا in أَلَا. After [word], so
  /// that ألا finds أَلا first.
  attached,

  /// The same two but for a hamza that was not typed, or not in its place. The
  /// others go first, so that ما finds ما before ماء.
  wordLoose,
  attachedLoose,
  rootStart,
  wordStart,

  /// [wordLoose] when a hamza was typed, and so was probably meant.
  wordLooseLast,

  /// The query without و, ف, ب, ل, ك, س and ال before it is a form of a word.
  wordInside,

  /// Three or more letters somewhere in a word.
  wordPart,

  /// A whole word of the English glosses that is a usual one for the word.
  meaning,

  /// One that stands in few of its glosses: often about its neighbours.
  meaningRare,
  meaningStart,
}

class _Hit {
  _Hit(this.rank, this.weight, this.lemma, this.english) : best = weight;

  _Rank rank;

  /// How often what matched occurs.
  int weight;

  Lemma? lemma;
  String english;

  /// The weight of [lemma] alone.
  int best;
}

/// The results of one search while it runs: for every root, and every word
/// without one, the best match.
class _Hits {
  final Map<int, _Hit> roots = {};
  final Map<int, _Hit> words = {};

  bool get isEmpty => roots.isEmpty && words.isEmpty;

  void addRoot(RootInfo root, _Rank rank) {
    final hit = roots[root.id];
    if (hit == null || rank.index < hit.rank.index) {
      roots[root.id] = _Hit(rank, root.count, null, '');
    }
  }

  /// [lemma] matched. A root found through several words counts them all.
  void addLemma(Lemma lemma, _Rank rank, int weight, [String english = '']) {
    final hits = lemma.hasRoot ? roots : words;
    final id = lemma.hasRoot ? lemma.rootId : lemma.id;
    final hit = hits[id];
    if (hit == null || rank.index < hit.rank.index) {
      hits[id] = _Hit(rank, weight, lemma, english);
    } else if (rank == hit.rank) {
      hit.weight += weight;
      if (weight > hit.best) {
        hit
          ..best = weight
          ..lemma = lemma
          ..english = english;
      }
    }
  }
}

/// Every root of the Quran, ordered and searchable. Build one per
/// [QuranRepo] with [RootDictionary.of]; it is cached and cheap.
class RootDictionary {
  RootDictionary._(this.repo) {
    final keys = [for (final r in repo.roots) _sortKey(r)];
    int order(RootInfo a, RootInfo b) {
      final d = keys[a.id] - keys[b.id];
      return d != 0 ? d : a.id - b.id;
    }

    alphabetical = [...repo.roots]..sort(order);
    byFrequency = [...repo.roots]..sort((a, b) {
        final d = b.count - a.count;
        return d != 0 ? d : order(a, b);
      });
    final map = <String, List<RootInfo>>{};
    for (final r in alphabetical) {
      map.putIfAbsent(rootSection(r), () => []).add(r);
    }
    sections = [
      for (final l in arabicAlphabet)
        if (map.containsKey(l)) (letter: l, roots: List.unmodifiable(map[l]!)),
    ];
  }

  static final Expando<RootDictionary> _cache = Expando();

  /// The dictionary of [repo] (built once, then reused).
  static RootDictionary of(QuranRepo repo) => _cache[repo] ??= RootDictionary._(repo);

  final QuranRepo repo;

  /// All roots in dictionary order (أ … ي).
  late final List<RootInfo> alphabetical;

  /// All roots, most used in the Quran first.
  late final List<RootInfo> byFrequency;

  /// [alphabetical] split by first letter, in order. Letters with no root
  /// are left out.
  late final List<RootSection> sections;

  /// Root letters as [foldArabic] gives them, and without their hamzas.
  late final List<String> _foldedRoots = [for (final r in repo.roots) foldArabic(r.letters)];
  late final List<String> _looseRoots = [for (final r in _foldedRoots) withoutHamza(r)];

  /// Made from the dictionary words alone, for a search before the full index
  /// is there.
  late final SearchIndex _basic = SearchIndex.basic(repo.lemmas);
  SearchIndex? _full;

  final ValueNotifier<bool> _searchReady = ValueNotifier(false);

  /// Whether [search] knows every form and every meaning. Search again when it
  /// becomes true while something is typed.
  ValueListenable<bool> get searchReady => _searchReady;

  /// Loads what [search] needs to find words as they stand in the Quran. Call
  /// it when the dictionary is first shown; a second call does nothing.
  Future<void> loadSearch() async {
    if (_full != null) return;
    _full = await repo.loadSearchIndex();
    _searchReady.value = true;
  }

  /// A short English summary of [root]: the glosses of its most used
  /// dictionary words, e.g. "believed, a believer, faith".
  String summaryOf(RootInfo root, {int max = 3}) {
    final seen = <String>{};
    final out = <String>[];
    for (final l in repo.lemmasOfRoot(root)) {
      final g = l.gloss.trim();
      if (g.isEmpty || !seen.add(g.toLowerCase())) continue;
      out.add(g);
      if (out.length == max) break;
    }
    return out.join(', ');
  }

  /// Roots, and words without a root, that match [query], best first. An empty
  /// query gives no results (show [sections] instead).
  ///
  /// Arabic may be a root, joined or spaced, a word in any form the Quran has,
  /// copied from an ayah or typed in today's spelling, or the start of either.
  /// Vowel marks do not matter, nor does a hamza that is left out. The order
  /// is: the root itself, that very word, roots that start with the query,
  /// words that start with it. Only if there are none, words that have it
  /// inside.
  ///
  /// English is looked for in the glosses of every place a word occurs, but for
  /// words that stand for few of its places and so are mostly about its
  /// neighbours (tool/search_index.py has the rule); "to", "he" and the like are
  /// ignored, and the other words must all be there. Whole words go before
  /// words that start with the query. People and books are found by their
  /// English names as well: "moses", "torah".
  ///
  /// One or two letters match only whole words and the start of roots and of
  /// dictionary words, unless there are none.
  ///
  /// Pass [noteOf] to also search the user's own root notes; those matches come
  /// after an exact root and before all others.
  ///
  /// Until [loadSearch] is done, words are found by their dictionary form and
  /// its gloss only.
  List<RootMatch> search(String query, {String Function(RootInfo root)? noteOf}) {
    final q = foldForSearch(query);
    if (q.isEmpty) return const [];
    final arabic = SearchRules.isArabic(q);
    final typed = arabic ? foldArabic(SearchRules.withLastHamza(query)) : q;
    final hits = arabic ? _searchArabic(typed) : _searchEnglish(q);
    if (noteOf != null) {
      for (final r in repo.roots) {
        final note = noteOf(r);
        if (note.isEmpty) continue;
        final folded = ' ${foldForSearch(note)}';
        if (folded.contains(q.length < 3 ? ' $q' : q)) hits.addRoot(r, _Rank.note);
      }
    }
    return _sorted(hits, rootsFirst: arabic || !_isFunctionWord(q));
  }

  List<RootMatch> _sorted(_Hits hits, {required bool rootsFirst}) {
    final found = [
      for (final MapEntry(:key, :value) in hits.roots.entries) (root: repo.roots[key], hit: value),
      for (final hit in hits.words.values) (root: null, hit: hit),
    ];
    // Ends in an order that never depends on how the hits were found.
    int id(({_Hit hit, RootInfo? root}) f) => f.root?.id ?? f.hit.lemma!.id;
    found.sort((a, b) {
      var d = a.hit.rank.index - b.hit.rank.index;
      if (d == 0 && rootsFirst) d = (a.root == null ? 1 : 0) - (b.root == null ? 1 : 0);
      if (d == 0) d = b.hit.weight - a.hit.weight;
      return d != 0 ? d : id(a) - id(b);
    });
    return [
      for (final (:root, :hit) in found)
        RootMatch(
          root,
          switch (hit.rank) {
            _Rank.root || _Rank.rootLoose || _Rank.rootStart => RootMatchKind.root,
            _Rank.note => RootMatchKind.note,
            _Rank.meaning || _Rank.meaningRare || _Rank.meaningStart => RootMatchKind.meaning,
            _ => hit.lemma == null ? RootMatchKind.root : RootMatchKind.word,
          },
          hit.lemma,
          hit.english,
        ),
    ];
  }

  // ------------------------------------------------------------------ Arabic

  /// [query] is folded by [foldArabic] and may hold spaces.
  _Hits _searchArabic(String query) {
    final words = query.split(' ');
    final typed = words.join();
    final hits = _exactArabic(typed);
    final hamza = typed.contains('ء');
    _startOfArabic(typed, hits, loose: !hamza);
    if (!hamza || typed.length >= SearchRules.fewLetters || hits.isEmpty) _exactArabicLoose(typed, hits);
    if (hits.isEmpty) _startOfArabic(typed, hits, loose: true);
    if (!hits.isEmpty) return hits;

    // Several words of an ayah: each for itself.
    if (words.length > 1 && words.any((w) => w.length > 1)) {
      for (final word in words) {
        final own = _exactArabic(word);
        if (own.isEmpty) _exactArabicLoose(word, own);
        own.roots.forEach((id, hit) => hits.roots.putIfAbsent(id, () => hit));
        own.words.forEach((id, hit) => hits.words.putIfAbsent(id, () => hit));
      }
      if (!hits.isEmpty) return hits;
    }
    // A prefix the word does not have in the Quran.
    for (final rest in SearchRules.withoutPrefixes(typed)) {
      final own = _exactArabic(rest);
      if (own.isEmpty) _exactArabicLoose(rest, own);
      own.roots.forEach((id, hit) => hits.roots[id] = hit..rank = _Rank.wordInside);
      own.words.forEach((id, hit) => hits.words[id] = hit..rank = _Rank.wordInside);
      if (!hits.isEmpty) return hits;
    }
    if (typed.length >= SearchRules.fewLetters) {
      _eachForm(withoutHamza(typed), loose: true, (l, _) => hits.addLemma(l, _Rank.wordPart, l.count));
    }
    return hits;
  }

  _Hits _exactArabic(String typed) {
    final hits = _Hits();
    for (final r in repo.roots) {
      if (_foldedRoots[r.id] == typed) hits.addRoot(r, _Rank.root);
    }
    _exactWords(typed, hits, loose: false, word: _Rank.word, attached: _Rank.attached);
    return hits;
  }

  void _exactArabicLoose(String typed, _Hits hits) {
    final text = withoutHamza(typed);
    for (final r in repo.roots) {
      if (_looseRoots[r.id] == text) hits.addRoot(r, _Rank.rootLoose);
    }
    final hamza = typed.contains('ء');
    _exactWords(
      text,
      hits,
      loose: true,
      word: hamza ? _Rank.wordLooseLast : _Rank.wordLoose,
      attached: hamza ? _Rank.wordLooseLast : _Rank.attachedLoose,
    );
  }

  void _exactWords(
    String text,
    _Hits hits, {
    required bool loose,
    required _Rank word,
    required _Rank attached,
  }) {
    _eachForm(' $text ', loose: loose, (l, at) {
      hits.addLemma(l, l.hasRoot || at == 0 ? word : attached, l.count);
    });
  }

  void _startOfArabic(String typed, _Hits hits, {required bool loose}) {
    final text = loose ? withoutHamza(typed) : typed;
    final roots = loose ? _looseRoots : _foldedRoots;
    for (final r in repo.roots) {
      if (roots[r.id].startsWith(text)) hits.addRoot(r, _Rank.rootStart);
    }
    // One or two letters: only dictionary words, if there are any.
    final short = typed.length < SearchRules.fewLetters;
    void add(Lemma l, int at) {
      if (!short || typed.length == 2 && at == 0) hits.addLemma(l, _Rank.wordStart, l.count);
    }

    _eachForm(' $text', loose: loose, add);
    if (short && hits.isEmpty) {
      _eachForm(' $text', loose: loose, (l, _) => hits.addLemma(l, _Rank.wordStart, l.count));
    }
  }

  /// Calls [found] for every word that has [part] in its list of spellings,
  /// with its position, which is 0 for the dictionary word itself.
  void _eachForm(String part, void Function(Lemma, int at) found, {required bool loose}) {
    final index = _full ?? _basic;
    final forms = loose ? index.looseForms : index.forms;
    for (final l in repo.lemmas) {
      final at = forms[l.id].indexOf(part);
      if (at >= 0) found(l, at);
    }
  }

  // ----------------------------------------------------------------- English

  /// Whether [query] has only words like "from" and "he".
  bool _isFunctionWord(String query) =>
      englishWords(query).every((_full ?? _basic).functionWords.contains);

  _Hits _searchEnglish(String query) {
    final index = _full ?? _basic;
    final words = SearchRules.tellingWords(englishWords(query), index);
    final hits = _Hits();
    if (words.isEmpty) return hits;
    _eachMeaning(words, hits, prefixes: false);
    if (SearchRules.mayBeStart(words) || hits.isEmpty) _eachMeaning(words, hits, prefixes: true);
    return hits;
  }

  /// Finds the words whose glosses have all of [words], whole, or with
  /// [prefixes] as the start of a word.
  void _eachMeaning(List<String> words, _Hits hits, {required bool prefixes}) {
    final SearchIndex(:meanings, :names) = _full ?? _basic;
    next:
    for (final l in repo.lemmas) {
      final text = meanings[l.id];
      var weight = l.count;
      var english = '';
      for (final word in words) {
        final at = SearchRules.meaningAt(text, word, starts: prefixes);
        if (at < 0) continue next;
        // "believe=242 "
        final end = text.indexOf(' ', at + 1);
        final equals = text.indexOf('=', at + 1);
        final counted = equals >= 0 && equals < end;
        if (english.isEmpty) english = text.substring(at + 1, counted ? equals : end);
        weight = math.min(weight, counted ? int.parse(text.substring(equals + 1, end)) : 1);
      }
      final rank = prefixes
          ? _Rank.meaningStart
          : weight * 10 >= l.count
              ? _Rank.meaning
              : _Rank.meaningRare;
      if (names.contains(english)) {
        english = '${english[0].toUpperCase()}${english.substring(1)}';
      }
      hits.addLemma(l, rank, weight, english);
    }
  }
}
