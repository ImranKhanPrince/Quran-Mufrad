/// The root dictionary: every root of the Quran in dictionary order, with
/// search by root letters, by any word as it stands in the Quran and by English
/// or Bangla meaning.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'app_language.dart';
import 'bangla_search.dart';
import 'grammar.dart';
import 'models.dart';
import 'quran_repo.dart';
import 'search_index.dart';

final _spaces = RegExp(r'\s+');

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

  /// The English glosses of a word have the query, or its Bangla ones.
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
  /// قالَ, whose gloss is "he said", and "moses" مُوسَى, "Musa". For a Bangla query it
  /// is the Bangla word that matched.
  final String english;
}

/// One letter of the dictionary with its roots in order.
typedef RootSection = ({String letter, List<RootInfo> roots});

/// How well something matched, best first. Within a rank the more frequent
/// goes first; among mere beginnings, roots before words without a root.
enum _Rank {
  root,
  note,

  /// A dictionary word or any form of it that stands in the Quran, the more
  /// likely first ([SearchRules.likelihood]). Among them, but less likely by
  /// [looseShare], the same but for a hamza that was not typed: ما finds ما
  /// before ماء. A root that is spelled like the query only after folding
  /// stands here too, by its places: كلا finds كَلّا before كلأ.
  word,
  rootStart,
  wordStart,

  /// A [word] without the hamza that was typed, and so was probably meant.
  wordLoose,

  /// The query without و, ف, ب, ل, ك, س and ال before it is a form of a word.
  wordInside,

  /// Three or more letters somewhere in a word.
  wordPart,

  /// A whole word of the glosses that is a usual one for the word.
  meaning,

  /// One that stands in few of its glosses, often about its neighbours, or a
  /// Bangla one that only sounds like what was typed.
  meaningRare,
  meaningStart,

  /// A meaning that has another form of the word typed, when others have the
  /// form itself: "good" for "goods" ([SearchIndex.read]).
  meaningOther;

  /// How much less likely a root is without the hamzas it should have.
  static const double looseShare = 0.05;

  /// The same for a [word]: one that is written with just the letters typed goes
  /// before one that is so only without its hamza, unless that is some hundred
  /// times as likely. بدعا is بِدْعًا before it is بِدُعاء.
  static const double looseWordShare = 0.002;

  /// How much more likely than one of the places of a root another word must be
  /// to go before the root whose letters were typed.
  static const double rootShare = 15;

  /// How much more a [meaning] counts if the word is glossed with nothing else:
  /// "go" is ذَهَبَ, "he went", before أَضَلَّ, "led astray".
  static const int plainShare = 4;

  bool get isStart => this == rootStart || this == wordStart || this == meaningStart;
}

class _Hit {
  _Hit(this.rank, this.weight, this.lemma, this.english) : best = weight;

  _Rank rank;

  /// How often what matched occurs, or for [_Rank.word] how likely it is.
  double weight;

  Lemma? lemma;
  String english;

  /// The weight of [lemma] alone.
  double best;
}

/// The results of one search while it runs: for every root, and every word
/// without one, the best match.
class _Hits {
  final Map<int, _Hit> roots = {};
  final Map<int, _Hit> words = {};

  bool get isEmpty => roots.isEmpty && words.isEmpty;

  /// Whether something is found by what was typed and not only by another
  /// form of it ([_Rank.meaningOther]).
  bool get hasOwnMeaning =>
      [...roots.values, ...words.values].any((hit) => hit.rank != _Rank.meaningOther);

  void addRoot(RootInfo root, _Rank rank, {double share = 1}) {
    final hit = roots[root.id];
    if (hit == null || rank.index < hit.rank.index) {
      roots[root.id] = _Hit(rank, root.count * share, null, '');
    }
  }

  /// The query is the letters of [root]. It is the first, unless they are far
  /// more often another word: لهم is "for them" before it is the root of أَلْهَمَ.
  void addRootLetters(RootInfo root) {
    final own = root.count * _Rank.rootShare;
    final isRare = [
      for (final MapEntry(:key, :value) in roots.entries)
        if (key != root.id) value,
      ...words.values,
    ].any((hit) => hit.weight >= own);
    addRoot(root, isRare ? _Rank.word : _Rank.root);
  }

  /// [root] is spelled like the query but for its hamza. It takes the place of
  /// its words: امن is أمن before it is آمَنَ.
  void addLooseRoot(RootInfo root) {
    final hit = roots[root.id];
    if (hit != null && hit.rank.index < _Rank.word.index) return;
    final word = hit?.rank == _Rank.word ? hit!.weight : 0.0;
    final weight = math.max(word, root.count * _Rank.looseShare);
    roots[root.id] = _Hit(_Rank.word, weight, null, '');
  }

