import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import 'models.dart';

/// The type that the words of the Quran are set in. Each font has its own
/// text: the two write the same words with different code points, and one font
/// draws the text of the other wrongly.
enum ArabicFont {
  madinah('KFGQPC Hafs'),
  amiri('Amiri Quran');

  const ArabicFont(this.family);

  /// The font family, for [QuranText] of this font only.
  final String family;
}

/// Arabic together with the one font it is written for. Only a [QuranScript]
/// makes these, so a text cannot meet the wrong font: hand it on whole, to
/// `ArabicText.quran`, `mixedSpan` or `UndoBar.show`, and do not take [text]
/// out to draw it.
@immutable
class QuranText {
  const QuranText._(this.text, this.font, this.spoken);

  final String text;
  final ArabicFont font;

  /// The same word in the code points of [Word.text], for screen readers.
  final String spoken;

  @override
  bool operator ==(Object other) => other is QuranText && other.text == text && other.font == font;

  @override
  int get hashCode => Object.hash(text, font);

  @override
  String toString() => 'QuranText($text, ${font.name})';
}

/// The words of the Quran as one font needs them. Get the one the user chose
/// from `AppScope.of(context).script` and ask it for every word that is drawn.
///
/// ```dart
/// final script = AppScope.of(context).script;
/// script.textOf(word)        // as it stands in the ayah
/// script.plainTextOf(word)   // quoted alone, without pause signs
/// script.spell(lemma.text)   // a dictionary word, a piece, a form, a pattern
/// ```
///
/// Search, the keys of dictionary words and everything saved go on using
/// [Word.text] and [Lemma.text]. Roots, single letters and surah names are not
/// asked for here: they stay in Amiri, as plain strings.
abstract class QuranScript {
  const QuranScript();

  ArabicFont get font;

  /// The word as it stands in its ayah, with its pause sign.
  QuranText textOf(Word word);

  /// The word quoted alone: without the signs that belong to the ayah around
  /// it (pauses, the sajdah and its line, the quarter of a hizb).
  QuranText plainTextOf(Word word);

  /// [word], which the dictionary and the grammar data write with the code
  /// points of [Word.text]. Not for words of an ayah, which have a text of
  /// their own ([textOf]).
  QuranText spell(String word);

  /// Shown above surahs whose [SurahMeta.bismillahPre] is true.
  QuranText get basmala;

  /// The ring with the number of the ayah in it.
  QuranText ayahMark(int ayah);

  /// Whether [word] has a sign so high that its line is made taller.
  bool isHigh(Word word);

  /// Whether [word] has a mark so far below the line that what stands under
  /// it moves down.
  bool isDeep(Word word);

  static const String _basmala = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ';

  static String _digits(int number) =>
      String.fromCharCodes('$number'.codeUnits.map((digit) => digit - 0x30 + 0x660));

  /// U+06DC is a pause at the end of a word only; inside one it is a small
  /// seen that belongs to it.
  static final _outerSigns = RegExp('^\u06DE\\s*|[\\s\u06D6-\u06DC\u06E4\u06E9\u200F]+\$');

  static String _plain(String text) => text.replaceAll(_outerSigns, '');
}

/// quran.com's Uthmani text, which is [Word.text], for Amiri Quran. Only the open
/// forms of tanween are drawn with other code points, see [_openTanween].
class UthmaniScript extends QuranScript {
  UthmaniScript(this._deepWords);

  /// `QuranRepo.deepWords`.
  final Set<String> _deepWords;

  static final _pauseSign = RegExp('[\u06D6-\u06DC]');

  /// The text writes open tanween (هُدًۭى) as tanween and a small meem, and Amiri
  /// Quran draws that meem. In a printed mushaf it means that the tanween turns
  /// into m, which is true only of the other three pairs (سَمِيعٌۢ بَصِيرٌ); those
  /// stay. The font has the open forms at code points of their own.
  static const _openTanween = [
    ('\u064B\u06ED', '\u08F0'),
    ('\u064C\u06ED', '\u08F1'),
    ('\u064D\u06E2', '\u08F2'),
  ];

  static QuranText _text(String text) {
    var drawn = text;
    for (final (from, to) in _openTanween) {
      drawn = drawn.replaceAll(from, to);
    }
    return QuranText._(drawn, ArabicFont.amiri, text);
  }

  @override
  ArabicFont get font => ArabicFont.amiri;

  @override
  QuranText textOf(Word word) => _text(word.text);

  @override
  QuranText plainTextOf(Word word) => _text(QuranScript._plain(word.text));

  @override
  QuranText spell(String word) => _text(word);

  @override
  final QuranText basmala = _text(QuranScript._basmala);

  @override
  QuranText ayahMark(int ayah) => _text('\u06DD${QuranScript._digits(ayah)}');

  @override
  bool isHigh(Word word) => word.text.contains(_pauseSign);

  @override
  bool isDeep(Word word) => _deepWords.contains(word.text);
}

/// The text of the King Fahd Complex for its own font (madinah.json).
/// `QuranRepo.script` loads it together with the font.
class MadinahScript extends QuranScript {
  MadinahScript._(this._forms, this._words, this._ayahs);

