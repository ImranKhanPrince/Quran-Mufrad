/// The numbers of the Statistics page (revise spec, section 4), all pure: from
/// the collected words and the review log as they are, never saved. The words
/// for them are made in the page, from `l10n`.
library;

import 'dart:math' as math;

import '../../core/core.dart';

/// The words of the Quran, counted in the surah files. A test checks it
/// against the data.
const int quranWords = 77429;

/// How many study days "Last 4 weeks" shows.
const int weekDays = 28;

/// From how many reviews of words last seen on an earlier day the sentence
/// about them is shown.
const int laterDayFrom = 10;

/// Whether the meaning of [entry] counts as known: it is on, or the word is
/// remembered.
bool meaningKnown(WordEntry entry) => entry.status == WordStatus.remembered || entry.meaning;

// ------------------------------------------------------------- In the Quran

/// Shares of the words of the Quran, 0 to 1: of the words whose meaning is
/// known ([known]), and of all collected words ([whole]). Each dictionary word
/// counts with all its uses.
typedef QuranShare = ({double known, double whole});

QuranShare quranShare(Iterable<WordEntry> entries) {
  var known = 0;
  var whole = 0;
  for (final entry in entries) {
    whole += entry.lemma.count;
    if (meaningKnown(entry)) known += entry.lemma.count;
  }
  return (known: math.min(known / quranWords, 1.0), whole: math.min(whole / quranWords, 1.0));
}

/// How much of square [index] (0 to 99, one square is 1%) is filled for
/// [share]: 1, 0, or a part for the last one.
double squareFill(double share, int index) =>
    share.isFinite ? (share * 100 - index).clamp(0.0, 1.0) : 0;

/// How many squares [share] reaches into, the last one rounded up.
int squaresReached(double share) {
  if (!share.isFinite || share <= 0) return 0;
  // Room for the error of the division, so that 6% is six squares.
  return (share * 100 - 1e-9).ceil().clamp(0, 100);
}

// ------------------------------------------------------------ Last 4 weeks

/// The [weekDays] study days up to today, from the review log.
class LastWeeks {
  LastWeeks._(this.today, this.reviews, this.firstCounted, this.later, this.laterKnown);

  /// [days] as `UserStore.reviewDays` gives them, [firstDay] as
  /// `UserStore.firstReviewDay`, [now] the store's time.
  factory LastWeeks.of({
    required DateTime now,
    required List<ReviewDay> days,
    required DateTime? firstDay,
  }) {
    final today = studyDayOf(now);
    final reviews = List.filled(weekDays, 0);
    var later = 0;
    var laterKnown = 0;
    for (final day in days) {
      final index = weekDays - 1 - calendarDaysBetween(day.day, today);
      if (index < 0 || index >= weekDays) continue;
      reviews[index] += day.reviews;
      later += day.later;
      laterKnown += day.laterKnown;
    }
    int? first;
    if (firstDay != null) {
      first = (weekDays - 1 - calendarDaysBetween(firstDay, today)).clamp(0, weekDays - 1);
      // A day before it with reviews (copies put together) counts too.
      final earliest = reviews.indexWhere((n) => n > 0);
      if (earliest >= 0 && earliest < first) first = earliest;
    } else if (reviews.any((n) => n > 0)) {
      first = reviews.indexWhere((n) => n > 0);
    }
    return LastWeeks._(today, List.unmodifiable(reviews), first, later, laterKnown);
  }

  /// The last of the days: the study day of now.
  final DateTime today;

  /// Reviews on each day, oldest first; the last is today.
  final List<int> reviews;

  /// The index of the first day that was counted, or null while the log is
  /// empty.
  final int? firstCounted;

  /// Reviews of words last seen on an earlier study day, and of them those in
  /// which everything was known.
  final int later;
  final int laterKnown;

  /// Whether anything was ever counted.
  bool get counting => firstCounted != null;

  /// Days with at least one review.
  int get days => reviews.where((n) => n > 0).length;

  /// All reviews of the days.
  int get total => reviews.fold(0, (sum, n) => sum + n);

  /// The most reviews on one day.
  int get highest => reviews.fold(0, math.max);

  /// The date of day [index].
  DateTime dayAt(int index) =>
      DateTime(today.year, today.month, today.day - (weekDays - 1 - index));

