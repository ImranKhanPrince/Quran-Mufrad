/// Text of the flashcard: its front, its answers, the grading and the bar of
/// the session above it. The names of the three marks, "Mark remembered" and
/// what is said about the notes are in `common.dart`.
///
/// How to add one: docs/design/l10n.md.
library;

import '../core/user_store.dart' show Flag;
import '../core/word_stage.dart' show CardReason, CardWhy;
import 'common.dart';

abstract interface class CardText {
  // ------------------------------------------------------------------- front

  /// The link under a long ayah of which only three lines show.
  String get wholeAyah;

  /// Why the word is on the card, after its place: one of the five below.
  String why(CardWhy why);

  /// A word asked for the first time. Also before the marks as graded now, in
  /// place of [lastTime] and its marks, as such a word has none.
  String get whyFirst;

  /// A word put back by "Back to learning".
  String get whyAgain;

  /// A word that is not due yet.
  String get whyPractice;

  /// A word of which something was not known the last time.
  String get whyRetry;

  /// How long ago the word was last seen, in calendar days: today, yesterday,
  /// days, and months from 30 days on.
  String whySeen(int days);

  /// Under the ayah in the first sessions: think of the answer before
  /// "Reveal".
  String get prompt;

  // ----------------------------------------------------------------- actions

  String get reveal;
  String get nextWord;

  /// In place of [nextWord] on the last card.
  String get finish;

  // ----------------------------------------------------------------- grading

  String get whatDidYouGet;

  /// Stands beside [whatDidYouGet] where there is room for it.
  String get tapWhatYouKnew;

  String get gotIt;
  String get doesNotApply;

  /// For screen readers: a grade button, on or off.
  String gradeButton(Flag flag, {required bool got});

  /// Before the marks the word had when the card came up.
  String get lastTime;

  /// Before the marks as graded now; stands after [lastTime] and its marks.
  String get now;

  // ------------------------------------------------------------- session bar

  String get endSession;
  String get skip;

  /// For screen readers, where the bar shows "3 of 20".
  String wordOfSession(int n, int total);
}

final class CardEn implements CardText {
  const CardEn();

  static const _common = CommonEn();

  @override
  String get wholeAyah => 'Show the whole ayah';

  @override
  String why(CardWhy why) => _why(this, why);
  @override
  String get whyFirst => 'First time';
  @override
  String get whyAgain => 'Starting again';
  @override
  String get whyPractice => 'Extra practice';
  @override
  String get whyRetry => 'Trying again';
  @override
  String whySeen(int days) => switch (days) {
    <= 0 => 'Last seen today',
    1 => 'Last seen yesterday',
    < 30 => 'Last seen ${_common.days(days).text} ago',
    _ => 'Last seen ${_common.months((days / 30).round()).text} ago',
  };
  @override
  String get prompt => 'Say the answer to yourself first.';

  @override
  String get reveal => 'Reveal';
  @override
  String get nextWord => 'Next word';
  @override
  String get finish => 'Finish';

  @override
  String get whatDidYouGet => 'What did you get?';
  @override
  String get tapWhatYouKnew => 'Tap each one you knew';
  @override
  String get gotIt => 'Got it';
  @override
  String get doesNotApply => 'Does not apply';
  @override
  String gradeButton(Flag flag, {required bool got}) =>
      '${_common.flag(flag)}, ${got ? 'got it' : 'not yet'}';
  @override
  String get lastTime => 'Last time';
  @override
  String get now => 'now';

  @override
  String get endSession => 'End session';
  @override
  String get skip => 'Skip';
  @override
  String wordOfSession(int n, int total) => 'Word ${_common.number(n)} of ${_common.number(total)}';
}

final class CardBn implements CardText {
  const CardBn();

  static const _common = CommonBn();

  @override
  String get wholeAyah => 'পুরো আয়াত দেখুন';

  @override
  String why(CardWhy why) => _why(this, why);
  @override
  String get whyFirst => 'প্রথমবার';
  @override
  String get whyAgain => 'নতুন করে শুরু';
  @override
  String get whyPractice => 'বাড়তি অনুশীলন';
  @override
  String get whyRetry => 'আবার চেষ্টা';
  @override
  String whySeen(int days) => switch (days) {
    <= 0 => 'শেষবার দেখেছেন আজ',
    1 => 'শেষবার দেখেছেন গতকাল',
    < 30 => 'শেষবার দেখেছেন ${_common.days(days).text} আগে',
    _ => 'শেষবার দেখেছেন ${_common.months((days / 30).round()).text} আগে',
  };
  @override
  String get prompt => 'আগে মনে মনে উত্তরটি বলুন।';

  @override
  String get reveal => 'দেখুন';
  @override
  String get nextWord => 'পরের শব্দ';
  @override
  String get finish => 'শেষ করুন';

  @override
  String get whatDidYouGet => 'কোনগুলো পেরেছেন?';
  @override
  String get tapWhatYouKnew => 'যেগুলো জানতেন, চাপুন';
  @override
  String get gotIt => 'পেরেছি';
  @override
  String get doesNotApply => 'প্রযোজ্য নয়';
  @override
  String gradeButton(Flag flag, {required bool got}) =>
      '${_common.flag(flag)}, ${got ? 'পেরেছি' : 'এখনো না'}';
  @override
  String get lastTime => 'গতবার';
  @override
  String get now => 'এবার';

  @override
  String get endSession => 'শেষ করুন';
  @override
  String get skip => 'এড়িয়ে যান';
  @override
  String wordOfSession(int n, int total) =>
      '${_common.number(total)}টির মধ্যে ${_common.number(n)} নম্বর শব্দ';
}

String _why(CardText text, CardWhy why) => switch (why.reason) {
  CardReason.first => text.whyFirst,
  CardReason.again => text.whyAgain,
  CardReason.practice => text.whyPractice,
  CardReason.retry => text.whyRetry,
  CardReason.seen => text.whySeen(why.days),
};
