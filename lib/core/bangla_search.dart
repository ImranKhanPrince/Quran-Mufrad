/// How the searches read Bangla: what was typed, the meanings of the dictionary
/// words, and the names of the surahs.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'models.dart';

/// Rules for Bangla text. The words of the index are made by the same ones, see
/// tool/bn/search_words.py.
abstract final class BanglaText {
  static final _bangla = RegExp('[\u0980-\u09FF]');
  static final _word = RegExp('[\u0980-\u09E3\u09F0-\u09F1\u09FC]+');

  /// Signs inside a word, which people leave out: মু’মিন, দু'জন, আল্লাহ্\u200Cর.
  static final _inside = RegExp("\u09CD\u200C|['’‘`\u200C\u200D]");

  /// Whether [text] has Bangla letters in it.
  static bool isBangla(String text) => _bangla.hasMatch(text);

  /// Letters that can be stored as one character or as two, as the data has them
  /// (NFC): ড়, ঢ় and য় as two, ো and ৌ as one.
  static final _composed = RegExp('[\u09DC\u09DD\u09DF]|\u09C7[\u09BE\u09D7]');
  static String normal(String text) => text.replaceAllMapped(
        _composed,
        (m) => switch (m[0]!) {
          '\u09DC' => '\u09A1\u09BC',
          '\u09DD' => '\u09A2\u09BC',
          '\u09DF' => '\u09AF\u09BC',
          '\u09C7\u09BE' => '\u09CB',
          _ => '\u09CC',
        },
      );

  /// The Bangla words of [text], in order.
  static List<String> words(String text) =>
      [for (final m in _word.allMatches(normal(text).replaceAll(_inside, ''))) m[0]!];

  static final _near = RegExp('[\u0981\u0988\u098A\u09C0\u09C2\u09A3\u09CE]|(?<!\u09CD)\u09AF(?!\u09BC)');

  /// [text] in one of the spellings that sound the same and that people mix up:
  /// নামাজ for নামায, নবি for নবী, চাদ for চাঁদ.
  static String near(String text) => text.replaceAllMapped(
        _near,
        (m) => switch (m[0]!) {
          '\u0981' => '',
          '\u0988' => '\u0987',
          '\u098A' => '\u0989',
          '\u09C0' => '\u09BF',
          '\u09C2' => '\u09C1',
          '\u09A3' => '\u09A8',
          '\u09CE' => '\u09A4',
          _ => '\u099C',
        },
      );

  static final _sibilant = RegExp('[\u09B6\u09B7\u099B]');
  static final _silent = RegExp('\u09CD\u09AC|[\u09CD\u0983]');

  /// [near], and without differences that may also tell words apart: মাছ, "fish", and
  /// মাস, "month", are one. For when nothing is found otherwise.
  static String loose(String text) => near(text)
      .replaceAll(_sibilant, '\u09B8')
      .replaceAll(_silent, '')
      .replaceAll('\u0999', '\u0982');

  static final _joints = RegExp(r"[\s\-'’‘`ʿʾ()/,\u200C\u200D]");
  static final _surah = RegExp('^\\s*স[ূু]রা[হ]?[\\s\\-]+(?=\\S)');
  static final _twice = RegExp(r'(.)\1+');
  static final _lastH = RegExp('(?<=\u09BE)হ\$');
  static final _vowels = RegExp('[\u098F\u0993\u09C7\u09CB]');

  /// The name of a surah for the search: Arabic names are written in many ways in
  /// Bangla. ফাতেহা is ফাতিহা, বাকারাহ is বাকারা, ইয়াছিন is ইয়া-সীন.
  static String surahName(String text) => loose(normal(text).replaceFirst(_surah, ''))
      .replaceAll(_joints, '')
      .replaceAllMapped(
        _vowels,
        (m) => switch (m[0]!) {
          '\u098F' => '\u0987',
          '\u0993' => '\u0989',
          '\u09C7' => '\u09BF',
          _ => '\u09C1',
        },
      )
      .replaceAllMapped(_twice, (m) => m[1]!)
      .replaceFirst(_lastH, '');

  static final _vowelAtEnd = RegExp('[\u0985-\u0994\u09BE-\u09CC]\$');

  /// The endings of a noun, and whether each follows a vowel, or a consonant.
  static final _cases = [
    for (final (ending, vowel, consonant) in const [
      ('দেরকে', true, true), ('েদেরকে', false, true), ('দের', true, true), ('েদের', false, true),
      ('য়ের', true, false), ('ের', false, true), ('র', true, false),
      ('কে', true, true), ('েরা', false, true), ('রা', true, true),
      ('েতে', false, true), ('তে', true, true), ('য়ে', true, false), ('য়', true, false),
      ('ে', false, true),
    ])
      (normal(ending), vowel, consonant),
  ];
  static const _numbers = ['গুলো', 'গুলি', 'সমূহ', 'গণ', 'টি', 'টা'];

  /// What may hang on a word of two letters without a vowel sign: ঘরে, দলটি.
  static const _onShort = {'ের', 'ে', 'কে', 'টি', 'গুলো', 'গুলি', 'সমূহ', 'গণ'};

