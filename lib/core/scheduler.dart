/// Spaced repetition for collected words.
///
/// A Leitner-style ladder: every fully correct review of a word that was due
/// moves it one rung up and the gap before it returns grows. A miss moves it
/// down and brings it back within minutes. Practising a word before it is due
/// never pushes it further away. Nothing here punishes a long break: an
/// overdue word is simply still due.
library;

/// Gap in days before a word on rung `box` comes back.
const List<int> intervalDays = [0, 1, 3, 7, 14, 30, 60, 120, 240];

/// How soon a missed word comes back.
const Duration missDelay = Duration(minutes: 10);

/// The local hour at which the words of a day become due, so that "in 1 day"
/// means tomorrow at whatever hour the user sits down.
const int dueHour = 4;

/// The scheduling state of one word.
class Sched {
  const Sched({this.box = 0, this.due = 0, this.reviews = 0, this.lapses = 0, this.last = 0});

  /// Rung on the ladder, 0 … `intervalDays.length - 1`.
  final int box;

  /// When it is next due, in milliseconds since the epoch.
  final int due;

  /// Total reviews so far.
  final int reviews;

  /// Reviews with at least one miss.
  final int lapses;

  /// Time of the last review, 0 if never.
  final int last;

  /// How long the word still waits at [nowMs], to follow "Comes back":
  /// "soon" (within the hour, or due already), "later today", "in 3 days",
  /// "in 2 months". Counted in calendar days up to [due].
  String waitLabel(int nowMs) {
    if (due - nowMs <= const Duration(hours: 1).inMilliseconds) return 'soon';
    final from = DateTime.fromMillisecondsSinceEpoch(nowMs);
    final to = DateTime.fromMillisecondsSinceEpoch(due);
    // In UTC every day has 24 hours, also when summer time begins or ends.
    final days = DateTime.utc(to.year, to.month, to.day)
        .difference(DateTime.utc(from.year, from.month, from.day))
        .inDays;
    if (days == 0) return 'later today';
    if (days == 1) return 'in 1 day';
    if (days < 30) return 'in $days days';
    final months = (days / 30).round();
    return months == 1 ? 'in 1 month' : 'in $months months';
  }
}

/// State of a word that has just been collected: due immediately.
Sched newSched(int nowMs) => Sched(due: nowMs);

/// State after a review at [nowMs].
///
/// [allCorrect] is true when every applicable flag (root, family, meaning)
/// was recalled. For a word that was not due yet that is practice: its rung
/// and due time stay as they were.
Sched review(Sched s, {required bool allCorrect, required int nowMs}) {
  if (!allCorrect) {
    return Sched(
      box: (s.box - 2).clamp(0, intervalDays.length - 1),
      due: nowMs + missDelay.inMilliseconds,
      reviews: s.reviews + 1,
      lapses: s.lapses + 1,
      last: nowMs,
    );
  }
  final early = nowMs < s.due;
  final box = early ? s.box : (s.box + 1).clamp(1, intervalDays.length - 1);
  return Sched(
    box: box,
    due: early ? s.due : _dayAfter(nowMs, intervalDays[box]),
    reviews: s.reviews + 1,
    lapses: s.lapses,
    last: nowMs,
  );
}

/// [dueHour] on the day [days] after the one [nowMs] falls on.
int _dayAfter(int nowMs, int days) {
  final now = DateTime.fromMillisecondsSinceEpoch(nowMs);
  return DateTime(now.year, now.month, now.day + days, dueHour).millisecondsSinceEpoch;
}
