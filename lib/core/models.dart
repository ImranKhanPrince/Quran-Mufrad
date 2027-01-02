import 'package:flutter/foundation.dart';

import '../l10n/l10n.dart';

/// Position of one word in the Quran. All three numbers are 1-based.
@immutable
class WordLoc {
  const WordLoc(this.surah, this.ayah, this.word);

  /// Inverse of [packed].
  factory WordLoc.unpack(int packed) =>
      WordLoc(packed ~/ 1000000, (packed ~/ 1000) % 1000, packed % 1000);

  final int surah;
  final int ayah;
  final int word;

  /// One integer that sorts in Quran order: surah·1e6 + ayah·1e3 + word.
  int get packed => surah * 1000000 + ayah * 1000 + word;

  /// "2:3", in the digits of the app's language: for the screen, not for
  /// saving or comparing ([label], [packed]).
  String get ayahLabel => l10n.common.place(surah, ayah);

  /// "2:3:2"
  String get label => '$surah:$ayah:$word';

  @override
  bool operator ==(Object other) => other is WordLoc && other.packed == packed;

  @override
  int get hashCode => packed;

  @override
  String toString() => label;
}

/// The texts that the app shows in place of the English ones of a list, such as
/// the meanings of all dictionary words, by their position in it. Every item of the
/// list holds on to the same one, so that the items stay the same objects when
/// the language changes.
///
/// Only `QuranRepo` sets [list].
class ShownTexts<T extends Object> {
  /// Null while the app shows English.
  List<T>? list;
}

/// The names of one surah in the language of the app. [others] are names that
/// other printings have; the search finds them.
typedef SurahNames = ({String name, String meaning, List<String> others});

/// One row of the surah list.
///
/// [name] and [meaning] are for display, in the language of the app
/// (`QuranRepo.language`). Do not keep them: they change with it.
@immutable
class SurahMeta {
  const SurahMeta({
    required this.number,
    required this.nameAr,
    required this.nameEn,
    required String meaning,
    required this.ayahCount,
    required this.place,
    required this.bismillahPre,
    this.shown,
  }) : meaningEn = meaning;

  final int number;

  /// "البقرة"
  final String nameAr;

  /// "Al-Baqarah"
  final String nameEn;

  /// "The Cow"
  final String meaningEn;

  /// The names of all surahs in the language of the app.
  final ShownTexts<SurahNames>? shown;

  SurahNames? get _names => shown?.list?[number - 1];

  /// "Al-Baqarah", or "আল-বাকারা"
  String get name => _names?.name ?? nameEn;

  /// "The Cow", or "গাভী"
  String get meaning => _names?.meaning ?? meaningEn;

  /// Other names of it in the language of the app. None in English.
  List<String> get otherNames => _names?.others ?? const [];

  final int ayahCount;

  /// "makkah" or "madinah".
  final String place;

  /// Whether the basmala is shown above the first ayah.
  final bool bismillahPre;
}

/// The grammar tags of one segment, as the corpus gives them.
///
/// [tags] always starts with the part of speech: `N` (ism), `V` (fi'l) or
/// `P` (harf). The rest are corpus tags such as `IMPF`, `VF:4`, `3MP`,
/// `MOOD:IND`, `GEN`, `INDEF`, `PREF`, `SUFF`. Use the helpers in
/// `grammar.dart` to turn them into words a learner reads.
@immutable
class TagSet {
  const TagSet(this.tags);

  final List<String> tags;

  /// `N`, `V` or `P`.
  String get pos => tags.first;

  bool has(String tag) => tags.contains(tag);

  bool get isPrefix => has('PREF');
  bool get isSuffix => has('SUFF');

  /// Value of a `NAME:value` tag, e.g. `value('MOOD')` → `IND`.
  String? value(String name) {
    final prefix = '$name:';
    for (final t in tags) {
      if (t.startsWith(prefix)) return t.substring(prefix.length);
    }
    return null;
  }

