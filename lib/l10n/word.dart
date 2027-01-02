/// Text of the word panel (`lib/features/word`).
///
/// How to add one: docs/design/l10n.md.
library;

import '../core/grammar.dart' show SarfForm;
import '../core/scheduler.dart' show Wait;
import '../core/user_store.dart' show Flag;
import '../core/word_stage.dart' show WordStage, topStep;
import 'common.dart';
import 'revise.dart';

abstract interface class WordText {
  // ---------------------------------------------- the panel and its heading

  /// The cross of a pane and the grabber of the sheet.
  String get close;

  /// The side pane before a word is chosen, with "Collect on tap" on and off.
  String get tapCollects;
  String get holdCollects;

  /// The kind of word under the transliteration.
  String get verb;
  String get noun;
  String get particle;
  String get disconnectedLetters;

  /// "2:3, word 4".
  String placeOfWord(int surah, int ayah, int word);

  /// For screen readers: the heading as a link to the word's ayah. [translit]
  /// is the word in Latin letters, [kind] and [place] are texts of this area.
  String openPlace(String translit, String kind, String place);

  // --------------------------------------------- root, family and meaning

  /// The head of the three rows, while answers are hidden and after that.
  String get guessThenReveal;
  String get whatYouKnow;
  String get revealAll;

  /// For screen readers: the veil over an answer. With [metBefore] the root is
  /// known from another word.
  String reveal(Flag flag, {bool metBefore = false});

  /// For screen readers: the toggle beside an answer.
  String knows(Flag flag);

  /// Told when a remembered word is learned again. Not the button, which is
  /// `common.backToLearning`.
  String get learningAgain;

  /// For screen readers: the name of the note on a family; [title] is the
  /// family's title.
  String noteOnFamily(String title);

  /// For screen readers: the note [name] says [text], and a tap edits it.
  String editNote(String name, String text);

  // --------------------------------------------------------- the sections

  String get breakdown;
  String get grammar;

  /// For screen readers: the link that opens the grammar.
  String get showGrammar;
  String get dictionaryWord;

  /// Why a section is still closed.
  String get afterRootAndFamily;

  /// Remark of a definite word that has the article.
  String get withArticle;
  String get alreadyKnown;

  /// How often the dictionary word occurs; where its label names only one
  /// form, in all of them.
  String usesInQuran(int n);
  String usesInAllForms(int n);

  /// For screen readers: [uses], the text above, as a link to the only place.
  String openOnlyPlace(String uses);

  /// For screen readers: the count as a link to all places.
  String showAllPlaces(int n);

  /// Under a form of the word.
  String form(SarfForm form);

  // ---------------------------------------------- collecting and removing

  String get collect;
  String get askToRemove;
  String get removeLoses;
  String get keep;
  String get remove;
  String get removed;

  // ---------------------------------------------------- "Your revision"

  /// The label of the section.
  String get yourRevision;

  /// For screen readers: the stage with its step, 0 to 8.
  String stageSpoken(WordStage stage, int step);

  /// In the head of the panel, for a word that is due now. For one that is
  /// not, `revise.comesBack`.
  String get ready;

  /// The return line of a word that is due now, with the [days] it waits
  /// after it is known; only the first sentence when [days] is null, on the
  /// top step.
  String readyWaits(int? days);

  /// The same for a word that waits; [days] as in [readyWaits].
  String backWaits(Wait wait, int? days);

  /// In place of the stage and the return line, for a remembered word.
  String get notAsked;

  /// How often all of the word was known, of all its reviews.
  String allKnown(int known, int of);

  /// After the marks of the last answers.
  String get lastAnswers;

  /// For screen readers: one of the last answers, [mark] as `describeMark`
  /// says it.
  String answerSpoken(DateTime day, String mark);
}

final class WordEn implements WordText {
  const WordEn();

  static const _common = CommonEn();

  @override
  String get close => 'Close word';
  @override
  String get tapCollects => 'Tap a word to look at it and collect it.';
  @override
  String get holdCollects => 'Tap a word to look at it. Hold it to collect it.';
  @override
  String get verb => 'Verb';
  @override
  String get noun => 'Noun';
  @override
  String get particle => 'Particle';
  @override
  String get disconnectedLetters => 'Disconnected letters';
  @override
  String placeOfWord(int surah, int ayah, int word) =>
      '${_common.place(surah, ayah)}, word ${_common.number(word)}';
  @override
  String openPlace(String translit, String kind, String place) =>
      '$translit. $kind. Open $place in the reader';

