/// The hidden text the searches of the Dictionary and the Library look through,
/// and the rules they share.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'bangla_search.dart';
import 'grammar.dart';
import 'models.dart';

/// For every dictionary word the spellings it has in the Quran and the English
/// words that translate it. Lists are indexed by [Lemma.id].
///
/// For Bangla there is a [bangla] index beside it.
///
/// The full index is an asset made by tool/search_index.py, see
/// `QuranRepo.loadSearchIndex`. [SearchIndex.basic] stands in for it until it
/// is there; it knows only the dictionary words and their glosses.
class SearchIndex {
  SearchIndex._(
    this.forms,
    this.looseForms,
    this.meanings,
    this.functionWords, [
    this.names = const {},
  ]);

  /// The index as it is stored. What its [looseForms] need is done later, in
  /// slices, by [SearchIndex.withLooseForms].
  factory SearchIndex.fromJson(Object? json) {
    final data = json as Map<String, dynamic>;
    return SearchIndex._(
      [for (final f in data['forms'] as List) ' $f '],
      const [],
      [for (final w in data['words'] as List) ' $w '],
      {for (final w in data['skip'] as List) w as String},
      {for (final w in data['names'] as List) w as String},
    );
  }

  /// An index made on the spot from what is always in memory.
  factory SearchIndex.basic(List<Lemma> lemmas) {
    final forms = [
      for (final l in lemmas)
        ' ${[l.text, l.imperfect, l.imperative].where((f) => f.isNotEmpty).map(foldArabic).join(' ')} ',
    ];
    return SearchIndex._(
      forms,
      [for (final f in forms) withoutHamza(f)],
      [for (final l in lemmas) ' ${englishWords(l.glossEn).join(' ')} '],
      const {'to', 'he', 'she', 'it', 'they', 'the', 'a', 'an', 'is', 'was', 'will', 'has', 'and'},
    );
  }

  /// Spellings between spaces, folded by [foldArabic]: " كتب كتاب الكتب ". The
  /// dictionary word itself is the first.
  final List<String> forms;

  /// [forms] without the difference between hamza and alif.
  final List<String> looseForms;

  /// English words between spaces, each with how often it translates the word
  /// if that is more than once, most first: " book=203 record=9 decree ". Those
  /// that stand for few of its places are left out, and the English name of a
  /// person or a book is added: " musa=136 moses=136 ".
  final List<String> meanings;

  /// Words like "to" and "he", which are left out of [meanings] unless a word
  /// means just that.
  final Set<String> functionWords;

  /// The words of [meanings] that are names, in lower case as there.
  final Set<String> names;

  /// What a Bangla query is looked for in. Null while the app is in English, and
  /// until it is loaded. Only `QuranRepo` sets it, so that whoever has this index
  /// searches in the language of the app.
  BanglaIndex? bangla;

  SearchIndex withLooseForms(List<String> looseForms) =>
      SearchIndex._(forms, looseForms, meanings, functionWords, names);

  /// Every word of [meanings] once, by its [englishStem]. Made when a search
  /// first needs it, which few do.
  late final Map<String, Set<String>> _byStem = () {
    final out = <String, Set<String>>{};
    for (final word in {for (final m in meanings) ...m.split(' ').map((w) => w.split('=').first)}) {
      if (word.isNotEmpty) out.putIfAbsent(englishStem(word), () => {}).add(word);
    }
    return out;
  }();

  /// How [typed], one English word in lower case, is looked for: as itself, in
  /// American spelling as the glosses have it, and by [_table].
  TypedEnglish read(String typed) {
    final spelled = SearchRules.americanSpelling(typed);
    final stem = englishStem(spelled);
    // "Villages" are looked for like "village", but "drink", which the glosses have,
    // not like "drunk".
    final targets = _table[typed] ??
        _table[spelled] ??
        (_isMeaning(typed) ? null : _tableByStem[stem]) ??
        const [];
    final words = {
      typed,
      spelled,
      for (final target in targets)
        if (!_isKey(target)) ...?_byStem[englishStem(target)],
    };
    // Another form of the word, if this one is nowhere: "dogs" for "dog",
    // "gentleness" for "gentle".
    final others = <String>{};
    if (targets.isEmpty) {
      final isNowhere = !_isMeaning(typed, start: true) && !_isMeaning(spelled, start: true);
      // And for a form with a usual ending, which the meaning of one word may
      // have while the places of many say it otherwise: "opening" is also
      // "open" and "opened", and not only the "neck opening" of a garment.
      // What has the form typed goes first, the rest after it: "goods" is
      // عَرَض before it is "good", and "evening" مَساء before it is "even".
      // Not for a form of another word, as "was" is of "be".
      if (isNowhere || _isInflected(spelled)) {
        final forms =
            _byStem[stem] ?? _byStem[englishStem(spelled.replaceFirst(_ending, ''))] ?? const {};
        (isNowhere ? words : others).addAll(forms.where((w) => !words.contains(w)));
      }
    }
    return TypedEnglish._(
      typed,
      {typed, spelled},
      words,
      others,
      {...targets.where(_isKey)},
      typed.length < _fewToBegin
          ? const {}
          : {
              for (final MapEntry(:key, :value) in _table.entries)
                if (key.startsWith(typed)) ...value.where(_isKey),
            },
    );
  }

  /// Whether any of the [meanings] has [word], or with [start] one that begins
  /// with it.
  bool _isMeaning(String word, {bool start = false}) =>
      meanings.any((m) => SearchRules.meaningAt(m, word, starts: start) >= 0);

  /// Whether [lemma] means [typed], and where that is said. With [starts] a
  /// word that only begins with it is enough, if it is not there itself.
  ///
  /// `places` is how often it does, all inflections of the typed word counted
  /// together. `plain` is true if [lemma] is glossed with nothing else. `whole`
  /// is false for a mere beginning; "opened" is no beginning of "open" but a
  /// form of it, if it is `plain`: فَتَحَ, "we opened". `other` is true if
  /// only another form of the typed word is there, one that goes after those
  /// that have it itself ([TypedEnglish._others]).
  ({String english, int places, bool whole, bool plain, bool other})? meaningOf(
    Lemma lemma,
    TypedEnglish typed, {
    required bool starts,
  }) {
    if (typed._keys.contains(lemma.key)) {
      return (english: typed.text, places: lemma.count, whole: true, plain: true, other: false);
    }
    final text = _texts[lemma.id] ??= _withGloss(lemma);
    ({String english, int places, bool whole, bool plain, bool other}) allForms(
      String english,
      String stem, {
      bool other = false,
    }) {
      var sum = 0;
      for (var from = 1; from < text.length; from = text.indexOf(' ', from) + 1) {
        final (other, times) = _wordAt(text, from);
        if (englishStem(other) == stem) sum += times;
      }
      return (
        english: english,
        places: math.min(sum, lemma.count),
        whole: true,
        plain: _meansJust(lemma, stem),
        other: other,
      );
    }

    for (final word in typed._words) {
      if (SearchRules.meaningAt(text, word, starts: false) >= 0) {
        return allForms(word, englishStem(word));
      }
    }
    if (starts) {
      for (final word in typed._spelled) {
        final at = SearchRules.meaningAt(text, word, starts: true);
        if (at < 0) continue;
        final (english, places) = _wordAt(text, at + 1);
        final stem = englishStem(word);
        return englishStem(english) == stem && _meansJust(lemma, stem)
            ? allForms(english, stem)
            : (english: english, places: places, whole: false, plain: false, other: false);
      }
      if (typed._begun.contains(lemma.key)) {
        return (
          english: _askedAs(lemma.key, typed.text),
          places: lemma.count,
          whole: false,
          plain: false,
          other: false,
        );
      }
    }
    for (final word in typed._others) {
      if (SearchRules.meaningAt(text, word, starts: false) >= 0) {
        return allForms(word, englishStem(word), other: true);
      }
    }
    return null;
  }