  /// And on one of two signs: মা, মায়ের.
  static final _onShortest = {normal('য়ের'), normal('য়ে')};

  static String? _without(String word, String ending, {bool vowel = true, bool consonant = true}) {
    if (!word.endsWith(ending)) return null;
    final base = word.substring(0, word.length - ending.length);
    if (base.length < 2 || base.endsWith('\u09CD')) return null;
    final afterVowel = _vowelAtEnd.hasMatch(base) || ending == 'র' && base.endsWith('হ');
    if (!(afterVowel ? vowel : consonant)) return null;
    if (base.length == 2 && !(afterVowel ? _onShortest : _onShort).contains(ending)) return null;
    return base;
  }

  /// [word] itself, and what is left of it without the endings a noun may have:
  /// মানুষগুলোকেও gives মানুষগুলোকে, মানুষগুলো, মানুষ. Two words that share a base are
  /// taken for one.
  static Set<String> bases(String word) {
    final out = {word};
    for (final emphatic in const ['ও', 'ই']) {
      if (_without(word, emphatic) case final base? when base.length > 2) out.add(base);
    }
    for (final w in [...out]) {
      for (final (ending, vowel, consonant) in _cases) {
        if (_without(w, ending, vowel: vowel, consonant: consonant) case final base?) out.add(base);
      }
    }
    for (final w in [...out]) {
      for (final ending in _numbers) {
        if (_without(w, ending) case final base?) out.add(base);
      }
    }
    return out;
  }

  /// Whether the Bangla [text] has the word [found], or one that begins with what
  /// was [typed] for it.
  static bool says(String text, String found, String typed) {
    final said = [for (final word in words(text)) near(word)];
    final own = {for (final base in bases(found)) near(base)};
    if (said.any((word) => bases(word).any(own.contains))) return true;
    final name = near(found);
    return words(typed).map(near).where(name.startsWith).any((t) => said.any((w) => w.startsWith(t)));
  }
}

/// Where a Bangla search found a word of the dictionary: by which [word] of its
/// meanings, and at how many of its `places`. `whole` is false if that one only begins
/// like what was typed. `spelled` is false if it only sounds like that: দীন,
/// "religion", for দিন, "day". `plain` is true if it is all that one of the meanings
/// in the dictionary says.
typedef BanglaMeaning = ({String word, int places, bool whole, bool spelled, bool plain});

/// What one way of reading a Bangla query finds, by [Lemma.id].
typedef BanglaMeanings = Map<int, BanglaMeaning>;

/// For every dictionary word the Bangla words that translate it in the Quran
/// and in the dictionary. Made by tool/build_bn.py, see `QuranRepo.loadSearchIndex`.
class BanglaIndex {
  BanglaIndex._(this._words, this._near, this._skip);

  /// The index as it is stored. [withNear] has to follow, in slices on the web.
  factory BanglaIndex.fromJson(Object? json) {
    final data = json as Map<String, dynamic>;
    return BanglaIndex._(
      [for (final w in data['words'] as List) ' $w '],
      const [],
      [
        for (final level in data['skip'] as List) {...(level as List).cast<String>()},
      ],
    );
  }

  /// An index made on the spot from the dictionary meanings, for a search before
  /// the full one is there. [Lemma.gloss] must be Bangla.
  factory BanglaIndex.basic(List<Lemma> lemmas) {
    final words = [for (final l in lemmas) ' ${BanglaText.words(l.gloss).toSet().join(' ')} '];
    return BanglaIndex._(words, [for (final w in words) BanglaText.near(w)], const []);
  }

  /// Words between spaces, each with its places if that is more than one:
  /// " বই=203 লেখা=9 ফয়সালা ".
  final List<String> _words;

  /// The same as [BanglaText.near] has them, in the same order.
  final List<String> _near;

  /// Words that say nothing as long as others are there: conjunctions, pronouns,
  /// postpositions and light verbs, in the order in which they are left out.
  final List<Set<String>> _skip;

  int get length => _words.length;

  /// The entry at [id] as [withNear] needs it.
  String nearOf(int id) => BanglaText.near(_words[id]);

  BanglaIndex withNear(List<String> near) => BanglaIndex._(_words, near, _skip);

  late final List<String> _loose = [for (final w in _words) BanglaText.loose(w)];

  /// The words of a dictionary word, as they are stored. For tests.
  @visibleForTesting
  List<String> wordsOf(Lemma lemma) => [
        for (final word in _words[lemma.id].trim().split(' '))
          if (word.isNotEmpty) word.split('=').first,
      ];

  /// The words of [text] that say what it means: "বিশ্বাস করা" is বিশ্বাস.
  List<String> telling(String text) {
    var left = BanglaText.words(text).toSet().toList();
    for (final level in _skip) {
      final rest = [
        for (final word in left)
          if (!level.contains(word)) word,
      ];
      if (rest.isEmpty) break;
      left = rest;
    }
    return left;
  }