  /// madinah.json: `forms` holds every spelling once, `surahs` the number of
  /// one of them for each word of each ayah.
  factory MadinahScript.fromJson(Object? json) {
    final data = json as Map<String, dynamic>;
    final words = <int>[];
    final ayahs = <Uint32List>[];
    for (final surah in data['surahs'] as List) {
      final starts = Uint32List((surah as List).length);
      for (var i = 0; i < starts.length; i++) {
        starts[i] = words.length;
        words.addAll((surah[i] as List).cast<int>());
      }
      ayahs.add(starts);
    }
    return MadinahScript._(
      List.of((data['forms'] as List).cast<String>(), growable: false),
      Uint16List.fromList(words),
      ayahs,
    );
  }

  final List<String> _forms;

  /// Index into [_forms], for every word of the Quran.
  final Uint16List _words;

  /// By surah and ayah: where its words begin in [_words].
  final List<Uint32List> _ayahs;

  @override
  ArabicFont get font => ArabicFont.madinah;

  String _at(WordLoc loc) => _forms[_words[_ayahs[loc.surah - 1][loc.ayah - 1] + loc.word - 1]];

  @override
  QuranText textOf(Word word) => QuranText._(_at(word.loc), font, word.text);

  @override
  QuranText plainTextOf(Word word) =>
      QuranText._(QuranScript._plain(_at(word.loc)), font, QuranScript._plain(word.text));

  @override
  QuranText spell(String word) => QuranText._(madinahSpelling(word), font, word);

  /// 1:1.
  @override
  late final QuranText basmala = QuranText._(
    [for (var w = 1; w <= 4; w++) _at(WordLoc(1, 1, w))].join(' '),
    font,
    QuranScript._basmala,
  );

  /// The digits of this font draw the ring themselves. With U+06DD before
  /// them there would be two.
  @override
  QuranText ayahMark(int ayah) {
    final digits = QuranScript._digits(ayah);
    return QuranText._(digits, font, digits);
  }

  /// All of its signs keep within a plain line.
  @override
  bool isHigh(Word word) => false;

  @override
  bool isDeep(Word word) => false;
}

/// [word], written with the code points of [Word.text], as the Madinah font
/// needs it. That font reads U+0652 as the circle over a silent letter, has
/// the sukun at U+06E1, and has the open forms of tanween at code points of
/// their own.
///
/// The rules give the exact text of 95% of the words of the Quran, so they are
/// for the dictionary, whose words have no other text. Screens use
/// [QuranScript.spell].
@visibleForTesting
String madinahSpelling(String word) {
  var text = (_madinahExceptions[word] ?? word)
      .replaceFirstMapped(_bareFinalYa, (m) => '${m[1]}\u0650\u064A')
      .replaceFirst(_openFinalYa, '\u064E\u064A\u0652');
  for (final (from, to) in _madinahSigns) {
    text = text.replaceAll(from, to);
  }
  return text.replaceAllMapped(_bareDagger, (m) => '${m[1]}${m[2]}\u064E\u0670');
}

/// A ya at the end of a word has no dots in the Madinah font, as in the printed
/// mushaf, so only the sign before it says how it is read: a kasra for a long
/// i, a fatha and a sukun for ay. Some dictionary words of the corpus come
/// without that sign (مُتَّقي, كَي) and would read as if they ended in a long a.
/// These two give it to them: a ya straight after a consonant gets the kasra,
/// a ya after a fatha the sukun. No word of the Quran and no verb form is
/// written that way, so they touch dictionary words only.
final _bareFinalYa = RegExp('([\u0621-\u0626\u0628-\u063A\u0641-\u0648]\u0651?)\u064A\$');
final _openFinalYa = RegExp('\u064E\u064A\$');

/// The dictionary word of 2:72 as the corpus has it, with a dagger alif, a hamza
/// and a sukun on one letter; the font wants the hamza on the line.
const _madinahExceptions = {
  '\u0671\u062F\u0651\u064E\u0670\u0631\u064E\u0670\u0654\u0652':
      '\u0671\u062F\u0651\u064E\u0670\u0631\u064E\u0670\u0621\u0652',
};

/// In this order: U+0652 changes its meaning on the way.
const _madinahSigns = [
  ('\u0652', '\u06E1'), // sukun
  ('\u06DF', '\u0652'), // silent letter
  ('\u0622', '\u0627\u0653'), // آ, which the font does not have
  ('\u0640\u0670', '\u0670'), // a dagger alif on a tatweel
  ('\u064C\u06ED', '\u065E'), // open tanween
  ('\u064B\u06ED', '\u0657'),
  ('\u064D\u06E2', '\u0656'),
  ('\u064D\u06ED', '\u0650\u06ED'), // tanween that turns into m
  ('\u064C\u06E2', '\u064F\u06E2'),
  ('\u064B\u06E2', '\u064E\u06E2'),
  ('\u06E1\u0654', '\u0654\u06E1'),
  ('\u06E3', '\u06DC'), // a small seen below
  ('\u06EB', '\u06EC'),
];

/// A dagger alif without the fatha it stands on: رَحْمٰن. A ya or a waw under it
/// is only its seat and silent (هَدَىٰ, صَلَوٰة): the fatha is on the letter before.
/// A waw that is spoken has a fatha of its own in the corpus (صَلَوَٰت).
final _bareDagger = RegExp('([^\u064B-\u065F\u0670\u06D6-\u06ED\u0648\u0649])(\u0651?)\u0670');