  /// The word of [meanings] that begins at [from], and its places.
  static (String, int) _wordAt(String text, int from) {
    final word = text.substring(from, text.indexOf(' ', from));
    final equals = word.indexOf('=');
    return equals < 0
        ? (word, 1)
        : (word.substring(0, equals), int.parse(word.substring(equals + 1)));
  }

  /// The [meanings] of [lemma] and the words of its gloss that are not among
  /// them, because the gloss was written by hand: "attend to" for راعَى.
  String _withGloss(Lemma lemma) {
    final text = meanings[lemma.id];
    return [
      text,
      for (final word in _tellingGloss(lemma))
        if (SearchRules.meaningAt(text, word, starts: false) < 0) '$word=${lemma.count} ',
    ].join();
  }

  final Map<int, String> _texts = {};

  Iterable<String> _tellingGloss(Lemma lemma) =>
      englishWords(lemma.glossEn).where((word) => !functionWords.contains(word)).toSet();

  /// Whether the gloss of [lemma] says nothing but the word with this [stem].
  bool _meansJust(Lemma lemma, String stem) {
    final said = _tellingGloss(lemma);
    return said.isNotEmpty && said.every((word) => englishStem(word) == stem);
  }
}

/// One English word that was typed, and what it is looked for as. See
/// [SearchIndex.read].
class TypedEnglish {
  const TypedEnglish._(
    this.text,
    this._spelled,
    this._words,
    this._others,
    this._keys,
    this._begun,
  );

  final String text;

  /// As typed, and in American spelling.
  final Set<String> _spelled;

  /// These and the other words of the meanings that answer it.
  final Set<String> _words;

  /// Other forms of it, which answer it after all of [_words]: "open" and
  /// "opened" for "opening".
  final Set<String> _others;

  /// The [Lemma.key]s that answer it, and those that will when it is typed to
  /// its end.
  final Set<String> _keys;
  final Set<String> _begun;
}

/// One letter of an Arabic word that is compared with its signs.
class _Letter {
  _Letter(this.folded, {this.seat = 0, this.isTa = false});

  /// As [foldArabic] has it.
  int folded;

  /// أ or إ, or 0 for any other letter.
  final int seat;

  /// ة, which [folded] does not tell from ه.
  final bool isTa;

  /// One of [SearchRules._vowels], or 0 if none is written.
  int vowel = 0;
  bool tanween = false;
  bool doubled = false;

  /// و or ى with a small alif: a long a, as in ٱلصَّلَوٰةَ and هَدَىٰهُمْ.
  bool soundsA = false;

  bool get isSigned => vowel != 0 || doubled;
  bool get isAlif => folded == 0x0627;
  bool get isWeak => isAlif || folded == 0x0648 || folded == 0x064A;

  _Letter withVowel(int vowel) => _Letter(folded, seat: seat, isTa: isTa)
    ..vowel = vowel
    ..doubled = doubled
    ..soundsA = soundsA;
}

/// A form of a dictionary word that can stand in what was typed.
typedef _Stem = ({List<_Letter> letters, _Tense tense, int places});

/// Of a verb.
enum _Tense { none, perfect, imperfect, command }

final _notInWord = RegExp('[^a-z0-9]+');

/// The words of an English [text], folded.
List<String> englishWords(String text) =>
    foldForSearch(text).split(_notInWord).where((w) => w.isNotEmpty).toList();

/// How the Dictionary and the Library read what was typed. What each of them
/// does with it, and in which order, is its own affair.
abstract final class SearchRules {
  static final _arabic = RegExp('[\u0621-\u064A]');
  static final _seatAtEnd = RegExp(r'(?<=^.)ئ$');
  static final _joined = RegExp('^[وف]');
  static final _attached = RegExp('^[بكلس]');
  static final _article = RegExp('^ال|^ل(?=ل)');

  /// The article after ل has lost its alif: للقلم is ل, ال and قلم.
  static final _articleAfterLam = RegExp('^ا?ل');

  /// Fewer letters than this are the start of too many words, and are never
  /// looked for inside one.
  static const int fewLetters = 3;

  /// Whether [folded], as [foldForSearch] or [foldArabic] gives it, is Arabic.
  static bool isArabic(String folded) => _arabic.hasMatch(folded);

  /// [typed] with شيء for شئ, as it is often typed.
  static String withLastHamza(String typed) => typed.replaceFirst(_seatAtEnd, 'يء');

  /// [typed], folded, without one, two or three prefixes, as long as three
  /// letters are left: "والكتاب", "الكتاب", "كتاب". A caller takes the first that
  /// is a word: "لليل" gives "ليل" before it could lose its own lam.
  static List<String> withoutPrefixes(String typed) {
    final out = <String>[];
    var rest = typed;
    var afterLam = false;
    for (final prefix in [_joined, _attached, null]) {
      final next = rest.replaceFirst(prefix ?? (afterLam ? _articleAfterLam : _article), '');
      if (next.length < fewLetters) break;
      afterLam = prefix == _attached && rest.startsWith('ل');
      if (next != rest) out.add(rest = next);
    }
    return out;
  }

  static final _mark = RegExp('[\u064B-\u0652\u06E1]');
  static final _neverInRoot = RegExp('[إآٱة\u0670]');

  /// Whether Arabic [typed] can only be a word, not the letters of a root: it
  /// has all its vowel signs, or a letter that no root is written with. A long
  /// vowel has no sign of its own: قِيلَ.
  static bool isWord(String typed) {
    if (_neverInRoot.hasMatch(typed)) return true;
    final letters = _letters(typed, loose: false);
    for (var i = 0; i < letters.length - 1; i++) {
      if (letters[i].isSigned) continue;
      if (i == 0 || !letters[i].isWeak || !letters[i - 1].isSigned) return false;
    }
    return letters.length > 1;
  }