  /// What [query] finds among [lemmas], the strict ways to read it first. A looser
  /// one is made only when it is asked for. All words of the query must be found.
  Iterable<BanglaMeanings> readings(List<Lemma> lemmas, String query) sync* {
    var words = telling(query);
    if (words.isEmpty) return;
    // "বিশ্বাস ক" on the way to "বিশ্বাস করা".
    if (words.length > 1 && words.last.length == 1) words = words.sublist(0, words.length - 1);
    // Two letters are the start of too many words, unless nothing else is meant.
    final mayBeStart = words.last.length > 2;
    yield _find(lemmas, words, starts: mayBeStart);
    final alone = words.length == 1;
    if (!mayBeStart && alone) yield _find(lemmas, words, starts: true);
    yield _find(lemmas, words, starts: mayBeStart || alone, loose: true);
  }

  /// The first of [readings] that finds anything.
  BanglaMeanings find(List<Lemma> lemmas, String query) => readings(lemmas, query)
      .firstWhere((found) => found.isNotEmpty, orElse: () => const {});

  /// What the words of [query] find, each for itself. For a phrase of which no
  /// dictionary word means all.
  List<BanglaMeanings> findEach(List<Lemma> lemmas, String query) =>
      [for (final word in telling(query)) find(lemmas, word)];

  BanglaMeanings _find(
    List<Lemma> lemmas,
    List<String> words, {
    required bool starts,
    bool loose = false,
  }) {
    final typed = [for (final word in words) _Typed(word, loose: loose)];
    final out = <int, BanglaMeaning>{};
    next:
    for (final lemma in lemmas) {
      BanglaMeaning? all;
      for (final word in typed) {
        final meaning = _meaningOf(lemma, word, starts: starts);
        if (meaning == null) continue next;
        all = all == null
            ? meaning
            : (
                word: all.word,
                places: math.min(all.places, meaning.places),
                whole: all.whole && meaning.whole,
                spelled: all.spelled && meaning.spelled,
                plain: all.plain && meaning.plain,
              );
      }
      out[lemma.id] = all!;
    }
    return out;
  }

  BanglaMeaning? _meaningOf(Lemma lemma, _Typed typed, {required bool starts}) {
    final text = (typed.loose ? _loose : _near)[lemma.id];
    if (!typed.mayBeIn(text)) return null;
    final folded = text.trim().split(' ');
    final stored = _words[lemma.id].trim().split(' ');
    var places = 0;
    String? whole, begun;
    var spelled = false;
    var begunPlaces = 0;
    for (var i = 0; i < folded.length; i++) {
      if (!typed.mayBe(folded[i])) continue;
      final equals = stored[i].indexOf('=');
      final word = equals < 0 ? stored[i] : stored[i].substring(0, equals);
      final times = equals < 0 ? 1 : int.parse(stored[i].substring(equals + 1));
      if (typed.isForm(word)) {
        // One that is spelled as it was typed if there is any.
        final isSpelled = typed.isForm(word, exactly: true);
        if (whole == null || isSpelled && !spelled || word == typed.text) whole = word;
        spelled |= isSpelled;
        places += times;
      } else if (begun == null && folded[i].startsWith(typed.folded)) {
        begun = word;
        begunPlaces = times;
      }
    }
    if (whole != null) {
      return (
        word: whole,
        places: math.min(places, lemma.count),
        whole: true,
        spelled: spelled,
        plain: _meansJust(lemma, typed),
      );
    }
    if (!starts || begun == null) return null;
    return (
      word: begun,
      places: math.min(begunPlaces, lemma.count),
      whole: false,
      spelled: false,
      plain: false,
    );
  }

  static final _senses = RegExp('[,;/]');
  static final _brackets = RegExp(r'\([^)]*\)?');

  /// Whether one of the meanings that the dictionary gives [lemma] is just this word.
  bool _meansJust(Lemma lemma, _Typed typed) => lemma.gloss
      .replaceAll(_brackets, '')
      .split(_senses)
      .map(telling)
      .any((words) => words.isNotEmpty && words.every((word) => typed.isForm(word)));
}

/// A Bangla word that was typed.
class _Typed {
  _Typed(this.text, {required this.loose}) {
    _spelled = BanglaText.bases(text);
    _bases = {for (final base in _spelled) _fold(base)};
    // None that begins with another is needed to look for it.
    _heads = [
      for (final base in _bases)
        if (!_bases.any((other) => other != base && base.startsWith(other))) base,
    ];
  }

  final String text;
  final bool loose;
  late final String folded = _fold(text);
  late final Set<String> _spelled;
  late final Set<String> _bases;
  late final List<String> _heads;

  String _fold(String word) => loose ? BanglaText.loose(word) : BanglaText.near(word);

  /// Whether [entry], words between spaces, has one that [mayBe] it.
  bool mayBeIn(String entry) => _heads.any((head) => entry.contains(' $head'));

  /// Quick, for a word that is folded already.
  bool mayBe(String folded) => _heads.any(folded.startsWith);

  /// Whether [word] is this word with the same or another ending, and with [exactly]
  /// in the same spelling.
  bool isForm(String word, {bool exactly = false}) => BanglaText.bases(word).any(
        (base) => exactly ? _spelled.contains(base) : _bases.contains(_fold(base)),
      );
}