  /// The words of a phrase were looked for one by one. The best answer to each
  /// is before the second best to any, and words with a root before particles:
  /// رَبّ before مِن for "من ربهم".
  void addEach(List<_Hits> phrase, _Rank rank) {
    for (final (i, own) in phrase.indexed) {
      final all = [...own.roots.values, ...own.words.values];
      if (all.isEmpty) continue;
      int order(_Hit a, _Hit b) =>
          a.rank == b.rank ? b.weight.compareTo(a.weight) : a.rank.index - b.rank.index;
      final best = all.reduce((a, b) => order(a, b) <= 0 ? a : b);
      void add(Map<int, _Hit> to, int id, _Hit hit, {required bool hasRoot}) {
        final weight = hit == best
            ? (hasRoot ? 3 : 2) - i / 100
            : hit.weight / (hit.weight + best.weight);
        if (to[id] case final there? when there.weight >= weight) return;
        to[id] = _Hit(rank, weight, hit.lemma, hit.english);
      }

      own.roots.forEach((id, hit) => add(roots, id, hit, hasRoot: true));
      own.words.forEach((id, hit) => add(words, id, hit, hasRoot: false));
    }
  }

  /// [lemma] matched. A root found through several words counts them all.
  ///
  /// With [isWritten] it is the one that is named for its root, before those
  /// that are only likely to be: it is known to be written as typed. That
  /// changes nothing in the order of the results.
  void addLemma(
    Lemma lemma,
    _Rank rank,
    num places, {
    String english = '',
    bool isWritten = false,
  }) {
    final weight = places.toDouble();
    final named = isWritten ? weight + _written : weight;
    final hits = lemma.hasRoot ? roots : words;
    final id = lemma.hasRoot ? lemma.rootId : lemma.id;
    final hit = hits[id];
    if (hit == null || rank.index < hit.rank.index) {
      hits[id] = _Hit(rank, weight, lemma, english)..best = named;
    } else if (rank == hit.rank && hit.lemma != null) {
      hit.weight += weight;
      if (named > hit.best) {
        hit
          ..best = named
          ..lemma = lemma
          ..english = english;
      }
    }
  }

  /// More than any estimate, less than a counted spelling typed with its signs.
  static const double _written = 1e6;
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

  /// The same for Bangla. Only made while the app shows it.
  late final BanglaIndex _basicBangla = BanglaIndex.basic(repo.lemmas);
  SearchIndex? _full;

  final ValueNotifier<bool> _searchReady = ValueNotifier(false);

  /// Whether [search] knows every form and every meaning. Search again when it
  /// becomes true while something is typed.
  ValueListenable<bool> get searchReady => _searchReady;

  /// Loads what [search] needs to find words as they stand in the Quran. Call
  /// it when the dictionary is first shown; a second call does nothing.
  Future<void> loadSearch() async {
    if (_full != null) return;
    // The first places, by which a row names the word that was typed, are read
    // at the same time. A search does without them.
    final places = repo.warmUp().onError(
          (Object e, _) => debugPrint('Mufradat: the first places could not be read: $e'),
        );
    final index = await repo.loadSearchIndex();
    await places;
    _full = index;
    _searchReady.value = true;
  }