  /// How likely it is that [lemma] is meant by [typed], which is one of its
  /// spellings: about the number of its places that are spelled like that.
  ///
  /// The word is looked for in [typed] as the dictionary shows it, a verb also
  /// in its other tenses and in the passive. What stands before and after it
  /// must be what Arabic puts there: وَ, ٱلْ, an ending, a pronoun. So لا is not
  /// in لَيْلًا, and ل is in لَهُم but not in لَهْوٌ. The signs that were typed,
  /// and the seat of a hamza (أَن, إِن), are compared with the word's own.
  ///
  /// The shares are chosen so that of the words of the Quran, typed one by one,
  /// as many as possible find their own word first. With [loose] hamza and alif
  /// are one letter, as in [withoutHamza].
  static double likelihood(Lemma lemma, String typed, {bool loose = false}) {
    if (_writtenSo[typed.trim()] == lemma.key) return _certain;
    final letters = _letters(typed, loose: loose);
    final marked = _mark.hasMatch(typed);
    // What is not found is an irregular form: a broken plural, most often.
    var likely = lemma.count * (lemma.pos == 'N' ? 0.05 : lemma.isVerb ? 0.02 : 0.01);
    var found = false;
    final stems = (loose ? _looseStems : _stems)[lemma] ??= _stemsOf(lemma, loose: loose);
    for (final stem in stems) {
      for (var at = 0; at < letters.length; at++) {
        final match = _match(lemma, stem, letters, at, marked: marked);
        if (match == null) continue;
        // أَبْصار is not a question and بَصَر.
        if (match.agrees == false && at > 0 && letters.first.folded == 0x0621) continue;
        if (!_isBefore(lemma, letters, at, marked: marked)) continue;
        final isAttached = at > 0 && !_joined.hasMatch(_text(letters.take(at)));
        if (stem.places < lemma.count && (isAttached || match.end < letters.length)) continue;
        if (match.agrees != false && !_isAfter(lemma, stem, letters, match.end, marked: marked)) {
          continue;
        }
        final whole = at == 0 && match.end == letters.length;
        final isQuestion = at > 0 &&
            (letters.first.folded == 0x0621 ||
                loose && letters.first.isAlif && letters[1].folded != 0x0644);
        final isDefinite = at == 2 && match.end == letters.length && letters.first.isAlif;
        final own = switch (match.agrees) {
              true => whole ? 20.0 : 8.0,
              null when whole => 5.0,
              null when isDefinite => 4.0,
              // لَمّا is more than لِ and ما.
              null => isAttached && !isQuestion && !lemma.isVerb && !_hasTanween(lemma) ? 0.3 : 1.0,
              false => lemma.isVerb ? 0.005 : 0.01,
            } *
            (whole && match.isIdentical ? 4 : whole && match.isComplete ? 3 : 1) *
            stem.places *
            // A question is rarer than a word that begins with أ.
            (isQuestion ? (match.agrees == true ? 0.03 : 0.1) : 1) *
            (match.isLoose ? 0.05 : 1) *
            // The alif of a dual, or of a tanween that was not typed, is rare.
            (match.end == letters.length - 1 && letters.last.isAlif ? 0.22 : 1);
        likely = found ? math.max(likely, own) : own;
        found = true;
      }
    }
    return marked && _isAgainst(lemma, letters) ? likely * 0.01 : likely;
  }

  /// Spellings that stand for one word, whatever [likelihood] would estimate,
  /// with the [Lemma.key] of that word: of the words the mushaf writes with these
  /// letters it has the most places. Only for what no rule gets right, and only
  /// typed exactly so.
  static const _writtenSo = <String, String>{
    // "Those of", the plural of ذُو, 12 places with وَأُولِى; أَوْلَى "nearer" 11.
    'أولى': 'ذُو|',
    // The mushaf writes this hamza on a waw and leaves the long a unwritten.
    'جزؤا': 'جَزاء|جزي',
    // عَمَّ "about what", once; the paternal uncle is never written so.
    'عم': 'عَن|',
    // صَفًّا, with the alif of its tanween; the hill has its article.
    'صفا': 'صَفّ|صفف',
    // غِلًّا; the verb of this root is only تَغْلُوا۟.
    'غلا': 'غِلّ|غلل',
    // ما and the لِ of the next word, written as one (18:49, 25:7).
    'مَالِ': 'ما|',
    // أَمْرِى "my affair" (8 places) and أُمِرُوٓا۟ "they were commanded" (3), typed without
    // the hamza. ٱمْرِئٍ "a man" has its seat (5 places), and ٱمْرُؤٌا۟ is 1.
    'امري': 'أَمْر|أمر',
    'امرى': 'أَمْر|أمر',
    'امروا': 'أَمَرَ|أمر',
  };

  /// More than any estimate of [likelihood].
  static const double _certain = 1e9;

  /// Spellings with their signs, pause signs left out, that the data files under
  /// another word of the root than the estimate names. Each with the [Lemma.key]
  /// it is filed under; the places stand after it. This changes which word a row
  /// names and nothing in the order.
  static const _namedSo = <String, String>{
    'يُورَثُ': 'وَرِثَ|ورث', // 4:12
    'لَـَٔاتِيَنَّهُم': 'أَتَى|أتي', // 7:17
    'وَلِـِّۧىَ': 'وَلِيّ|ولي', // 7:196
    'يُرْضُوهُ': 'يُرْضُ|رضو', // 9:62
    'أَحَقٌّ': 'حَقّ|حقق', // 10:53
    'سُوَرٍۢ': 'سُورَة|سور', // 11:13
    'ءَاتِيهِمْ': 'آتِي|أتي', // 11:76
    'بِعِبَادَةِ': 'عِبادَت|عبد', // 18:110
    'ءَاتِى': 'آتِي|أتي', // 19:93
    'ءَاتِيهِ': 'آتِي|أتي', // 19:95
    'ءَاتِيكُم': 'أَتَى|أتي', // 20:10, 27:7 …
    'ءَاتِيكَ': 'أَتَى|أتي', // 27:39, 27:40
    'تَمَنَّوْا۟': 'يَتَمَنَّ|مني', // 28:82
    'ظِلَـٰلٍ': 'ظِلّ|ظلل', // 36:56
    'يُعْرَضُ': 'عَرَضَ|عرض', // 46:20, 46:34
    'تَمَنَّىٰ': 'يَتَمَنَّ|مني', // 53:24
    'تَدَٰرَكَهُۥ': 'ادّارَكَ|درك', // 68:49
    'يُدْخَلَ': 'أُدْخِلَ|دخل', // 70:38
    'ظِلَـٰلٍۢ': 'ظِلّ|ظلل', // 77:41
  };

  static final _pause = RegExp('[\\s\u06D6-\u06DC]');
  static final _sign = RegExp('[\u064B-\u0652]');

  /// Whether Arabic [typed], with vowel signs, is letter for letter a word of the
  /// Quran that is known to be [lemma]: by [_namedSo], or else by [words], some
  /// words of the Quran that are [lemma].
  static bool isWrittenSo(Lemma lemma, String typed, Iterable<String?> words) {
    if (!_sign.hasMatch(typed)) return false;
    final written = typed.replaceAll(_pause, '');
    final named = _namedSo[written];
    return named != null
        ? named == lemma.key
        : words.any((word) => word?.replaceAll(_pause, '') == written);
  }

  @visibleForTesting
  static Map<String, String> get spellingsNamedSo => _namedSo;

  @visibleForTesting
  static Map<String, String> get spellingsWrittenSo => _writtenSo;

  static final Expando<List<_Stem>> _stems = Expando();
  static final Expando<List<_Stem>> _looseStems = Expando();

  static List<_Stem> _stemsOf(Lemma lemma, {required bool loose}) {
    List<_Letter> own(String text) {
      final letters = _letters(text, loose: loose);
      // Before a long a no sign is written: قالَ.
      for (final (i, letter) in letters.skip(1).indexed) {
        if (letter.isAlif && letters[i].vowel == 0) letters[i].vowel = 1;
      }
      return letters;
    }

    _Stem stem(List<_Letter> letters, _Tense tense) =>
        (letters: letters, tense: tense, places: lemma.count);

    final shown = own(lemma.text);
    final imperfect = own(lemma.imperfect);
    return [
      if (!lemma.isVerb)
        stem(shown, _Tense.none)
      else if (lemma.textTags.startsWith('IMPF'))
        stem(shown, _Tense.imperfect)
      else
        stem(shown, _Tense.perfect),
      if (lemma.isVerb && lemma.isCitation) ...[
        stem(_passive(shown, imperfect: false), _Tense.perfect),
        if (imperfect.isEmpty) stem(_imperfect(shown, lemma.form), _Tense.imperfect),
      ],
      if (imperfect.isNotEmpty) ...[
        stem(imperfect, _Tense.imperfect),
        stem(_passive(imperfect, imperfect: true), _Tense.imperfect),
      ],
      if (lemma.imperative.isNotEmpty) stem(own(lemma.imperative), _Tense.command),
      for (final other in _otherStems[lemma.key]?.split(' ') ?? const <String>[])
        if (other.split('=') case [final text, ...final places])
          (
            letters: own(text),
            tense: _Tense.none,
            places: places.isEmpty ? lemma.count : int.parse(places.first),
          ),
    ];
  }