  /// The day counting began, while that was less than [weekDays] days ago.
  DateTime? get countedSince => switch (firstCounted) {
    final int first when first > 0 => dayAt(first),
    _ => null,
  };

  /// Whether to say how often words that came back on a later day were known.
  bool get showsLaterDay => later >= laterDayFrom;

  /// The counted day nearest to [index], or null while nothing is counted.
  int? nearestCounted(int index) {
    final first = firstCounted;
    if (first == null) return null;
    return index.clamp(first, weekDays - 1);
  }

  /// The height of the bar of day [index] in a chart [tallest] high: from a
  /// tenth of the chart for one review, at least 3, 0 for a day without.
  double barHeight(int index, double tallest) {
    final n = reviews[index];
    if (n == 0) return 0;
    return math.max(3, tallest * n / math.max(10, highest));
  }
}

/// Calendar days from the date of [from] to that of [to]; summer time does
/// not change it.
int calendarDaysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

// ------------------------------------------------------------ What you know

/// One row of "What you know": of the [of] collected words that [flag] applies
/// to, [known] have it.
typedef FlagTally = ({Flag flag, int known, int of});

/// Whether [flag] applies to [lemma].
bool flagApplies(Lemma lemma, Flag flag) => switch (flag) {
  Flag.root => lemma.hasRoot,
  Flag.family => lemma.hasFamily,
  Flag.meaning => true,
};

/// Whether [flag] is known on [entry]; a remembered word knows everything.
bool flagKnown(WordEntry entry, Flag flag) =>
    entry.status == WordStatus.remembered ||
    switch (flag) {
      Flag.root => entry.root,
      Flag.family => entry.family,
      Flag.meaning => entry.meaning,
    };

/// The rows in the fixed order; a flag that applies to no word is left out.
List<FlagTally> flagTallies(Iterable<WordEntry> entries) => [
  for (final flag in Flag.values)
    if (_tally(entries, flag) case final tally when tally.of > 0) tally,
];

FlagTally _tally(Iterable<WordEntry> entries, Flag flag) {
  var known = 0;
  var of = 0;
  for (final entry in entries) {
    if (!flagApplies(entry.lemma, flag)) continue;
    of++;
    if (flagKnown(entry, flag)) known++;
  }
  return (flag: flag, known: known, of: of);
}

// --------------------------------------------------- How firm your words are

/// How many words are in each stage, all five in their order. They add up to
/// the number of [entries].
Map<WordStage, int> stageCounts(Iterable<WordEntry> entries) {
  final counts = {for (final stage in WordStage.values) stage: 0};
  for (final entry in entries) {
    counts[stageOf(entry)] = counts[stageOf(entry)]! + 1;
  }
  return counts;
}

// ------------------------------------------------------- Worth another look

/// At most this many words are worth another look.
const int anotherLookMost = 5;

/// Learning words that were not all known at least twice and are on step 4 or
/// below: the most often not known first, by share and then by count.
List<WordEntry> worthAnotherLook(Iterable<WordEntry> entries) {
  final found = [
    for (final entry in entries)
      if (entry.status == WordStatus.learning && entry.sched.lapses >= 2 && entry.sched.box <= 4)
        entry,
  ];
  double share(WordEntry e) => e.sched.lapses / math.max(1, e.sched.reviews);
  found.sort((a, b) {
    final byShare = share(b).compareTo(share(a));
    if (byShare != 0) return byShare;
    final byLapses = b.sched.lapses.compareTo(a.sched.lapses);
    if (byLapses != 0) return byLapses;
    return a.lemma.id.compareTo(b.lemma.id);
  });
  return found.take(anotherLookMost).toList();
}

// --------------------------------------------------------- What is shown

/// What the page shows (revise spec 4.3).
enum StatisticsState {
  /// No word collected.
  empty,

  /// Words, but never a review: the first blocks only.
  firstDays,

  /// Everything there is.
  full,
}

/// Which of the states of 4.3 the page is in. [logEmpty] is whether the review
/// log has no day yet.
StatisticsState statisticsState(Iterable<WordEntry> entries, {required bool logEmpty}) {
  if (entries.isEmpty) return StatisticsState.empty;
  if (logEmpty && entries.every((e) => e.sched.reviews == 0)) return StatisticsState.firstDays;
  return StatisticsState.full;
}