  /// A short summary of [root]: the glosses of its most used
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
  /// Vowel marks and hamzas may be left out. The order is: the root itself
  /// (unless its letters are far more often another word), that very word, roots
  /// that start with the query, words that start with it. Only if there are none,
  /// each word of a phrase by itself, or words that have the query inside. If
  /// several words are spelled like the query, the most likely is the first, and
  /// there vowel marks count that were typed (see [SearchRules.likelihood]).
  ///
  /// English is looked for in the glosses of every place a word occurs, but for
  /// words that stand for few of its places and are usual for another word
  /// (tool/search_index.py has the rule); "to", "he" and the like are
  /// ignored, and the other words must all be there; if no word has them all,
  /// each is looked for by itself. Whole words go before words that start with
  /// the query, and the more places have the meaning the earlier. People and
  /// books are found by their English names as well: "moses", "torah"; and some
  /// words by others that people type: "village", "taqwa" (see
  /// [SearchIndex.read]).
  ///
  /// While the app is in Bangla, a Bangla query is looked for in the same way in
  /// the Bangla glosses and dictionary meanings (see [BanglaIndex]). English is
  /// found in both languages of the app.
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
    final bangla = !arabic && repo.language.value == AppLanguage.bn && BanglaText.isBangla(q);
    final hits = arabic
        ? _searchArabic(_withLongAlif(query))
        : bangla
        ? _searchBangla(query)
        : _searchEnglish(q);
    if (noteOf != null) {
      String fold(String text) {
        final folded = foldForSearch(text);
        return bangla ? BanglaText.near(BanglaText.normal(folded)) : folded;
      }

      final typed = fold(query);
      for (final r in repo.roots) {
        final note = noteOf(r);
        if (note.isEmpty) continue;
        final folded = ' ${fold(note)}';
        if (folded.contains(typed.length < 3 ? ' $typed' : typed)) hits.addRoot(r, _Rank.note);
      }
    }
    return _sorted(hits);
  }

  List<RootMatch> _sorted(_Hits hits) {
    final found = [
      for (final MapEntry(:key, :value) in hits.roots.entries) (root: repo.roots[key], hit: value),
      for (final hit in hits.words.values) (root: null, hit: hit),
    ];
    // Ends in an order that never depends on how the hits were found.
    int id(({_Hit hit, RootInfo? root}) f) => f.root?.id ?? f.hit.lemma!.id;
    found.sort((a, b) {
      var d = a.hit.rank.index - b.hit.rank.index;
      if (d == 0 && a.hit.rank.isStart) d = (a.root == null ? 1 : 0) - (b.root == null ? 1 : 0);
      if (d == 0) d = b.hit.weight.compareTo(a.hit.weight);
      return d != 0 ? d : id(a) - id(b);
    });
    return [
      for (final (:root, :hit) in found)
        RootMatch(
          root,
          switch (hit.rank) {
            _Rank.root || _Rank.rootStart => RootMatchKind.root,
            _Rank.note => RootMatchKind.note,
            _Rank.meaning ||
            _Rank.meaningRare ||
            _Rank.meaningStart ||
            _Rank.meaningOther => RootMatchKind.meaning,
            _ => hit.lemma == null ? RootMatchKind.root : RootMatchKind.word,
          },
          hit.lemma,
          hit.english,
        ),
    ];
  }

  // ------------------------------------------------------------------ Arabic

  static final _waved = RegExp('(?<=[\u0621-\u0652])آ');

  /// [query] with جاء for جآء if only that is a word. Some programs make one
  /// letter of the alif and the wave over it, and that letter is also the hamza
  /// and alif of قرآن.
  String _withLongAlif(String query) {
    final written = SearchRules.withLastHamza(query);
    if (!_waved.hasMatch(written)) return written;
    final plain = written.replaceAll(_waved, 'ا');
    bool isWord(String text) {
      var found = false;
      final form = ' ${foldArabic(text).replaceAll(' ', '')} ';
      _eachForm(form, loose: false, (_, _) => found = true);
      return found;
    }

    return !isWord(written) && isWord(plain) ? plain : written;
  }

  /// [written] is as it was typed.
  _Hits _searchArabic(String written) {
    final words = foldArabic(written).split(' ');
    final typed = words.join();
    final hits = _exactArabic(typed, written);
    final hamza = typed.contains('ء');
    _startOfArabic(typed, hits, loose: !hamza);
    if (!hamza || typed.length >= SearchRules.fewLetters || hits.isEmpty) {
      _exactArabicLoose(typed, written, hits);
    }
    if (hits.isEmpty) _startOfArabic(typed, hits, loose: true);
    if (!hits.isEmpty) return hits;

    // Several words of an ayah: each for itself.
    if (words.length > 1 && words.any((w) => w.length > 1)) {
      final each = <_Hits>[];
      for (final written in written.split(_spaces)) {
        final word = foldArabic(written);
        if (word.isEmpty) continue; // a pause sign
        final own = _exactArabic(word, written);
        if (own.isEmpty) _exactArabicLoose(word, written, own);
        each.add(own);
      }
      hits.addEach(each, _Rank.word);
      if (!hits.isEmpty) return hits;
    }
    // A prefix the word does not have in the Quran.
    for (final rest in SearchRules.withoutPrefixes(typed)) {
      final own = _exactArabic(rest, rest);
      if (own.isEmpty) _exactArabicLoose(rest, rest, own);
      own.roots.forEach((id, hit) => hits.roots[id] = hit..rank = _Rank.wordInside);
      own.words.forEach((id, hit) => hits.words[id] = hit..rank = _Rank.wordInside);
      if (!hits.isEmpty) return hits;
    }
    if (typed.length >= SearchRules.fewLetters) {
      _eachForm(
        withoutHamza(typed),
        loose: true,
        (l, _) => hits.addLemma(l, _Rank.wordPart, l.count),
      );
    }
    return hits;
  }

  /// Whether [written] is known to be [lemma]: by its first place, the first of
  /// one of its tenses, or the table of [SearchRules.isWrittenSo].
  bool _isWritten(Lemma lemma, String written) => SearchRules.isWrittenSo(
        lemma,
        written,
        [null, if (lemma.isVerb) ...const ['PERF', 'IMPF', 'IMPV']]
            .map((tense) => repo.firstWordIfReady(lemma, tense: tense)?.text),
      );

  /// Roots and words spelled [typed], which is folded; [written] is not.
  _Hits _exactArabic(String typed, String written) {
    final hits = _Hits();
    _eachForm(
      ' $typed ',
      loose: false,
      (l, _) => hits.addLemma(
        l,
        _Rank.word,
        SearchRules.likelihood(l, written),
        isWritten: _isWritten(l, written),
      ),
    );
    // What can only be a word shows that word, and not its root alone.
    final isWord = SearchRules.isWord(written);
    for (final r in repo.roots) {
      if (_foldedRoots[r.id] != typed) continue;
      if (isWord) {
        hits.addRoot(r, _Rank.word, share: 0.001);
      } else {
        hits.addRootLetters(r);
      }
    }
    return hits;
  }

  /// The same without the difference between hamza and alif.
  void _exactArabicLoose(String typed, String written, _Hits hits) {
    final text = withoutHamza(typed);
    final rank = typed.contains('ء') ? _Rank.wordLoose : _Rank.word;
    // Who writes the vowels writes the hamza as well.
    final share = SearchRules.isWord(written) ? _Rank.looseShare / 100 : _Rank.looseWordShare;
    for (final r in repo.roots) {
      if (_looseRoots[r.id] == text && !SearchRules.isWord(written)) hits.addLooseRoot(r);
    }
    _eachForm(' $text ', loose: true, (l, _) {
      final likely = SearchRules.likelihood(l, written, loose: true);
      hits.addLemma(l, rank, likely * share);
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

  _Hits _searchEnglish(String query) {
    final index = _full ?? _basic;
    final words = SearchRules.tellingWords(englishWords(query), index);
    var hits = _Hits();
    if (words.isEmpty) return hits;
    final typed = [for (final word in words) index.read(word)];
    final starts = SearchRules.mayBeStart(words);
    _eachMeaning(typed, hits, starts: starts);
    // Other forms of a word do not keep a meaning that begins with it away.
    if (!starts && !hits.hasOwnMeaning) _eachMeaning(typed, hits = _Hits(), starts: true);
    // No word means all of it: each for itself.
    if (hits.isEmpty && typed.length > 1) {
      final each = [for (final _ in typed) _Hits()];
      for (final (i, word) in typed.indexed) {
        _eachMeaning([word], each[i], starts: false);
      }
      hits.addEach(each, _Rank.meaning);
    }
    return hits;
  }

  /// Finds the words that mean all of [typed], with [starts] also those of
  /// which a meaning only begins like that.
  void _eachMeaning(List<TypedEnglish> typed, _Hits hits, {required bool starts}) {
    final index = _full ?? _basic;
    next:
    for (final l in repo.lemmas) {
      var places = l.count;
      var english = '';
      var whole = true, plain = true, other = false;
      for (final word in typed) {
        final meaning = index.meaningOf(l, word, starts: starts);
        if (meaning == null) continue next;
        if (english.isEmpty) english = meaning.english;
        places = math.min(places, meaning.places);
        whole &= meaning.whole;
        plain &= meaning.plain;
        other |= meaning.other;
      }
      final rank = other
          ? _Rank.meaningOther
          : !whole
          ? _Rank.meaningStart
          : places * 10 >= l.count
          ? _Rank.meaning
          : _Rank.meaningRare;
      if (index.names.contains(english)) {
        english = '${english[0].toUpperCase()}${english.substring(1)}';
      }
      hits.addLemma(l, rank, plain ? places * _Rank.plainShare : places, english: english);
    }
  }

  // ------------------------------------------------------------------ Bangla

  _Hits _searchBangla(String query) {
    final index = _full?.bangla ?? _basicBangla;
    final hits = _addMeanings(index.find(repo.lemmas, query), _Hits());
    // No word means all of it: each for itself.
    if (hits.isEmpty) {
      hits.addEach(
        [for (final found in index.findEach(repo.lemmas, query)) _addMeanings(found, _Hits())],
        _Rank.meaning,
      );
    }
    return hits;
  }

  _Hits _addMeanings(BanglaMeanings found, _Hits hits) {
    found.forEach((id, meaning) {
      final (:word, :places, :whole, :spelled, :plain) = meaning;
      final lemma = repo.lemmas[id];
      final rank = !whole
          ? _Rank.meaningStart
          : spelled && places * 10 >= lemma.count
          ? _Rank.meaning
          : _Rank.meaningRare;
      hits.addLemma(lemma, rank, plain ? places * _Rank.plainShare : places, english: word);
    });
    return hits;
  }
}