  /// The imperfect of a verb that the dictionary shows without one: يعدو for
  /// عَدَا. Its vowels are not certain and left out.
  static List<_Letter> _imperfect(List<_Letter> perfect, int form) => [
        _Letter(0x064A),
        for (final letter in perfect.skip(perfect.first.isAlif || form == 4 ? 1 : 0))
          letter.withVowel(0),
      ];

  /// كُتِبَ for كَتَبَ, قِيلَ for قالَ, يُكْتَبُ for يَكْتُبُ.
  static List<_Letter> _passive(List<_Letter> active, {required bool imperfect}) {
    final last = active.length - 1;
    final isHollow = last > 0 && active[last - 1].isWeak && active[last - 1].vowel == 0;
    final middle = isHollow ? last - 2 : last - 1;
    return [
      for (final (i, letter) in active.indexed)
        if (letter.isAlif && i > 0 && i < middle && !imperfect)
          _Letter(0x0648) // قُوتِلَ
        else if (i == last && i > 0 || letter.vowel == 4 || (letter.vowel == 0 && !letter.doubled))
          letter
        else if (i == middle && (i > 0 || isHollow))
          letter.withVowel(imperfect ? 1 : 3)
        else if (i == 0 || !imperfect)
          letter.withVowel(2)
        else
          letter,
    ];
  }

  /// Whether the end of [typed] says that it is no form of [lemma]: tanween,
  /// which only nouns have.
  static bool _isAgainst(Lemma lemma, List<_Letter> typed) {
    if (typed.isEmpty) return false;
    final last = typed.last;
    return last.tanween && !_hasTanween(lemma) && !lemma.text.contains('\u064B');
  }

  static bool _hasTanween(Lemma lemma) =>
      lemma.pos == 'N' && !const {'PRON', 'DEM', 'REL'}.contains(lemma.kind);

  /// Where in [typed] the [stem] ends that begins at [from], and whether it is
  /// written like there, or null if nothing tells. Null if it is not there.
  static ({int end, bool? agrees, bool isLoose, bool isIdentical, bool isComplete})? _match(
    Lemma lemma,
    _Stem stem,
    List<_Letter> typed,
    int from, {
    required bool marked,
  }) {
    final own = stem.letters;
    final last = own.length - 1;
    // A weak letter at the end of a verb or noun, or in the middle of a verb,
    // changes and is dropped: هَدَى, يَهْدُونَ; قالَ, قُلْ.
    bool changes(int i) =>
        own[i].isWeak &&
        !own[i].doubled &&
        own[i].vowel <= (i == last ? 1 : 0) &&
        own.length > 2 &&
        lemma.pos != 'P' &&
        (i == last || i == last - 1 && lemma.isVerb);
    var agrees = false;
    var differs = false;
    var isLoose = false;
    var isIdentical = false;
    // Letter for letter the word itself, whatever its last vowel: ذِكْرَى is not ذِكْر and
    // ى. Not one of two letters: عَمَّ is more often "about what" than "uncle".
    var isComplete = marked && from == 0 && last > 1 && typed.length == own.length;
    final isImperfect = stem.tense == _Tense.imperfect;
    var i = 0;
    var j = from;
    while (i <= last) {
      final letter = own[i];
      final it = j < typed.length ? typed[j] : null;
      final isSame = it != null && letter.folded == it.folded;
      final isLike = it != null &&
          (letter.isTa && it.folded == 0x062A ||
              it.soundsA && letter.isWeak ||
              isImperfect && i == 0 && _ofImperfect.contains(it.folded) ||
              it.isWeak &&
                  !it.doubled &&
                  it.vowel != 1 &&
                  changes(i) &&
                  // Not the diphthong of قَوْل.
                  !(i < last && it.vowel == 4 && typed[j - 1].vowel == 1));
      isComplete &= isSame && letter.doubled == it.doubled && (i == last || letter.vowel == it.vowel);
      if (isSame || isLike) {
        if (letter.seat != 0 && it.seat != 0 && !(isImperfect && i == 0)) {
          letter.seat == it.seat ? agrees = true : differs = true;
        }
        if (it.isTa && !letter.isTa) differs = true;
        // عِبادَه is no way to write عِبادَة, but عباده can be.
        if (letter.isTa && it.folded == 0x0647 && !it.isTa) {
          marked ? differs = true : isLoose = true;
        }
        if (marked) {
          final isDoubledToo = i > 0
              ? letter.doubled == it.doubled
              : !it.doubled || from == 0 || _afterLam(typed, from);
          if (!isDoubledToo) {
            final next = j + 1 < typed.length ? typed[j + 1] : null;
            if (i == last && letter.doubled && next?.folded == it.folded) {
              j++; // رَدَّ in رَدَدْنا
            } else if (i == last && it.doubled && _joinsNext(it.folded, next)) {
              // The word and the pronoun share it: مِنَّا, إِلَىَّ.
            } else {
              differs = true;
            }
          } else if (i > 0 && letter.doubled) {
            agrees = true;
          }
          if (letter.tanween && it.tanween) {
            agrees = isIdentical = true;
          } else if (it.tanween) {
            // Only nouns have it, and "now" and "with" no more than -an.
            if (!_hasTanween(lemma)) differs = true;
            if ((lemma.kind == 'T' || lemma.kind == 'LOC') && it.vowel != 1) differs = true;
            // مُفْتَرًى, عُقْبًا are not مُفْتَرِي, عُقْبَى.
            if (i < last && !own[i + 1].isAlif) differs = true;
          }
          // "He" of the past ends in a: أَضَلُّ is no verb.
          if (stem.tense == _Tense.perfect &&
              i == last &&
              own.first.folded != 0x062A && // تَنَزَّلُ is تَتَنَزَّلُ
              (it.vowel == 3 || it.vowel == 2 && j == typed.length - 1)) {
            differs = true;
          }
          if (i == last && letter.vowel != 0) {
            isIdentical = letter.vowel == it.vowel && letter.tanween == it.tanween;
          }
          // Only the verbs and particles end without a vowel: نَعَمْ is "yes".
          if (i == last && it.vowel == 4 && j == typed.length - 1 && lemma.kind == 'N') {
            differs = true;
          }
          if (letter.tanween && !it.tanween && it.isSigned && lemma.pos != 'N') differs = true;
          // Before a weak letter that has changed the vowel is another too.
          final isFree = i < last &&
              changes(i + 1) &&
              (j + 1 >= typed.length || typed[j + 1].folded != own[i + 1].folded);
          if (i < last && !isFree && letter.vowel != 0 && it.vowel != 0 && !letter.isTa) {
            if (letter.vowel == it.vowel) {
              agrees = true;
            } else if (!_isPluralInAt(own, typed, i, j)) {
              differs = true;
            }
          }
        }
        i++;
        j++;
      } else if (it != null && it.isAlif && j > from) {
        // A long a that the word does not have, but for that of a plural: آيات.
        if (!(i == last && letter.isTa)) differs = true;
        j++;
      } else if (letter.isAlif && i > 0) {
        // One that is not written: رحمن.
        if (!changes(i)) {
          marked ? differs = true : isLoose = true;
        } else if (i == last && lemma.kind != 'N' && typed[j - 1].tanween) {
          differs = true; // إِذًا is not إِذا
        }
        i++;
      } else if (changes(i)) {
        i++;
      } else {
        return null;
      }
    }
    if (marked && own.length == 1) {
      final vowel = _ofParticle[own.first.folded];
      if (typed[from].vowel != 0 && vowel != null) {
        typed[from].vowel == vowel ? agrees = true : differs = true;
      } else {
        agrees = true;
      }
    }
    return (
      end: j,
      agrees: differs ? false : agrees ? true : null,
      isLoose: isLoose,
      isIdentical: isIdentical,
      isComplete: isComplete,
    );
  }