  @override
  String get guessThenReveal => 'Guess, then reveal';
  @override
  String get whatYouKnow => 'What you know';
  @override
  String get revealAll => 'Reveal all';
  @override
  String reveal(Flag flag, {bool metBefore = false}) =>
      'Reveal ${_common.flagInSentence(flag)}${metBefore ? ', met before' : ''}';
  @override
  String knows(Flag flag) => '${_common.flag(flag)} known';
  @override
  String get learningAgain => 'Back to learning';
  @override
  String noteOnFamily(String title) => 'Note on $title';
  @override
  String editNote(String name, String text) => '$name: $text. Edit';

  @override
  String get breakdown => 'Breakdown';
  @override
  String get grammar => 'Grammar';
  @override
  String get showGrammar => 'Show grammar';
  @override
  String get dictionaryWord => 'Dictionary word';
  @override
  String get afterRootAndFamily => 'After root and family';
  @override
  String get withArticle => 'with al-';
  @override
  String get alreadyKnown => 'Already know this word?';
  @override
  String usesInQuran(int n) => '${_common.times(n)} in the Quran';
  @override
  String usesInAllForms(int n) => '${_common.times(n)} in all its forms';
  @override
  String openOnlyPlace(String uses) => '$uses. Open it in the reader';
  @override
  String showAllPlaces(int n) => 'Show all $n places in the Quran';
  @override
  String form(SarfForm form) => switch (form) {
    SarfForm.perfect => 'perfect',
    SarfForm.imperfect => 'imperfect',
    SarfForm.command => 'command',
    SarfForm.verbalNoun => 'verbal noun',
    SarfForm.activeParticiple => 'active participle',
    SarfForm.passiveParticiple => 'passive participle',
  };

  @override
  String get collect => 'Collect word';
  @override
  String get askToRemove => 'Remove this word?';
  @override
  String get removeLoses =>
      'Its flags and your note on how it morphed will be deleted. The root note stays.';
  @override
  String get keep => 'Keep';
  @override
  String get remove => 'Remove';
  @override
  String get removed => 'Removed from your words';

  static const _revise = ReviseEn();

  @override
  String get yourRevision => 'Your revision';
  @override
  String stageSpoken(WordStage stage, int step) =>
      '${_common.stage(stage)}, step ${_common.number(step)} of ${_common.number(topStep)}';
  @override
  String get ready => 'Ready to revise';
  @override
  String readyWaits(int? days) =>
      days == null ? '$ready.' : '$ready. Know all of it, and it waits ${_common.days(days).text}.';
  @override
  String backWaits(Wait wait, int? days) => days == null
      ? '${_revise.comesBack(wait)}.'
      : '${_revise.comesBack(wait)}. Know all of it then, and it waits '
            '${_common.days(days).text}.';
  @override
  String get notAsked => 'You marked it remembered, so it is not asked.';
  @override
  String allKnown(int known, int of) =>
      'All known ${_common.number(known)} of ${_common.number(of)} ${of == 1 ? 'time' : 'times'}.';
  @override
  String get lastAnswers => 'Last answers';
  @override
  String answerSpoken(DateTime day, String mark) => '${_common.dayMonth(day)}: $mark';
}

final class WordBn implements WordText {
  const WordBn();

  static const _common = CommonBn();

  /// A note that ends a sentence by itself needs no danda after it.
  static final _ended = RegExp(r'[।.?!…]\s*$');

  @override
  String get close => 'শব্দটি বন্ধ করুন';
  @override
  String get tapCollects => 'দেখতে ও সংগ্রহে রাখতে শব্দে চাপুন।';
  @override
  String get holdCollects => 'দেখতে শব্দে চাপুন। সংগ্রহে রাখতে চেপে ধরুন।';
  @override
  String get verb => 'ফে’ল';
  @override
  String get noun => 'ইসম';
  @override
  String get particle => 'হারফ';
  @override
  String get disconnectedLetters => 'হুরূফে মুকাত্তাআত';
  @override
  String placeOfWord(int surah, int ayah, int word) =>
      '${_common.place(surah, ayah)}, ${_common.number(word)} নম্বর শব্দ';
  @override
  String openPlace(String translit, String kind, String place) =>
      '$translit। $kind। কুরআনে খুলুন: $place';

