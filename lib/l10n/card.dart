/// Text of the flashcard: its front, its answers, the grading and the bar of
/// the session above it. The names of the three marks, "Mark remembered" and
/// what is said about the notes are in `common.dart`.
///
/// How to add one: docs/design/l10n.md.
library;

import '../core/user_store.dart' show Flag;
import 'common.dart';

abstract interface class CardText {
  // ------------------------------------------------------------------- front

  /// The link under a long ayah of which only three lines show.
  String get wholeAyah;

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