  /// Whether the letters at [i] and [j] are those of ظُلْمَة and ظُلُمات.
  static bool _isPluralInAt(List<_Letter> own, List<_Letter> typed, int i, int j) =>
      own.length == 4 &&
      own.last.isTa &&
      i == 1 &&
      own[i].vowel == 4 &&
      j + 2 < typed.length &&
      typed[j + 2].isAlif;

  /// Whether [folded] at the end of a word is one with the pronoun after it.
  static bool _joinsNext(int folded, _Letter? next) => switch (folded) {
        0x0646 => next != null && next.isWeak, // نا, نِي
        0x064A || 0x062A => true, // the ي of "me"; تُ
        _ => false,
      };

  /// ي, ت, ن, ء
  static const _ofImperfect = {0x064A, 0x062A, 0x0646, 0x0621};

  /// The vowel of the particles of one letter that always have the same.
  static const _ofParticle = {0x0628: 3, 0x0648: 1, 0x0641: 1, 0x0643: 1, 0x0633: 1};

  /// Whether a doubled letter at [at] is that of ٱلشَّمْس.
  static bool _afterLam(List<_Letter> typed, int at) =>
      at > 0 && typed[at - 1].folded == 0x0644 && typed[at - 1].vowel == 0;

  static final _beforeNoun = RegExp('^[ءا]?[وف]?[ءا]?(يا?|ها?|ل)?[بكلت]?(ال|ل)?\$');
  static final _beforeVerb = RegExp('^[ءا]?[وف]?[لس]?\$');

  /// Whether the letters of [typed] before [at] can stand before [lemma].
  static bool _isBefore(Lemma lemma, List<_Letter> typed, int at, {required bool marked}) {
    if (at == 0) return true;
    final before = typed.take(at);
    if (!(lemma.isVerb ? _beforeVerb : _beforeNoun).hasMatch(_text(before))) return false;
    return !marked || before.every((letter) => switch (letter.folded) {
          0x0628 => letter.vowel == 3 || letter.vowel == 0,
          0x0644 || 0x0627 => true,
          _ => letter.vowel <= 1,
        });
  }

  static const _pronoun = '(ه|ها|هما|هم|همو|هن|ك|كما|كم|كمو|كن|ي|ني|نا)';
  static final _afterNoun = RegExp('^(ا|ت|ه|ات|تا|تان|تين|ون|ين|ان|ن|و|وا|ي)?$_pronoun?(ه)?\$');
  static final _afterVerb = RegExp(
      '^(ت|نا|وا|و|ون|ا|ان|ن|نن|تم|تما|تن|تمو|ين|ي|تا|نا)?(ن|نا)?$_pronoun?$_pronoun?\$');
  static final _afterParticle = RegExp('^$_pronoun?(ما|ه)?\$');
  static final _afterAnd = RegExp('^(ه[ويم]|هما|هن|[ءا]نا|[ءا]نت|[ءا]نتم|نحن)\$');

  /// Whether the letters of [typed] from [at] can stand after [lemma].
  static bool _isAfter(
    Lemma lemma,
    _Stem stem,
    List<_Letter> typed,
    int at, {
    required bool marked,
  }) {
    if (at == typed.length) return true;
    final after = typed.skip(at);
    final pattern = switch (lemma.pos) {
      'V' => _afterVerb,
      'N' => _afterNoun,
      _ when lemma.key == 'و|' || lemma.key == 'ف|' => _afterAnd,
      // نا is one with the nun: إِنَّا.
      _ when typed[at - 1].folded == 0x0646 && at == typed.length - 1 && typed[at].isAlif => null,
      _ => _afterParticle,
    };
    if (pattern != null && !pattern.hasMatch(_text(after))) return false;
    if (!marked) return true;
    if (pattern == _afterAnd && typed[at].folded == 0x0621 && typed[at + 1].doubled) return false;
    for (var i = at; i < typed.length; i++) {
      final letter = typed[i];
      final next = i + 1 < typed.length ? typed[i + 1].folded : 0;
      final isRight = switch (letter.folded) {
        // هَا, هُمْ, هِمْ, هُوَ; the ه of حِسَابِيَهْ
        0x0647 => next == 0x0627
            ? letter.vowel <= 1
            : letter.vowel != 1 && (letter.vowel != 4 || next == 0),
        // كُمْ, but كَ, كِ
        0x0643 => next == 0x0645 || next == 0x0646
            ? letter.vowel == 2 || letter.vowel == 0
            : letter.vowel != 4 && letter.vowel != 2,
        // Not the end of أَبَى, وَلِىُّ.
        0x064A when i == typed.length - 1 && lemma.pos != 'V' =>
          !letter.soundsA &&
              letter.vowel != 2 &&
              !(letter.doubled && letter.vowel == 3) &&
              !letter.tanween,
        // The و of رَمَوْا۟, but not of حَلُّوا۟.
        0x0648 when i == at && letter.vowel == 4 => !lemma.isVerb || stem.letters.last.isWeak,
        _ => true,
      };
      if (!isRight) return false;
    }
    return !typed.last.tanween || lemma.pos == 'N';
  }

  static String _text(Iterable<_Letter> letters) =>
      String.fromCharCodes(letters.map((letter) => letter.folded));

  /// The letters of [text] as [foldArabic] has them, with their signs. A small
  /// alif is a letter too, and the alif that only carries a tanween is none.
  static List<_Letter> _letters(String text, {required bool loose}) {
    final out = <_Letter>[];
    for (final unit in text.codeUnits) {
      final last = out.isEmpty ? null : out.last;
      final vowel = _vowels[unit];
      if (vowel != null) {
        last?.vowel = vowel;
        last?.tanween = unit <= 0x064D;
      } else if (unit == 0x0651) {
        last?.doubled = true;
      } else if (unit == 0x0670) {
        if (last == null) continue;
        if (last.isWeak && !last.isSigned) {
          last.soundsA = true;
        } else {
          out.add(_Letter(0x0627));
        }
      } else if (unit == 0x0627 && last != null && last.tanween && last.vowel == 1) {
        continue;
      } else {
        final folded = _folded[unit] ??= foldArabic(String.fromCharCode(unit));
        final letters = loose ? withoutHamza(folded) : folded;
        if (loose && letters == 'ا' && last != null && last.isAlif) continue;
        for (final letter in letters.codeUnits) {
          out.add(_Letter(
            letter,
            seat: unit == 0x0623 || unit == 0x0625 ? unit : 0,
            isTa: unit == 0x0629 || unit == 0x06C3,
          ));
        }
      }
    }
    return out;
  }

  static final Map<int, String> _folded = {};

  /// Fatha, damma, kasra, each also with nun, and sukun.
  static const _vowels = {
    0x064E: 1, 0x064B: 1, 0x064F: 2, 0x064C: 2, 0x0650: 3, 0x064D: 3, 0x0652: 4, 0x06E1: 4, //
  };

