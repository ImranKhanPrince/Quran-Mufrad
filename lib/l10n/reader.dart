/// Text of the reader, its bar, the list of surahs and the page of a root.
///
/// How to add one: docs/design/l10n.md.
library;

import 'common.dart';

abstract interface class ReaderText {
  // --------------------------------------------------------------- the reader

  /// The switch for the line under each word, in the bar.
  String get gloss;

  /// The way back of a visit in the bar, where its whole word does not fit.
  String get backShort;

  /// For screen readers: the surah in the bar, which opens the list.
  String chooseSurah(int number, String name);

  /// The surah in the bar where the list is always open.
  String surahFacts(String meaning, int ayahs);

  /// On the veil over a translation while its meaning is being guessed.
  String get translationHidden;

  /// The same for screen readers, with what a tap does.
  String get showHiddenTranslation;

  /// For screen readers: a word of the text. [gloss] is left out while it is a
  /// question, [mark] where the word has none; [mark] is whole sentences.
  String word(String translit, {String? gloss, String? mark});

  /// For screen readers: the action that a long press on a word has.
  String get collect;

  // ------------------------------------------------------- the list of surahs

  String get surahs;

  /// In the search field; the place is an example.
  String get surahHint;
  String get noSurah;

  /// Under the name of a surah; with [ayah], the one the user is at or asked
  /// for.
  String surahRow(String meaning, int ayahs, {int? ayah});

  /// [surahRow] without an ayah, where that does not fit on the line.
  String surahRowShort(String meaning, int ayahs);

  // ------------------------------------------------------- the page of a root

  /// Over the user's note on the root.
  String get rootMeaning;

  /// [rootMeaning] beside wide roots.
  String get rootMeaningShort;

  /// [meanings] is what the dictionary words of the root mean.
  String inQuran(String meanings);

  /// How many of the root's words are collected.
  Counted collectedWords(int n);
  String get rootKnown;
  String get rootNotKnown;

  /// [rootNotKnown] where that does not fit on the line.
  String get rootNotKnownShort;

  /// The heading of the words outside the verb families, and what is under it.
  String get otherNouns;
  String get noVerbFamily;

  /// For screen readers: in place of a meaning that is being guessed.
  String get meaningHidden;

  /// For screen readers: the plus beside a dictionary word.
  String collectWord(String word);
}

final class ReaderEn implements ReaderText {
  const ReaderEn();

  static const _common = CommonEn();

  @override
  String get gloss => 'Gloss';
  @override
  String get backShort => 'Back';
  @override
  String chooseSurah(int number, String name) =>
      'Surah ${_common.number(number)}, $name. Choose a surah';
  @override
  String surahFacts(String meaning, int ayahs) => '$meaning · ${_common.ayahs(ayahs)}';
  @override
  String get translationHidden => 'Translation hidden while you guess';
  @override
  String get showHiddenTranslation => 'Translation hidden while you guess. Show';
  @override
  String word(String translit, {String? gloss, String? mark}) =>
      '$translit${gloss == null ? '' : ', $gloss'}.${mark == null ? '' : ' $mark'}';
  @override
  String get collect => 'Collect';

  @override
  String get surahs => 'Surahs';
  @override
  String get surahHint => 'Surah or ${_common.place(2, 255)}';
  @override
  String get noSurah => 'No surah with that name.';
  @override
  String surahRow(String meaning, int ayahs, {int? ayah}) => ayah == null
      ? '$meaning · ${_common.number(ayahs)}'
      : '$meaning · ayah ${_common.number(ayah)} of ${_common.number(ayahs)}';
  @override
  String surahRowShort(String meaning, int ayahs) => '$meaning · ${_common.number(ayahs)}';

  @override
  String get rootMeaning => 'What this root means to you';
  @override
  String get rootMeaningShort => 'What it means to you';
  @override
  String inQuran(String meanings) => 'In the Quran: $meanings';
  @override
  Counted collectedWords(int n) => Counted(_common.number(n), ' collected');
  @override
  String get rootKnown => 'Root known';
  @override
  String get rootNotKnown => 'Root not known yet';
  @override
  String get rootNotKnownShort => 'Root not known';
  @override
  String get otherNouns => 'Other nouns';
  @override
  String get noVerbFamily => 'no verb family';
  @override
  String get meaningHidden => 'Meaning hidden';
  @override
  String collectWord(String word) => 'Collect $word';
}

final class ReaderBn implements ReaderText {
  const ReaderBn();

  static const _common = CommonBn();

  @override
  String get gloss => 'শব্দার্থ';
  @override
  String get backShort => 'ফিরুন';
  @override
  String chooseSurah(int number, String name) =>
      'সূরা ${_common.number(number)}, $name। সূরা বেছে নিন';
  @override
  String surahFacts(String meaning, int ayahs) => '$meaning · ${_common.ayahs(ayahs)}';
  @override
  String get translationHidden => 'ভাবার সময় অনুবাদ আড়ালে';
  @override
  String get showHiddenTranslation => 'ভাবার সময় অনুবাদ আড়ালে আছে। দেখুন';
  @override
  String word(String translit, {String? gloss, String? mark}) =>
      '$translit${gloss == null ? '' : ', $gloss'}।${mark == null ? '' : ' $mark'}';
  @override
  String get collect => 'সংগ্রহে রাখুন';

  @override
  String get surahs => 'সূরা';
  @override
  String get surahHint => 'সূরা বা ${_common.place(2, 255)}';
  @override
  String get noSurah => 'এই নামে কোনো সূরা নেই।';
  @override
  String surahRow(String meaning, int ayahs, {int? ayah}) => ayah == null
      ? '$meaning · ${_common.ayahs(ayahs)}'
      : '$meaning · আয়াত ${_common.ofTotal(ayah, ayahs)}';
  @override
  String surahRowShort(String meaning, int ayahs) => '$meaning · ${_common.number(ayahs)}';

  @override
  String get rootMeaning => 'এই মূল আপনার কাছে কী বোঝায়';
  @override
  String get rootMeaningShort => 'আপনার কাছে এর অর্থ';
  @override
  String inQuran(String meanings) => 'কুরআনে: $meanings';
  @override
  Counted collectedWords(int n) => Counted('${_common.number(n)}টি', ' সংগ্রহে');
  @override
  String get rootKnown => 'মূল জানা';
  @override
  String get rootNotKnown => 'মূল এখনো অজানা';
  @override
  String get rootNotKnownShort => 'মূল অজানা';
  @override
  String get otherNouns => 'অন্যান্য ইসম';
  @override
  String get noVerbFamily => 'কোনো বাব নেই';
  @override
  String get meaningHidden => 'অর্থ আড়ালে আছে';
  @override
  String collectWord(String word) => 'সংগ্রহে রাখুন: $word';
}