  @override
  String get guessThenReveal => 'আগে ভাবুন, পরে দেখুন';
  @override
  String get whatYouKnow => 'যা জানি';
  @override
  String get revealAll => 'সব দেখুন';
  @override
  String reveal(Flag flag, {bool metBefore = false}) =>
      '${_common.flag(flag)} দেখুন${metBefore ? ', আগে দেখা' : ''}';
  @override
  String knows(Flag flag) => '${_common.flag(flag)} জানা';
  @override
  String get learningAgain => 'আবার শিখছি';
  @override
  String noteOnFamily(String title) => '$title, নোট';
  @override
  String editNote(String name, String text) =>
      '$name: $text${_ended.hasMatch(text) ? '' : '।'} বদলাতে চাপুন';

  @override
  String get breakdown => 'শব্দের অংশ';
  @override
  String get grammar => 'ব্যাকরণ';
  @override
  String get showGrammar => 'ব্যাকরণ দেখুন';
  @override
  String get dictionaryWord => 'অভিধানের রূপ';
  @override
  String get afterRootAndFamily => 'মূল ও বাবের পরে';
  @override
  String get withArticle => 'আলিফ-লামসহ';
  @override
  String get alreadyKnown => 'শব্দটি আগে থেকেই জানেন?';
  @override
  String usesInQuran(int n) => 'কুরআনে ${_common.uses(n)}';
  @override
  String usesInAllForms(int n) => 'সব রূপ মিলিয়ে ${_common.uses(n)}';
  @override
  String openOnlyPlace(String uses) => '$uses। কুরআনে খুলুন';
  @override
  String showAllPlaces(int n) => 'কুরআনের ${_common.number(n)}টি জায়গাই দেখুন';
  @override
  String form(SarfForm form) => switch (form) {
    SarfForm.perfect => 'মাযী',
    SarfForm.imperfect => 'মুযারে',
    SarfForm.command => 'আমর',
    SarfForm.verbalNoun => 'মাসদার',
    SarfForm.activeParticiple => 'ইসমে ফায়েল',
    SarfForm.passiveParticiple => 'ইসমে মাফউল',
  };

  @override
  String get collect => 'সংগ্রহে রাখুন';
  @override
  String get askToRemove => 'শব্দটি বাদ দেবেন?';
  @override
  String get removeLoses =>
      'এর চিহ্নগুলো মুছে যাবে, আর শব্দটি কীভাবে বদলেছে, সেই নোটও। মূলের নোট থেকে যাবে।';
  @override
  String get keep => 'রেখে দিন';
  @override
  String get remove => 'বাদ দিন';
  @override
  String get removed => 'সংগ্রহ থেকে বাদ দেওয়া হলো';

  static const _revise = ReviseBn();

  @override
  String get yourRevision => 'আপনার রিভিশন';
  @override
  String stageSpoken(WordStage stage, int step) =>
      '${_common.stage(stage)}, ${_common.number(topStep)}টির মধ্যে ${_common.number(step)} নম্বর ধাপ';
  @override
  String get ready => 'রিভিশনের জন্য তৈরি';
  @override
  String readyWaits(int? days) =>
      days == null ? '$ready।' : '$ready। সবটা পারলে এরপর ${_common.days(days).text} পরে আসবে।';
  @override
  String backWaits(Wait wait, int? days) => days == null
      ? '${_revise.comesBack(wait)}।'
      : '${_revise.comesBack(wait)}। তখন সবটা পারলে এরপর ${_common.days(days).text} পরে আসবে।';
  @override
  String get notAsked => 'মুখস্থ বলে রেখেছেন, তাই শব্দটি রিভিশনে আর আসে না।';
  @override
  String allKnown(int known, int of) => known == 0
      ? 'এখনো কোনোবার সবটা জানা হয়নি।'
      : '${_common.number(of)} বারের মধ্যে ${_common.number(known)} বার সবটা পেরেছেন।';
  @override
  String get lastAnswers => 'শেষ উত্তরগুলো';
  @override
  String answerSpoken(DateTime day, String mark) => '${_common.dayMonth(day)}: $mark';
}