  /// Stems of a word that are none of the forms the dictionary shows, by its
  /// [Lemma.key], and how many places have them if not all could: where two
  /// words are written as one, and irregular plurals.
  static const _otherStems = <String, String>{
    'أَن|': 'أَلَّا=35',
    'أَم|': 'أَمَّن=11',
    'لَم|': 'أَلَمْ=78',
    'عَن|': 'عَمَّ=1',
    'ذُو|': 'ذا ذِي',
    'اسْم|سمو': 'بِسْم=3',
    'لا|': 'لِئَلَّا=3',
    'يَد|يدي': 'أَيْدٍ أَيْدِي',
    'آخَر|أخر': 'أُخَر',
    'آزَر|': 'آزَرَ=2',
    'نِساء|نسو': 'نِسْوَة',
    'مَرِيض|مرض': 'مَرْضَى',
    'عَبْد|عبد': 'عِباد',
    'نَعَم|نعم': 'أَنْعام',
    'تَذَكَّرَ|ذكر': 'يَذَّكَّرُ=3',
    'عُلْيا|علو': 'العُلَى=2',
    // The plurals and duals that had an entry of their own (tool/twins.py).
    'صاحِب|صحب': 'أَصْحاب',
    'رَجُل|رجل': 'رِجال',
    'أَب|أبو': 'آباء',
    'سَنَة|سنو': 'سِنِين',
    'ابْن|بني': 'بَنُون بَنُوا=1',
    'عَظْم|عظم': 'عِظام',
    'حَجَر|حجر': 'حِجارَة',
    'كافِرَة|كفر': 'كَوافِر',
    'حاكِم|حكم': 'حُكّام',
    'فاجِر|فجر': 'فُجّار',
    'زارِع|زرع': 'زُرّاع',
    'كَبِير|كبر': 'كُبَراء',
    'عَصا|عصو': 'عِصِيّ',
    'هَواء|هوي': 'أَهْواء',
    'مَوْلَى|ولي': 'مَوالِي',
    'نَذْر|نذر': 'نُذُور',
    'دائِرَة|دور': 'دَوائِر',
    'خَبَر|خبر': 'أَخْبار',
    'فَتَى|فتي': 'فِتْيَة فَتَيان',
    'أُنثَى|أنث': 'أُنثَيَيْن',
    'أَوْلَى|ولي': 'أَوْلَيان',
    'خازِن|خزن': 'خَزَنَة',
    'راعي|رعي': 'رِعاء',
    'مِحْراب|حرب': 'مَحارِيب',
    'فا|فوه': 'أَفْواه',
    'أَعْلَى|علو': 'أَعْلَوْن',
    'حَمْل|حمل': 'أَحْمال',
    'مَعِيشَة|عيش': 'مَعايِش',
    'شِمال|شمل': 'شَمائِل',
    'مَدِينَة|مدن': 'مَدائِن',
    'جِدار|جدر': 'جُدُر',
    'جارِيَة|جري': 'جَوارٍ',
    'ناصِيَة|نصي': 'نَواصِي',
    'شِهاب|شهب': 'شُهُب',
    'حُقُب|حقب': 'أَحْقاب',
    'فاكِهَة|فكه': 'فَواكِه',
    'صافَّة|صفف': 'صَوافّ',
    'أَخ|أخو': 'إِخْوَة',
    'واد|ودي': 'أَوْدِيَة',
    'أَخْضَر|خضر': 'خُضْر',
    'أَسْوَد|سود': 'سُود',
    'صَفْراء|صفر': 'صُفْر',
    'أَلَدّ|لدد': 'لُدّ',
    'ذَلُول|ذلل': 'ذُلُل',
    'سَرِيع|سرع': 'سِراع',
    'ضَعِيف|ضعف': 'ضِعاف',
    'غَيْب|غيب': 'غُيُوب',
    'فَرْد|فرد': 'فُرادَى',
  };

  @visibleForTesting
  static Iterable<String> get keysOfOtherStems => _otherStems.keys;

  /// The English [typed] without words like "to" and "he", unless there are no
  /// others.
  static List<String> tellingWords(List<String> typed, SearchIndex index) {
    final telling = [
      for (final w in typed)
        if (!index.functionWords.contains(w)) w,
    ];
    return telling.isEmpty ? typed : telling;
  }

  static final _our = RegExp('(?<=[a-z]{3})our(?=(s|ed|ing|able|ably|ful|er|ers|ite|ites)?\$)');
  static final _ise = RegExp('(?<=[a-z]{3})is(?=(e|es|ed|ing)\$)');
  static final _double = RegExp('(?<=[a-z]{2}[eo])ll(?=(ed|ing|er|ers)\$)');

  /// British spellings as the glosses have them: colour, judgement, recognise,
  /// travelled. Not "four", "hour". What becomes no word ("rizing") finds
  /// nothing.
  static String americanSpelling(String word) => word
      .replaceFirst(_our, 'or')
      .replaceFirst('dgement', 'dgment')
      .replaceFirst(_ise, 'iz')
      .replaceFirst(_double, 'l');

  /// Whether the last of the English [words] may be the start of a longer one
  /// at once: "in" is not the start of "invoke", unless nothing else is meant.
  static bool mayBeStart(List<String> words) => words.isNotEmpty && words.last.length > 2;

  /// Where [word] stands in [meanings], one of [SearchIndex.meanings], or -1:
  /// as a whole word, or with [starts] at the start of one.
  static int meaningAt(String meanings, String word, {required bool starts}) {
    var at = meanings.indexOf(' $word');
    while (!starts && at >= 0 && !_endsWord(meanings, at + 1 + word.length)) {
      at = meanings.indexOf(' $word', at + 1);
    }
    return at;
  }

  /// "believe=242 " or "decree "
  static bool _endsWord(String text, int at) {
    final unit = text.codeUnitAt(at);
    return unit == 0x20 || unit == 0x3D;
  }
}

// ----------------------------------------------------- other forms of a word

/// Forms of one English word that do not begin alike, as in
/// tool/search_index.py, and "news", which is not many of "new".
final Map<String, String> _irregular = {
  for (final group in _irregularForms.split(RegExp('[;\n]')))
    if (group.trim().split(' ') case final forms when forms.first.isNotEmpty)
      for (final form in forms) form: forms.first,
};

const _irregularForms = '''
know knew known; say said; give gave given; take took taken; bring brought; come came
go went gone; see saw seen; make made; send sent; hold held; find found; leave left
forget forgot forgotten; forgive forgave forgiven; forbid forbade forbidden; hide hid hidden
speak spoke spoken; break broke broken; choose chose chosen; steal stole stolen; swear swore sworn
throw threw thrown; grow grew grown; write wrote written; ride rode; rise rose risen
drive drove driven; fall fell fallen; eat ate eaten; drink drank drunk; begin began begun
sink sank sunk; drown drowned; bear bore borne born; tear tore torn; wear wore worn
think thought; seek sought; buy bought; fight fought; teach taught; catch caught
spend spent; lend lent; build built; bend bent; keep kept; sleep slept; feel felt; deal dealt
mean meant; lose lost; meet met; lead led; feed fed; flee fled; hear heard; tell told; sell sold
stand stood; understand understood; win won; strike struck; slay slew slain; die died death dead
life live lives living lived; man men; woman women; child children; wife wives; foot feet; tooth teeth
be is are am was were been being; do does did done doing; sit sat; become became
overcome overcame; befall befell befallen; beget begot begotten; bind bound; blow blew blown
cleave clove cloven; cling clung; dig dug; draw drew drawn; dwell dwelt; forsake forsook forsaken
hang hung; overtake overtook overtaken; pay paid; run ran; shake shook shaken; strive strove striven
swim swam; tread trod trodden; uphold upheld; weep wept; withdraw withdrew withdrawn
withhold withheld; news; believe belief believer; disbelieve disbelief disbeliever; prostrate prostration
''';

final _es = RegExp(r'(ss|x|ch|sh)es$');
final _twice = RegExp(r'([^ls])\1$');
final _silent = RegExp(r'e+$');
final _ending = RegExp(r'(ness|ly)$');