  /// Verb form (family) as the corpus has it, or 0 when it gives none. It is
  /// wrong for some verbs and numbers four-letter roots from 1 again; show
  /// [Lemma.formAt] instead.
  int get verbForm => int.tryParse(value('VF') ?? '') ?? 0;

  @override
  String toString() => tags.join('|');
}

/// One piece of a word: a prefix, the stem, or a suffix.
@immutable
class Segment {
  const Segment(this.form, this.tags);

  /// The Arabic letters of this piece, e.g. "يُؤْمِنُ" or "ونَ".
  final String form;
  final TagSet tags;
}

/// A dictionary word (lemma), e.g. آمَنَ. This is the unit the user learns.
///
/// For a verb [text] is the perfect, 3rd person masculine singular, active,
/// also where the Quran only has other forms of it. The few verbs for which
/// that form is not in use or not certain show a form that does occur, and
/// [isCitation] is false.
///
/// For other words [text] is the word as it stands alone: هادٍ, عِبادَة, ظُلْمَة. The
/// corpus files some of them under what is left of a plural or of a word with a
/// pronoun (عِبادَت); tool/spelling.py puts that right.
@immutable
class Lemma {
  const Lemma({
    required this.id,
    required this.text,
    required this.rootId,
    required this.form,
    required this.pos,
    required this.kind,
    required this.count,
    required String gloss,
    required this.imperfect,
    required this.imperfectTag,
    required this.imperative,
    required this.key,
    this.textTags = '',
    this.hasPerfect = true,
    this.otherForms = const {},
    this.shown,
  }) : glossEn = gloss;

  /// Index into [QuranRepo.lemmas]. Not stable across data rebuilds; persist
  /// [key] instead.
  final int id;

  /// "آمَنَ". See [isCitation].
  final String text;

  /// What [text] is when it is not the dictionary form, as corpus tags:
  /// `IMPF`, `IMPV`, `IMPF|PASS` or `PERF|PASS`. Empty otherwise.
  /// `lemmaTextLabel` in `grammar.dart` puts it in words.
  final String textTags;

  /// Whether an active perfect of the verb occurs in the Quran, in any
  /// person. If not, [text] is a form the Quran does not have. Only
  /// meaningful for verbs.
  final bool hasPerfect;

  /// Index into [QuranRepo.roots], or -1 when the word has no root. For one word,
  /// مُغِيرَة, it is another root than the corpus has, whose letters are in [key].
  final int rootId;

  /// Verb form (family) 1–10, or the number of a pattern outside the ten
  /// families, see `familyInfo` in `grammar.dart`; 0 when not applicable. For
  /// one place of the word use [formAt].
  final int form;

  /// Where the word is not a verb of the family [form], by what it is there:
  /// packed [WordLoc]s in Quran order. The corpus files 15 verbs together with
  /// another of their root: أَغْنَى, IV, holds four places of غَنِيَ, I. Under 0 are
  /// places of a noun, which has no family: أَوْفَى at 9:111, "more faithful". Empty
  /// for all other words.
  final Map<int, List<int>> otherForms;

  /// `N`, `V` or `P`.
  final String pos;

  /// For verbs `V`. For nouns one of `ACT_PCPL`, `PASS_PCPL`, `VN`, `PN`,
  /// `PRON`, `DEM`, `REL`, `T`, `LOC`, `NV`, or plain `N`. For particles the
  /// corpus tag (`P`, `CONJ`, `NEG`, …).
  final String kind;

  /// How many times it occurs in the Quran.
  final int count;

  /// An English gloss from the Quran, of a sense the word has at many of its
  /// places: the most common one where it stands in its plain dictionary form, if
  /// it has that sense there ("he said" for قالَ), or else one of the other
  /// places. A few are chosen by hand (tool/meanings.py). A hint, not a
  /// definition.
  ///
  /// For what is shown to the user take [gloss]. This one is for rules that are
  /// about English, such as the search by an English word.
  final String glossEn;

