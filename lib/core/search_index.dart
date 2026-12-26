/// The hidden text the searches of the Dictionary and the Library look through,
/// and the rules they share.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'grammar.dart';
import 'models.dart';

/// For every dictionary word the spellings it has in the Quran and the English
/// words that translate it. Lists are indexed by [Lemma.id].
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
      [for (final l in lemmas) ' ${englishWords(l.gloss).join(' ')} '],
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
    // Another form of the word, only if this one is nowhere: "dogs" for "dog",
    // "gentleness" for "gentle".
    if (targets.isEmpty && !_isMeaning(typed, start: true) && !_isMeaning(spelled, start: true)) {
      words.addAll(
        _byStem[stem] ?? _byStem[englishStem(spelled.replaceFirst(_ending, ''))] ?? const {},
      );
    }
    return TypedEnglish._(
      typed,
      {typed, spelled},
      words,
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
  /// form of it, if it is `plain`: فَتَحَ, "we opened".
  ({String english, int places, bool whole, bool plain})? meaningOf(
    Lemma lemma,
    TypedEnglish typed, {
    required bool starts,
  }) {
    if (typed._keys.contains(lemma.key)) {
      return (english: typed.text, places: lemma.count, whole: true, plain: true);
    }
    final text = _texts[lemma.id] ??= _withGloss(lemma);
    ({String english, int places, bool whole, bool plain}) allForms(String english, String stem) {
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
      );
    }

    for (final word in typed._words) {
      if (SearchRules.meaningAt(text, word, starts: false) >= 0) {
        return allForms(word, englishStem(word));
      }
    }
    if (!starts) return null;
    for (final word in typed._spelled) {
      final at = SearchRules.meaningAt(text, word, starts: true);
      if (at < 0) continue;
      final (english, places) = _wordAt(text, at + 1);
      final stem = englishStem(word);
      return englishStem(english) == stem && _meansJust(lemma, stem)
          ? allForms(english, stem)
          : (english: english, places: places, whole: false, plain: false);
    }
    if (!typed._begun.contains(lemma.key)) return null;
    return (
      english: _askedAs(lemma.key, typed.text),
      places: lemma.count,
      whole: false,
      plain: false,
    );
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
      englishWords(lemma.gloss).where((word) => !functionWords.contains(word)).toSet();

  /// Whether the gloss of [lemma] says nothing but the word with this [stem].
  bool _meansJust(Lemma lemma, String stem) {
    final said = _tellingGloss(lemma);
    return said.isNotEmpty && said.every((word) => englishStem(word) == stem);
  }
}

/// One English word that was typed, and what it is looked for as. See
/// [SearchIndex.read].
class TypedEnglish {
  const TypedEnglish._(this.text, this._spelled, this._words, this._keys, this._begun);

  final String text;

  /// As typed, and in American spelling.
  final Set<String> _spelled;

  /// These and the other words of the meanings that answer it.
  final Set<String> _words;

  /// The [Lemma.key]s that answer it, and those that will when it is typed to
  /// its end.
  final Set<String> _keys;
  final Set<String> _begun;
}

/// One letter of an Arabic word that is compared with its signs.
class _Letter {
  _Letter(this.folded, this.seat);

  final int folded;

  /// أ or إ, or 0 for any other letter.
  final int seat;

  /// One of [SearchRules._vowels], or 0 if none is written.
  int vowel = 0;
  bool doubled = false;

