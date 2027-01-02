/// Text of the statistics page. The names of the stages are in `common.dart`,
/// "What you know" is `word.whatYouKnow`.
///
/// How to add one: docs/design/l10n.md.
library;

import '../core/user_store.dart' show Flag;
import '../core/word_stage.dart' show WordStage;
import 'common.dart';

abstract interface class StatisticsText {
  /// The title of the page, and the link to it on the revise start screen.
  String get title;

  /// Ends the page.
  String get ownMarks;

  /// The page when no word is collected, above `common.openReader`.
  String get statsEmpty;

  /// In place of the last weeks and of what is known, before the first review.
  String get statsFirst;

  // ---------------------------------------------------------- In the Quran

  String get inQuran;

  /// A share of the words of the Quran, 0 to 1, as the page shows it: whole
  /// from 10% on ("28%"), one decimal below ("4.2%", but "6%" for 6.0),
  /// "under 0.1%" above nothing, and "0%". Always rounded down.
  String percentOf(double share);

  /// After the large [percentOf] of the words whose meaning is known.
  String get share;

  /// For screen readers: [share] with its number, [percent] a text of
  /// [percentOf].
  String shareSpoken(String percent);

  /// The share with the meaning of all collected words; [percent] is a text
  /// of [percentOf].
  String shareAll(String percent);

  // --------------------------------------------------------- Last 4 weeks

  String get lastWeeks;

  /// On how many of the 28 days there was a review.
  String revisedOn(int days);

  /// In place of the count of reviews while a day is chosen.
  String dayReviews(DateTime day, int reviews);

  /// When counting began less than 28 days ago.
  String countedSince(DateTime day);

  /// In place of the chart while the log is still empty.
  String get countsFromNext;

  /// Of the reviews of words last seen on an earlier day, how many knew all.
  String laterDay(int known, int of);

  /// For screen readers: the chart and the two lines above it as one.
  String lastWeeksSpoken(int days, int reviews);

  // -------------------------------------------------------- What you know

  /// For screen readers: one row, "Root, 25 of 45".
  String knownSpoken(Flag flag, int known, int of);

  // ------------------------------------------------ How firm your words are

  String get howFirm;

  /// Under the name of a stage: how long a word of it waits once it is known.
  String stageNote(WordStage stage);

  /// For screen readers: one row, with its note and its count.
  String stageSpoken(WordStage stage, int words);

  // ----------------------------------------------------- Worth another look

  String get anotherLook;

  /// On a row: of [of] reviews, [times] had something not known.
  String notAll(int times, int of);
}

/// The parts of [StatisticsText.percentOf]: null for "under 0.1%", else the
/// whole percent and the tenth, which is null from 10% on.
({int whole, int? tenth})? _percent(double share) {
  if (!share.isFinite || share <= 0) return (whole: 0, tenth: null);
  // Tenths of a percent, with room for the error of the division.
  final tenths = (share.clamp(0.0, 1.0) * 1000 + 1e-6).floor();
  if (tenths == 0) return null;
  // No ".0": "6%", not "6.0%".
  if (tenths >= 100 || tenths % 10 == 0) return (whole: tenths ~/ 10, tenth: null);
  return (whole: tenths ~/ 10, tenth: tenths % 10);
}

final class StatisticsEn implements StatisticsText {
  const StatisticsEn();

  static const _common = CommonEn();

  @override
  String get title => 'Statistics';
  @override
  String get ownMarks => 'All of this comes from what you marked yourself.';
  @override
  String get statsEmpty => 'Collect a word while reading. Your statistics start there.';
  @override
  String get statsFirst => 'Revise once, and your days and answers show here.';

  @override
  String get inQuran => 'In the Quran';
  @override
  String percentOf(double share) => switch (_percent(share)) {
    null => 'under 0.1%',
    (whole: final whole, tenth: null) => _common.percent(whole),
    (whole: final whole, tenth: final int tenth) =>
      '${_common.number(whole)}.${_common.number(tenth)}%',
  };
  @override
  String get share => 'of the words of the Quran are words whose meaning you know.';
  @override
  String shareSpoken(String percent) =>
      '$percent of the words of the Quran are words whose meaning you know.';
  @override
  String shareAll(String percent) =>
      'With the meaning of all your words it would be $percent. Counted by dictionary word.';

  @override
  String get lastWeeks => 'Last 4 weeks';
  @override
  String revisedOn(int days) => 'You revised on ${_common.days(days).text}';
  @override
  String dayReviews(DateTime day, int reviews) =>
      '${_common.dayMonth(day)}: ${reviews == 0 ? 'none' : _common.reviews(reviews).text}';
  @override
  String countedSince(DateTime day) => 'Counted since ${_common.dayMonth(day)}.';
  @override
  String get countsFromNext => 'Your days are counted from your next revision.';
  @override
  String laterDay(int known, int of) =>
      'When a word came back on a later day, you knew all of it '
      '${_common.number(known)} of ${_common.number(of)} ${of == 1 ? 'time' : 'times'}.';
  @override
  String lastWeeksSpoken(int days, int reviews) =>
      'You revised on ${_common.number(days)} of the last ${_common.days(28).text}. '
      '${_common.reviews(reviews).text}.';