/// The same for the usual forms of an English word: spend, spends, spending,
/// spent. Rough, and the same as `stem` in tool/search_index.py.
String englishStem(String word) {
  final known = _irregular[word];
  if (known != null) return known;
  var w = word;
  String without(int letters) => w.substring(0, w.length - letters);
  if (w.length > 4 && (w.endsWith('ies') || w.endsWith('ied'))) {
    w = '${without(3)}y';
  } else if (w.length > 5 && w.endsWith('ing')) {
    w = without(3);
  } else if (w.length > 4 && w.endsWith('ed')) {
    w = without(2);
  } else if (_es.hasMatch(w)) {
    w = without(2);
  } else if (w.length > 3 && w.endsWith('s') && !w.endsWith('ss')) {
    w = without(1);
  }
  if (w.length > 3 && _twice.hasMatch(w)) w = without(1);
  if (w.length > 3) w = w.replaceFirst(_silent, '');
  return _irregular[w] ?? _irregular['${w}e'] ?? w;
}

final _inflection = RegExp(r'(s|ed|ing)$');

/// Whether [word] is another form than that of [englishStem] by an ending:
/// "opens", "opened", "opening", not "open" or "glass", and not "was" or
/// "lives", which are forms of another word ([_irregular]).
bool _isInflected(String word) =>
    _inflection.hasMatch(word) && _irregular[word] == null && englishStem(word) != word;

// --------------------------------------- words people type, and their answers

/// Fewer letters than this are not the start of a word of [_table].
const _fewToBegin = 4;

bool _isKey(String target) => target.contains('|');