  /// The meanings of all words in the language of the app.
  final ShownTexts<String>? shown;

  /// What the word means, in the language of the app: [glossEn], or the Bangla of
  /// tool/bn/meanings.tsv. It changes with `QuranRepo.language`, so do not keep
  /// anything made from it.
  String get gloss => shown?.list?[id] ?? glossEn;

  /// An imperfect form attested in the Quran ("يُؤْمِنُ"), or empty. Where only
  /// a plural occurs (يَعْمَهُونَ) it is given without the plural ending.
  final String imperfect;

  /// Which form [imperfect] is, e.g. `3MS|MOOD:IND`. Empty when none.
  final String imperfectTag;

  /// A 2nd-person masculine singular imperative attested in the Quran, or empty.
  final String imperative;

  /// Stable identity for saved data: "word|root letters", both as the corpus has
  /// them. For many verbs and some 110 other words that is not [text]
  /// ("أَحْبَبْ|حبب" for أَحَبَّ, "عِبادَت|عبد" for عِبادَة), so never take a key apart to show
  /// it. It must never change.
  final String key;

  bool get hasRoot => rootId >= 0;
  bool get hasFamily => form > 0;
  bool get isVerb => pos == 'V';

  /// The family of this word at [loc], one of its places: that of the verb that
  /// stands there, which for a few places is not [form], or 0 where a noun
  /// stands there. The flags of the word are about [form] all the same.
  int formAt(WordLoc loc) {
    for (final MapEntry(key: form, value: places) in otherForms.entries) {
      if (places.contains(loc.packed)) return form;
    }
    return form;
  }

  /// Whether [text] is the form a dictionary lists the word under.
  bool get isCitation => textTags.isEmpty;
}

/// A three- or four-letter root and the dictionary words built on it.
@immutable
class RootInfo {
  const RootInfo({
    required this.id,
    required this.letters,
    required this.count,
    required this.lemmaIds,
  });

  final int id;

  /// "أمن" — unspaced. Use [spaced] for display.
  final String letters;

  /// Occurrences of the root in the Quran.
  final int count;

  /// Dictionary words from this root, most frequent first.
  final List<int> lemmaIds;

  /// "أ م ن"
  String get spaced => letters.split('').join(' ');
}

/// One word of the Quran as it stands in the text.
@immutable
class Word {
  const Word({
    required this.loc,
    required this.text,
    required this.gloss,
    required this.translit,
    required this.lemmaId,
    required this.mainSegment,
    required this.segments,
  });

  final WordLoc loc;

  /// Uthmani text, e.g. "يُؤْمِنُونَ". May end with a pause mark.
  final String text;

  /// What the word says in its place, e.g. "believe", in the language the app had
  /// when the word was loaded.
  final String gloss;

  /// "yu'minūna"
  final String translit;

  /// Index into [QuranRepo.lemmas], or -1 (the disconnected letters such as الٓمٓ).
  final int lemmaId;

  /// Index into [segments] of the piece that carries the dictionary word.
  final int mainSegment;

  final List<Segment> segments;

  Segment get main => segments[mainSegment];

  /// Grammar tags of the main piece.
  TagSet get tags => main.tags;

  bool get hasLemma => lemmaId >= 0;
}

@immutable
class Ayah {
  const Ayah({
    required this.surah,
    required this.number,
    required this.translation,
    required this.words,
  });

  final int surah;
  final int number;

  /// Saheeh International, or in Bangla that of the Rowwad Translation Center: in
  /// the language the app had when the ayah was loaded.
  final String translation;
  final List<Word> words;

  /// "2:3", like [WordLoc.ayahLabel].
  String get label => l10n.common.place(surah, number);
}

@immutable
class Surah {
  const Surah({required this.meta, required this.ayahs});

  final SurahMeta meta;
  final List<Ayah> ayahs;

  /// The ayah numbered [number] (1-based).
  Ayah ayah(int number) => ayahs[number - 1];
}