  @override
  String knownSpoken(Flag flag, int known, int of) =>
      '${_common.flag(flag)}, ${_common.ofTotal(known, of).text}';

  @override
  String get howFirm => 'How firm your words are';
  @override
  String stageNote(WordStage stage) => switch (stage) {
    WordStage.starting => 'first review still ahead',
    WordStage.fresh => 'waits up to 3 days',
    WordStage.settling => 'waits 1 or 2 weeks',
    WordStage.firm => 'waits a month or more',
    WordStage.remembered => 'not asked any more',
  };
  @override
  String stageSpoken(WordStage stage, int words) =>
      '${_common.stage(stage)}, ${stageNote(stage)}, ${_common.words(words).text}';

  @override
  String get anotherLook => 'Worth another look';
  @override
  String notAll(int times, int of) =>
      'Not all known, ${_common.number(times)} of ${_common.number(of)} '
      '${of == 1 ? 'time' : 'times'}';
}

final class StatisticsBn implements StatisticsText {
  const StatisticsBn();

  static const _common = CommonBn();

  @override
  String get title => 'পরিসংখ্যান';
  @override
  String get ownMarks => 'এর সবই আপনার নিজের দেওয়া চিহ্ন থেকে।';
  @override
  String get statsEmpty => 'পড়ার সময় কোনো শব্দ সংগ্রহে রাখুন। পরিসংখ্যান সেখান থেকেই শুরু।';
  @override
  String get statsFirst => 'একবার রিভিশন দিন, তারপর আপনার দিন ও উত্তরগুলো এখানে দেখা যাবে।';

  @override
  String get inQuran => 'কুরআনে';
  @override
  String percentOf(double share) => switch (_percent(share)) {
    null => '০.১%-এর কম', // l10n-ok: a decimal point
    (whole: final whole, tenth: null) => _common.percent(whole),
    (whole: final whole, tenth: final int tenth) =>
      '${_common.number(whole)}.${_common.number(tenth)}%',
  };
  @override
  String get share => 'কুরআনের শব্দের এই অংশের অর্থ জানেন।';
  @override
  String shareSpoken(String percent) => 'কুরআনের শব্দের যে অংশের অর্থ জানেন: $percent।';
  @override
  String shareAll(String percent) =>
      'আপনার সব শব্দের অর্থ জানলে হতো: $percent। গোনা হয়েছে অভিধানের শব্দ ধরে।';

  @override
  String get lastWeeks => 'গত ৪ সপ্তাহ';
  @override
  String revisedOn(int days) =>
      days == 0 ? 'এই ৪ সপ্তাহে কোনো রিভিশন হয়নি' : '${_common.days(days).text} রিভিশন দিয়েছেন';
  @override
  String dayReviews(DateTime day, int reviews) =>
      '${_common.dayMonth(day)}: ${reviews == 0 ? 'কোনো উত্তর নেই' : _common.reviews(reviews).text}';
  @override
  String countedSince(DateTime day) => '${_common.dayMonth(day)} থেকে গোনা হচ্ছে।';
  @override
  String get countsFromNext => 'পরের রিভিশন থেকে আপনার দিনগুলো গোনা হবে।';
  @override
  String laterDay(int known, int of) =>
      'কোনো শব্দ পরের কোনো দিনে আবার এলে ${_common.number(of)} বারের মধ্যে '
      '${_common.number(known)} বার সবটা পেরেছেন।';
  @override
  String lastWeeksSpoken(int days, int reviews) =>
      'গত ${_common.number(28)} দিনের মধ্যে ${_common.days(days).text} রিভিশন দিয়েছেন। '
      '${_common.reviews(reviews).text}।';

  @override
  String knownSpoken(Flag flag, int known, int of) =>
      '${_common.flag(flag)}, ${_common.number(of)}টির মধ্যে ${_common.number(known)}টি';

  @override
  String get howFirm => 'শব্দগুলো কতটা পাকা';
  @override
  String stageNote(WordStage stage) => switch (stage) {
    WordStage.starting => 'প্রথম রিভিশন এখনো সামনে',
    WordStage.fresh => '৩ দিনের মধ্যে আবার আসে',
    WordStage.settling => '১ বা ২ সপ্তাহ পরে আবার আসে',
    WordStage.firm => '১ মাস বা আরও পরে আবার আসে',
    WordStage.remembered => 'রিভিশনে আর আসে না',
  };
  @override
  String stageSpoken(WordStage stage, int words) =>
      '${_common.stage(stage)}, ${stageNote(stage)}, '
      '${words == 0 ? 'কোনো শব্দ নেই' : _common.words(words).text}';

  @override
  String get anotherLook => 'আরেকবার দেখার মতো';
  @override
  String notAll(int times, int of) =>
      'কিছু অজানা ছিল, ${_common.number(of)} বারের মধ্যে ${_common.number(times)} বার';
}
