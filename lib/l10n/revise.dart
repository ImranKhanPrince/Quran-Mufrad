/// Text of the revise start screen, the session and its summary.
///
/// How to add one: docs/design/l10n.md.
library;

import '../core/scheduler.dart' show Wait, WaitKind;
import '../core/user_store.dart' show Flag;
import '../core/word_stage.dart' show topStep;
import 'common.dart';

abstract interface class ReviseText {
  // ------------------------------------------------------------- start screen

  /// When no word is being learned.
  String get collectToRevise;
  String get start;

  /// The button when nothing is due.
  String get practise;
  String get nothingWaiting;

  /// More words wait than a session takes, so no number is said.
  String get someReady;
  String wordsReady(int words);

  /// The choice of the length control that takes every waiting word.
  String allWords(int words);

  /// Under the headline when words wait.
  String aboutMinutes(int minutes);

  /// Under the headline when nothing waits.
  String get canPractise;

  /// The same, when it is known how long the next word still waits.
  String nextComesBack(Wait wait);

  /// The first sentence of [nextComesBack], alone: under the summary.
  String nextWordComesBack(Wait wait);

  // ------------------------------------------------------------- how long

  /// How long a word still waits, as a part of a sentence: "in 3 days". A
  /// whole sentence, such as [comesBack], is better where there is one.
  String waitPhrase(Wait wait);

  /// On the card: when the word returns if it is graded like this.
  String comesBack(Wait wait);

  /// For screen readers, in place of [comesBack]: the same and the step the
  /// word is on then, 0 to 8.
  String stepSpoken(Wait wait, int step);

  // ------------------------------- the link that switches every grade button

  /// Switches all of them off.
  String get clearAll;

  /// Switches both on.
  String get both;

  /// Switches all three on.
  String get allThree;

  // ------------------------------------------------------------------ summary

  String wordsRevised(int words);
  String get knewMore;

  /// Of two words or more, every one went better than last time.
  String get knewMoreOnAll;

  /// [words] of them went better than last time: 1 to 19.
  String knewMoreOn(int words);

  /// What a word gained: "root and meaning, new today". [flags] come in the
  /// fixed order and are not empty.
  String newToday(List<Flag> flags);

  /// For screen readers, where "3 of 20" is what is seen.
  String knownOfSpoken(int known, int of);

  /// Under the gains: how many words went one step up the ladder. Not said
  /// for none.
  String movedUp(int words);
  String get anotherRound;
  String get done;
}

final class ReviseEn implements ReviseText {
  const ReviseEn();

  static const _common = CommonEn();

  static const _inWords = [
    'none', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten', //
    'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen', 'sixteen', 'seventeen', 'eighteen',
    'nineteen', 'twenty',
  ];

  @override
  String get collectToRevise => 'Collect a word while reading, and revise it here.';
  @override
  String get start => 'Start';
  @override
  String get practise => 'Practise';
  @override
  String get nothingWaiting => 'Nothing is waiting';
  @override
  String get someReady => 'Some words are ready';
  @override
  String wordsReady(int words) => '${_common.words(words).text} ${words == 1 ? 'is' : 'are'} ready';
  @override
  String allWords(int words) => 'All ${_common.number(words)}';
  @override
  String aboutMinutes(int minutes) =>
      'About ${_common.minutes(minutes).text}. Stop whenever you like, the rest will wait.';
  @override
  String get canPractise => 'You can still practise a few words.';
  @override
  String nextComesBack(Wait wait) => '${nextWordComesBack(wait)} $canPractise';
  @override
  String nextWordComesBack(Wait wait) => 'The next word comes back ${waitPhrase(wait)}.';

  @override
  String waitPhrase(Wait wait) => switch (wait.kind) {
    WaitKind.soon => 'soon',
    WaitKind.laterToday => 'later today',
    WaitKind.days => 'in ${_common.days(wait.count).text}',
    WaitKind.months => 'in ${_common.months(wait.count).text}',
  };
  @override
  String comesBack(Wait wait) => 'Comes back ${waitPhrase(wait)}';
  @override
  String stepSpoken(Wait wait, int step) =>
      '${comesBack(wait)}. Step ${_common.number(step)} of ${_common.number(topStep)}.';

  @override
  String get clearAll => 'Clear';
  @override
  String get both => 'Both';
  @override
  String get allThree => 'All three';