/// What people type that the glosses put in other words, and what it is looked
/// for as well: a dictionary word by its [Lemma.key], or an English word of the
/// glosses in any of its forms. Every pair is a real translation, because the
/// result says so: "a town, also “village”". What is no word of the Quran
/// (widow, wudu, tawhid) is not here. "Woman" and "go" are here because the
/// glosses have them more often for another word: "believing woman", "go
/// astray".
const _answers = <String, List<String>>{
  // English.
  'mosque': ['مَسْجِد|سجد'],
  'alms almsgiving': ['صَدَقَة|صدق', 'زَكاة|زكو'],
  'clothes': ['ثِياب|ثوب', 'لِباس|لبس', 'كِسْوَت|كسو'],
  'village': ['قَرْيَة|قري'],
  'lead': ['هَدَى|هدي', 'هاد|هدي'],
  'turn': ['تَوَلَّى|ولي', 'انقَلَبَ|قلب', 'أَعْرَضَ|عرض'],
  'good': ['خَيْر|خير', 'حَسَن|حسن', 'صالِح|صلح', 'طَيِّب|طيب'],
  'elder': ['شَيْخ|شيخ'],
  'butterfly': ['فَراش|فرش'],
  'wedding': ['نِكاح|نكح'],
  'suspicion suspect': ['ظَنّ|ظنن'],
  'useful': ['benefit'],
  'whole': ['كُلّ|كلل', 'كافَّة|كفف'],
  'country': ['بَلَد|بلد', 'بَلْدَة|بلد'],
  'homeland': ['بَلَد|بلد'],
  'boat': ['فُلْك|فلك', 'سَفِينَة|سفن', 'جارِيَة|جري'],
  'savior': ['مُنَجُّو|نجو', 'عاصِم|عصم', 'صَرِيخ|صرخ'],
  'whale': ['حُوت|حوت'],
  'pig': ['خِنزِير|خنزر'],
  'monkey': ['قِرَدَة|قرد'],
  'raven': ['غُراب|غرب'],
  'gnat': ['بَعُوضَة|بعض'],
  'begin beginning': ['بَدَأَ|بدأ', 'يُبْدِئُ|بدأ', 'طَفِقَ|طفق'],
  'start': ['بَدَأَ|بدأ', 'طَفِقَ|طفق'],
  'go': ['ذَهَبَ|ذهب'],
  'apostle': ['رَسُول|رسل'],
  'infidel unbeliever': ['كافِر|كفر'],
  'idolater': ['مُشْرِك|شرك'],
  'demon': ['شَيْطان|شطن'],
  'miracle': ['آيَة|أيي'],
  'sorcerer': ['ساحِر|سحر', 'سَحّار|سحر'],
  'sorcery': ['سِحْر|سحر'],
  'orchard': ['حَدائِق|حدق', 'جَنَّة|جنن'],
  'ocean': ['بَحْر|بحر', 'يَمّ|يمم'],
  'sunset': ['غُرُوب|غرب'],
  'destiny': ['قَدَر|قدر'],
  'worldly': ['دُنْيا|دنو'],
  'beggar': ['سائِل|سأل'],
  'woman': ['امْرَأَت|مرأ'],
  'baby': ['طِفْل|طفل', 'صَبِيّ|صبو'],
  'mute': ['أَبْكَم|بكم'],
  'illness': ['مَرَض|مرض'],
  'stomach': ['بَطْن|بطن'],
  'pregnancy': ['حَمْل|حمل'],
  'alcohol': ['خَمْر|خمر'],
  'drunk': ['سُكارَى|سكر'],
  'paper': ['قِرْطاس|قرطس'],
  'sad': ['يَحْزُن|حزن'],
  'sadness': ['حَزَن|حزن', 'حُزْن|حزن'],
  'happy': ['سَعِيد|سعد', 'فَرِح|فرح'],
  'joy': ['فَرِحَ|فرح'],
  'honest': ['أَمِين|أمن', 'صادِق|صدق'],
  'careless': ['غافِل|غفل'],
  'manners': ['خُلُق|خلق'],
  'moderation': ['moderate'],
  'silence': ['silent'],
  'sincerity': ['sincere'],
  'strange': ['عَجِيب|عجب', 'عُجاب|عجب', 'عَجَب|عجب'],
  'dirty filthy': ['نَجَس|نجس'],
  'tomb': ['قَبْر|قبر'],
  'property': ['مال|مول'],
  'interest': ['رِبا|ربو'],
  'wages': ['أَجْر|أجر'],
  'testament': ['وَصِيَّة|وصي'],
  'agreement': ['عَهْد|عهد', 'مِيثاق|وثق'],
  'dowry': ['صَدُقَة|صدق'],
  'fornication': ['زِنَى|زني'],
  'robber': ['سارِق|سرق'],
  'cheat': ['defraud'],
  'action': ['عَمَل|عمل'],
  'mischief': ['فَساد|فسد', 'أَفْسَدُ|فسد'],
  'persecution': ['فِتْنَة|فتن'],
  'torture': ['عَذَّبَ|عذب', 'عَذاب|عذب'],
  'damn': ['curse'],
  'retaliation': ['قِصاص|قصص'],
  'vengeance': ['انتِقام|نقم'],
  'famine': ['مَسْغَبَة|سغب', 'مَخْمَصَة|خمص'],
  'struggle': ['جاهَدَ|جهد', 'جِهاد|جهد'],
  'conquest': ['فَتْح|فتح'],
  'win': ['غَلَبُ|غلب', 'فازَ|فوز'],
  'winner': ['فائِز|فوز', 'غالِب|غلب'],
  'prosperous': ['مُفْلِح|فلح'],
  'weapon': ['أَسْلِحَت|سلح'],
  'rule': ['حَكَمَ|حكم'],
  'ruler': ['حاكِم|حكم', 'مَلِك|ملك'],
  'rescue': ['نَجَّى|نجو', 'أَنجَى|نجو', 'أَنقَذَ|نقذ'],
  'preserve': ['حَفِظَ|حفظ', 'حِفْظ|حفظ'],
  'rely reliance': ['تَوَكَّلْ|وكل'],
  'reply': ['اسْتَجابَ|جوب', 'أُجِيبَت|جوب', 'جَواب|جوب'],
  'search': ['ابْتَغَى|بغي', 'تَحَسَّسُ|حسس', 'الْتَمِسُ|لمس'],
  'quick': ['سَرِيع|سرع'],
  'push': ['دَفَعْ|دفع', 'يَدُعُّ|دعع'],
  'pull': ['نَزَعَ|نزع', 'يَجُرُّ|جرر'],
  'tremble': ['shiver'],
  'joke': ['jest'],
  'resemble': ['تَشابَهَ|شبه'],
  'migrate migration': ['emigrate'],
  'ancestor': ['forefathers'],
  'maker': ['خالِق|خلق', 'بارِئ|برأ'],
  'almighty': ['عَزِيز|عزز'],
  'deity': ['إِلٰه|أله'],
  'quarter': ['رُبُع|ربع'],
  'chair': ['كُرْسِيّ|كرس'],
  'stairs': ['مَعارِج|عرج', 'سُلَّم|سلم'],
  'pillow': ['cushions'],
  'dish': ['plates'],
  'sandal': ['shoes'],
  'jewelry jewellery': ['حِلْيَة|حلي', 'حُلِيّ|حلي'],
  'grey': ['gray'],
  'centre': ['center'],
  // Arabic in Latin letters.
  'taqwa': ['تَقْوَى|وقي'],
  'muttaqi muttaqin muttaqun': ['مُتَّقي|وقي'],
  'iman': ['إِيمان|أمن'],
  'mumin muminun muminin': ['مُؤْمِن|أمن'],
  'kufr': ['كُفْر|كفر'],
  'kafir kuffar kafirun': ['كافِر|كفر'],
  'shirk': ['شِرْك|شرك'],
  'mushrik mushrikun': ['مُشْرِك|شرك'],
  'nifaq': ['نِفاق|نفق'],
  'munafiq munafiqun': ['مُنافِق|نفق'],
  'fisq': ['فِسْق|فسق'],
  'fasiq': ['فاسِق|فسق'],
  'zulm': ['ظُلْم|ظلم'],
  'zalim': ['ظالِم|ظلم'],
  'ihsan': ['إِحْسان|حسن'],
  'muhsin': ['مُحْسِن|حسن'],
  'sabr': ['صَبْر|صبر'],
  'shukr': ['شُكْر|شكر', 'شُكُور|شكر'],
  'hamd': ['حَمْد|حمد'],
  'tawakkul': ['تَوَكَّلْ|وكل'],
  'yaqin': ['يَقِين|يقن'],
  'salah salat': ['صَلاة|صلو'],
  'zakat': ['زَكاة|زكو'],
  'sadaqah sadaqa': ['صَدَقَة|صدق'],
  'sawm': ['صَوْم|صوم', 'صِيام|صوم'],
  'siyam': ['صِيام|صوم'],
  'sajdah sajda sujud': ['سُجُود|سجد'],
  'ruku': ['يَرْكَعُ|ركع', 'راكِع|ركع'],
  'qibla qiblah': ['قِبْلَة|قبل'],
  'tawaf': ['circumambulate'],
  'dua': ['دُعاء|دعو'],
  'dhikr zikr': ['ذِكْر|ذكر'],
  'tasbih': ['تَسْبِيح|سبح'],
  'tawbah tawba': ['تَوْبَة|توب'],
  'istighfar': ['اسْتِغْفار|غفر'],
  'jihad': ['جِهاد|جهد'],
  'ummah umma': ['أُمَّة|أمم'],
  'imam': ['إِمام|أمم'],
  'khalifah khalifa caliph': ['خَلِيفَة|خلف'],
  'wali awliya': ['وَلِيّ|ولي'],
  'halal': ['حَلال|حلل'],
  'haram': ['حَرام|حرم'],
  'riba': ['رِبا|ربو'],
  'fitnah fitna': ['فِتْنَة|فتن'],
  'rasul': ['رَسُول|رسل'],
  'nabi': ['نَبِيّ|نبأ'],
  'malak malaika': ['مَلَك|ملك'],
  'shaytan shaitan': ['شَيْطان|شطن'],
  'kitab': ['كِتاب|كتب'],
  'ayah ayat': ['آيَة|أيي'],
  'hadith': ['حَدِيث|حدث'],
  'sunnah sunna': ['سُنَّة|سنن'],
  'wahy': ['وَحْى|وحي'],
  'huda hidayah': ['هُدًى|هدي'],
  'sirat': ['صِراط|صرط'],
  'sabil': ['سَبِيل|سبل'],
  'deen din': ['دِين|دين'],
  'akhirah akhira': ['آخِر|أخر'],
  'dunya': ['دُنْيا|دنو'],
  'qiyamah qiyama': ['قِيامَة|قوم'],
  'barzakh': ['بَرْزَخ|برزخ'],
  'jannah janna': ['جَنَّة|جنن'],
  'jahannam': ['جَهَنَّم|'],
  'naar nar': ['نار|نور'],
  'houri houris': ['حُور|حور'],
  'qadar': ['قَدَر|قدر'],
  'qadr': ['قَدْر|قدر'],
  'ghayb': ['غَيْب|غيب'],
  'rabb': ['رَبّ|ربب'],
  'ilah': ['إِلٰه|أله'],
  'rahmah rahma': ['رَحْمَة|رحم'],
  'barakah baraka': ['بَرَكَة|برك'],
  'rizq': ['رِزْق|رزق'],
  'nafs': ['نَفْس|نفس'],
  'ruh': ['رُوح|روح'],
  'qalb': ['قَلْب|قلب'],
  'ilm': ['عِلْم|علم'],
  'nur': ['نُور|نور'],
  'haqq': ['حَقّ|حقق'],
  'batil': ['باطِل|بطل'],
  'amal': ['عَمَل|عمل'],
  'salih': ['صالِح|صلح'],
  'ajr': ['أَجْر|أجر'],
  'thawab': ['ثَواب|ثوب'],
  'adhab azab': ['عَذاب|عذب'],
  'hisab': ['حِساب|حسب'],
  'mizan': ['مِيزان|وزن'],
  'adl': ['عَدْل|عدل'],
  'amanah': ['أَمانَة|أمن'],
  'hudud': ['حُدُود|حدد'],
  'qisas': ['قِصاص|قصص'],
  'kaffarah kaffara': ['كَفّارَة|كفر'],
  'jizya': ['جِزْيَة|جزي'],
  'hijab': ['حِجاب|حجب'],
  'sakinah sakina': ['سَكِينَة|سكن'],
  'sihr': ['سِحْر|سحر'],
  'miskin': ['مِسْكِين|سكن'],
  'fajr': ['فَجْر|فجر'],
  'isha': ['عِشاء|عشو'],
  'jumuah jummah jumma': ['جُمُعَة|جمع'],
};

/// The same by the stem of every word.
final Map<String, List<String>> _tableByStem = {
  for (final MapEntry(:key, :value) in _table.entries) englishStem(key): value,
};

/// The word of the table that begins with [typed] and leads to [key].
String _askedAs(String key, String typed) => _table.entries
    .firstWhere((e) => e.key.startsWith(typed) && e.value.contains(key))
    .key;

/// [_answers] with an entry for every word.
final Map<String, List<String>> _table = {
  for (final MapEntry(:key, :value) in _answers.entries)
    for (final word in key.split(' ')) word: value,
};

@visibleForTesting
Map<String, List<String>> get searchTable => _table;