  bool get isSigned => vowel != 0 || doubled;
}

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
  static final _long = 'اوي'.codeUnits;
  static final _neverInRoot = RegExp('[إآٱة\u0670]');

  /// Whether Arabic [typed] can only be a word, not the letters of a root: it
  /// has all its vowel signs, or a letter that no root is written with. A long
  /// vowel has no sign of its own: قِيلَ.
  static bool isWord(String typed) {
    if (_neverInRoot.hasMatch(typed)) return true;
    final letters = _letters(typed, loose: false);
    for (var i = 0; i < letters.length - 1; i++) {
      if (letters[i].isSigned) continue;
      if (i == 0 || !_long.contains(letters[i].folded) || !letters[i - 1].isSigned) return false;
    }
    return letters.length > 1;
  }

  /// How likely it is that [lemma] is meant by [typed], which is one of its
  /// spellings: about the number of its places that are spelled like that.
  ///
  /// The dictionary word itself counts in full, another form of it for much
  /// less: عليهم is one of many forms of عَلَى. The vowel signs that were typed,
  /// and the seat of a hamza (أن, إن), are compared with the dictionary word if
  /// that stands in [typed], as مَن does in وَمَن. The shares are chosen so that
  /// of the 77,399 words of the Quran, typed one by one, as many as possible
  /// find their own word first (99% with their signs, 96% without).
  /// With [loose] hamza and alif are one letter, as in [withoutHamza].
  static double likelihood(Lemma lemma, String typed, {bool loose = false}) {
    final letters = _letters(typed, loose: loose);
    final marked = _mark.hasMatch(typed);
    var whole = false;
    var shortest = 1 << 10;
    bool? agrees;
    for (final own in [lemma.text, lemma.imperfect, lemma.imperative]) {
      if (own.isEmpty) continue;
      final word = _letters(own, loose: loose);
      shortest = math.min(shortest, word.length);
      for (var at = 0; at + word.length <= letters.length; at++) {
        if (!_sameLetters(word, letters, at)) continue;
        whole |= word.length == letters.length;
        final same = _agree(word, letters, at, marked: marked);
        // كُتِبَ is كَتَبَ too.
        if (same == false && lemma.pos == 'V' && _isPassive(letters)) continue;
        if (same != null && agrees != true) agrees = same;
      }
    }
    final share = switch (agrees) {
      true when whole => 20,
      true => 0.5,
      false => whole ? 0.01 : 0.001,
      null when whole => 5,
      // له is no way to type اللَّه, though it is what لِلَّه has after its ل.
      null => letters.length < shortest - 1 ? 0.01 : 0.1,
    };
    return lemma.count * share.toDouble();
  }

  static bool _sameLetters(List<_Letter> word, List<_Letter> typed, int at) {
    for (final (i, letter) in word.indexed) {
      if (letter.folded != typed[at + i].folded) return false;
    }
    return true;
  }

  /// Whether what was typed from [at] is written as [word], or null if nothing
  /// tells. The vowel of the last letter is grammar and does not count; nor
  /// does the double first letter of مِّن.
  static bool? _agree(List<_Letter> word, List<_Letter> typed, int at, {required bool marked}) {
    bool? agrees;
    for (final (i, own) in word.indexed) {
      final it = typed[at + i];
      if (own.seat != 0 && it.seat != 0 && own.seat != it.seat) return false;
      if (!marked) continue;
      if (i > 0 && own.doubled != it.doubled) return false;
      if (own.doubled) agrees = true;
      if (i == word.length - 1 || own.vowel == 0 || it.vowel == 0) continue;
      if (own.vowel != it.vowel) return false;
      agrees = true;
    }
    return marked && word.length == 1 ? true : agrees;
  }

  /// A perfect with damma first and kasra before its end: كُتِبَ, نُزِّلَ.
  static bool _isPassive(List<_Letter> typed) =>
      typed.length > 2 && typed.first.vowel == 2 && typed[typed.length - 2].vowel == 3;

  /// The letters of [text] as [foldArabic] has them, with their signs.
  static List<_Letter> _letters(String text, {required bool loose}) {
    final out = <_Letter>[];
    for (final unit in text.codeUnits) {
      final vowel = _vowels[unit];
      if (vowel != null) {
        if (out.isNotEmpty) out.last.vowel = vowel;
      } else if (unit == 0x0651) {
        if (out.isNotEmpty) out.last.doubled = true;
      } else {
        final folded = _folded[unit] ??= foldArabic(String.fromCharCode(unit));
        final letters = loose ? withoutHamza(folded) : folded;
        if (loose && letters == 'ا' && out.isNotEmpty && out.last.folded == 0x0627) continue;
        for (final letter in letters.codeUnits) {
          out.add(_Letter(letter, unit == 0x0623 || unit == 0x0625 ? unit : 0));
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
  'country': ['بَلَد|بلد', 'بَلْدَة|بلد'],
  'homeland': ['بَلَد|بلد'],
  'boat': ['فُلْك|فلك', 'سَفِينَة|سفن', 'جَوار|جري'],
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