  @override
  String wordsRevised(int words) => '${_common.words(words).text} revised';
  @override
  String get knewMore => 'You knew more than last time.';
  @override
  String get knewMoreOnAll => 'You knew more than last time on all of them.';
  @override
  String knewMoreOn(int words) => 'You knew more than last time on ${_inWords[words]} of them.';
  @override
  String newToday(List<Flag> flags) =>
      '${_common.and([for (final flag in flags) _common.flagInSentence(flag)])}, new today';
  @override
  String knownOfSpoken(int known, int of) => _common.ofTotal(known, of).text;
  @override
  String movedUp(int words) => '${_common.words(words).text} moved up a step.';
  @override
  String get anotherRound => 'Another round';
  @override
  String get done => 'Done';
}

final class ReviseBn implements ReviseText {
  const ReviseBn();

  static const _common = CommonBn();

  @override
  String get collectToRevise => 'পড়ার সময় কোনো শব্দ সংগ্রহে রাখুন, এখানে তার রিভিশন দিন।';
  @override
  String get start => 'শুরু করুন';
  @override
  String get practise => 'অনুশীলন করুন';
  @override
  String get nothingWaiting => 'এখন কোনো শব্দ অপেক্ষায় নেই';
  @override
  String get someReady => 'কিছু শব্দ তৈরি';
  @override
  String wordsReady(int words) => '${_common.words(words).text} তৈরি';
  @override
  String allWords(int words) => 'সব ${_common.number(words)}টি';
  @override
  String aboutMinutes(int minutes) =>
      'প্রায় ${_common.minutes(minutes).text}। যখন ইচ্ছা থামুন, বাকিগুলো অপেক্ষা করবে।';
  @override
  String get canPractise => 'চাইলে এখনই কয়েকটি অনুশীলন করতে পারেন।';
  @override
  String nextComesBack(Wait wait) => '${nextWordComesBack(wait)} $canPractise';
  @override
  String nextWordComesBack(Wait wait) => 'পরের শব্দ ${waitPhrase(wait)} আসবে।';

  @override
  String waitPhrase(Wait wait) => switch (wait.kind) {
    WaitKind.soon => 'একটু পরেই',
    WaitKind.laterToday => 'আজই',
    // Days are calendar days, so one day on is tomorrow.
    WaitKind.days when wait.count == 1 => 'আগামীকাল',
    WaitKind.days => '${_common.days(wait.count).text} পরে',
    WaitKind.months => '${_common.months(wait.count).text} পরে',
  };
  @override
  String comesBack(Wait wait) => '${waitPhrase(wait)} আবার আসবে';
  @override
  String stepSpoken(Wait wait, int step) =>
      '${comesBack(wait)}। ${_common.number(topStep)}টির মধ্যে ${_common.number(step)} নম্বর ধাপ।';

  @override
  String get clearAll => 'তুলে দিন';
  @override
  String get both => 'দুটিই';
  @override
  String get allThree => 'সবগুলো';

  @override
  String wordsRevised(int words) => '${_common.words(words).number} শব্দের রিভিশন হলো';
  @override
  String get knewMore => 'গতবারের চেয়ে বেশি পেরেছেন।';
  @override
  String get knewMoreOnAll => 'গতবারের চেয়ে সবগুলোতে বেশি পেরেছেন।';
  @override
  String knewMoreOn(int words) =>
      'গতবারের চেয়ে ${_common.words(words).number} শব্দে বেশি পেরেছেন।';
  @override
  String newToday(List<Flag> flags) => switch ((
    flags.contains(Flag.root),
    flags.contains(Flag.family),
    flags.contains(Flag.meaning),
  )) {
    (true, false, false) => 'মূল, আজ নতুন জানা',
    (false, true, false) => 'বাব, আজ নতুন জানা',
    (false, false, true) => 'অর্থ, আজ নতুন জানা',
    (true, true, false) => 'মূল ও বাব, আজ নতুন জানা',
    (true, false, true) => 'মূল ও অর্থ, আজ নতুন জানা',
    (false, true, true) => 'বাব ও অর্থ, আজ নতুন জানা',
    (true, true, true) => 'মূল, বাব ও অর্থ, আজ নতুন জানা',
    (false, false, false) => '',
  };
  @override
  String knownOfSpoken(int known, int of) =>
      '${_common.number(of)}টির মধ্যে ${_common.number(known)}টি';
  @override
  String movedUp(int words) => '${_common.words(words).text} এক ধাপ এগিয়েছে।';
  @override
  String get anotherRound => 'আরেকবার';
  @override
  String get done => 'হয়ে গেছে';
}
